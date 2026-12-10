import Foundation
import XCTest
@testable import FolioCore

private enum InjectedStorageFailure: Error, Equatable, Sendable {
    case afterExchange
    case afterArchiveInstall
}

private enum BarrierTimeout: Error, Sendable {
    case missingParticipant
}

private actor AsyncTestBarrier {
    private let participants: Int
    private var arrivals = 0
    private var waiters: [CheckedContinuation<Void, any Error>] = []
    private var timeoutTask: Task<Void, Never>?

    init(participants: Int) { self.participants = participants }

    func arriveAndWait() async throws {
        arrivals += 1
        if arrivals == participants {
            timeoutTask?.cancel()
            timeoutTask = nil
            let ready = waiters
            waiters.removeAll()
            ready.forEach { $0.resume() }
            return
        }
        if timeoutTask == nil {
            timeoutTask = Task.detached { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(10))
                } catch {
                    return
                }
                await self?.expire()
            }
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            waiters.append(continuation)
        }
    }

    private func expire() {
        guard !waiters.isEmpty else { return }
        let waiting = waiters
        waiters.removeAll()
        timeoutTask = nil
        waiting.forEach { $0.resume(throwing: BarrierTimeout.missingParticipant) }
    }
}

private enum CheckpointOutcome: Equatable, Sendable {
    case committed
    case rejected(RDMError)
    case unexpectedFailure
}

final class RDMStorageRegressionTests: XCTestCase, @unchecked Sendable {
    private func folder() throws -> URL {
        let value = FileManager.default.temporaryDirectory
            .appendingPathComponent("folio-rdm-regression-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: value, withIntermediateDirectories: true)
        return value
    }

    func testCompetingSessionCheckpointsFromSameSnapshotRejectOneStaleRequest() async throws {
        let parent = try folder(); defer { try? FileManager.default.removeItem(at: parent) }
        let barrier = AsyncTestBarrier(participants: 2)
        let hooks = RDMTestHooks(onStage: { stage in
            if stage == .sessionCheckpointPrepared { try await barrier.arriveAndWait() }
        })
        let file = parent.appendingPathComponent("project.rdm")
        let created = try await RDMProjectSession.create(
            at: file, project: RDMFixtures.project(), passphrase: RDMFixtures.passphrase,
            testHooks: hooks
        )
        let firstProject = RDMFixtures.project("first competing checkpoint")
        let secondProject = RDMFixtures.project("second competing checkpoint")

        async let first = Self.checkpointOutcome(created.session, project: firstProject)
        async let second = Self.checkpointOutcome(created.session, project: secondProject)
        let results = await (first, second)

        XCTAssertEqual([results.0, results.1].filter { $0 == .committed }.count, 1,
                       "Exactly one request based on the same snapshot should commit")
        let loser = results.0 == .committed ? results.1 : results.0
        XCTAssertEqual(loser, .rejected(.staleCheckpoint),
                       "The losing request must report a stale-checkpoint conflict")

        await created.session.close()
        let reopened = try await RDMProjectSession.open(at: file, passphrase: RDMFixtures.passphrase)
        let project = try await reopened.currentProject()
        XCTAssertTrue(project == firstProject || project == secondProject,
                      "Reopening must show exactly one committed candidate payload")
        await reopened.close()
    }

    func testExternalArchiveReplacementDuringCheckpointPreparationIsPreserved() async throws {
        let parent = try folder(); defer { try? FileManager.default.removeItem(at: parent) }
        let externalParent = try folder(); defer { try? FileManager.default.removeItem(at: externalParent) }
        let file = parent.appendingPathComponent("project.rdm")
        let externalFile = externalParent.appendingPathComponent("external.rdm")
        let external = try await RDMFileStore.create(
            at: externalFile, project: RDMFixtures.project("external replacement"),
            passphrase: RDMFixtures.passphrase
        )
        let externalBytes = try Data(contentsOf: externalFile)
        await external.store.close()

        let hooks = RDMTestHooks(onCheckpointPrepared: {
            try externalBytes.write(to: file, options: .atomic)
        })
        let created = try await RDMFileStore.create(
            at: file, project: RDMFixtures.project(), passphrase: RDMFixtures.passphrase,
            testHooks: hooks
        )

        do {
            _ = try await created.store.checkpoint(RDMFixtures.project("local stale checkpoint"))
            XCTFail("Checkpoint should report a conflict after the archive changes during preparation")
        } catch let error as RDMError {
            XCTAssertEqual(error, .staleCheckpoint,
                           "The changed archive should be rejected as a stale checkpoint")
        } catch {
            XCTFail("Expected stale-checkpoint conflict, got \(error)")
        }
        XCTAssertEqual(try Data(contentsOf: file), externalBytes,
                       "The external archive must not be replaced or discarded")
        await created.store.close()
    }

    func testPostExchangeFailurePreservesPreviousValidArchive() async throws {
        let parent = try folder(); defer { try? FileManager.default.removeItem(at: parent) }
        let file = parent.appendingPathComponent("project.rdm")
        let hooks = RDMTestHooks(afterAtomicExchange: { throw InjectedStorageFailure.afterExchange })
        let created = try await RDMFileStore.create(
            at: file, project: RDMFixtures.project(), passphrase: RDMFixtures.passphrase,
            testHooks: hooks
        )
        let previous = try Data(contentsOf: file)

        do {
            _ = try await created.store.checkpoint(RDMFixtures.project("candidate checkpoint"))
            XCTFail("Injected post-exchange failure should not be reported as success")
        } catch let error as InjectedStorageFailure {
            XCTAssertEqual(error, .afterExchange)
        } catch {
            XCTFail("Expected the injected post-exchange failure, got \(error)")
        }

        XCTAssertEqual(try Data(contentsOf: file), previous,
                       "A failed durability confirmation must not destroy the previous archive")
        await created.store.close()
        let reopened = try await RDMFileStore.open(at: file, passphrase: RDMFixtures.passphrase)
        let reopenedProject = try await reopened.currentProject()
        XCTAssertEqual(reopenedProject, RDMFixtures.project())
        await reopened.close()
    }

    func testCreationInterruptedAfterInstallDoesNotLeaveUndeliveredArchive() async throws {
        let parent = try folder(); defer { try? FileManager.default.removeItem(at: parent) }
        let file = parent.appendingPathComponent("project.rdm")
        let hooks = RDMTestHooks(onStage: { stage in
            if stage == .archiveInstalledBeforeRecoveryDelivery {
                throw InjectedStorageFailure.afterArchiveInstall
            }
        })

        do {
            _ = try await RDMFileStore.create(
                at: file, project: RDMFixtures.project(), passphrase: RDMFixtures.passphrase,
                testHooks: hooks
            )
            XCTFail("Injected handoff interruption should fail creation")
        } catch let error as InjectedStorageFailure {
            XCTAssertEqual(error, .afterArchiveInstall)
        } catch {
            XCTFail("Expected the injected archive-handoff failure, got \(error)")
        }

        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path),
                       "Creation must not leave a final archive before recovery-code handoff")
    }

    func testWorkingSlotPostExchangeFailurePreservesDisplacedEncryptedRecord() async throws {
        let parent = try folder(); defer { try? FileManager.default.removeItem(at: parent) }
        let credentials = try await RDMFixtures.shared.credentials()
        let hooks = RDMTestHooks(afterAtomicExchange: { throw InjectedStorageFailure.afterExchange })
        let store = try RDMWorkingStore(
            parent: parent, baseName: "project.rdm", keys: credentials.keys, testHooks: hooks
        )
        let head = String(repeating: "ab", count: 32)
        let noteID = UUID()
        try await store.save(drafts: [
            .init(id: noteID, path: "Notes/Draft.md", markdown: "generation one", updatedAt: 1)
        ], baseSnapshotID: head)
        try await store.save(drafts: [
            .init(id: noteID, path: "Notes/Draft.md", markdown: "generation two", updatedAt: 2)
        ], baseSnapshotID: head)
        let slot0 = parent.appendingPathComponent(".folio/project.rdm.rdmworking.0")
        let displaced = try Data(contentsOf: slot0)

        do {
            try await store.save(drafts: [
                .init(id: noteID, path: "Notes/Draft.md", markdown: "generation three", updatedAt: 3)
            ], baseSnapshotID: head)
            XCTFail("Injected post-exchange failure should be surfaced")
        } catch let error as InjectedStorageFailure {
            XCTAssertEqual(error, .afterExchange)
        } catch {
            XCTFail("Expected the injected working-slot exchange failure, got \(error)")
        }

        let privateFiles = try FileManager.default.contentsOfDirectory(
            at: parent.appendingPathComponent(".folio"), includingPropertiesForKeys: nil
        )
        let preserved = privateFiles.contains { url in
            (try? Data(contentsOf: url)) == displaced
        }
        XCTAssertTrue(preserved,
                      "The displaced encrypted slot must remain available after durability becomes uncertain")
        await store.close()
        credentials.keys.lock()
    }

    private static func checkpointOutcome(_ session: RDMProjectSession,
                                          project: RDMProjectPayload) async -> CheckpointOutcome {
        do {
            _ = try await session.checkpoint(project)
            return .committed
        } catch let error as RDMError {
            return .rejected(error)
        } catch {
            return .unexpectedFailure
        }
    }
}
