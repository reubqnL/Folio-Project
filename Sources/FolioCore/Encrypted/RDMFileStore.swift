import Foundation

public struct RDMCreatedProject: Sendable {
    public let store: RDMFileStore
    /// Display once and place in the user's secure recovery workflow; it is not
    /// written into the archive or ordinary project metadata by Folio.
    public let recoveryCode: String
}

/// Encrypted checkpoint file actor. The parent directory contains only a lock
/// and atomic staging member; no plaintext working objects are written. The
/// current v1 API keeps the authenticated snapshot in memory after opening.
public actor RDMFileStore {
    public nonisolated let fileURL: URL
    private var projectID: UUID
    private let files: VaultFileSystem
    private var keys: RDMProjectKeys
    private var snapshotID: String
    private var project: RDMProjectPayload
    private var closed = false
    private var uncertainCheckpoint = false
    private let testHooks: RDMTestHooks?

    public static func create(at fileURL: URL, project: RDMProjectPayload, passphrase: String) async throws -> RDMCreatedProject {
        try await create(at: fileURL, project: project, passphrase: passphrase, testHooks: nil)
    }

    /// Internal overload keeps deterministic fault injection out of the public API.
    static func create(at fileURL: URL, project: RDMProjectPayload, passphrase: String,
                       testHooks: RDMTestHooks?) async throws -> RDMCreatedProject {
        let store = try RDMFileStore(fileURL: fileURL, projectID: project.id, createParent: true, testHooks: testHooks)
        var installedArchive: Data?
        do {
            let created = try await RDMCredentials.create(projectID: project.id, passphrase: passphrase)
            let archive = try RDMArchive.seal(project, keys: created.keys, credentialVerified: true)
            installedArchive = archive.bytes
            try await store.writeArchive(archive.bytes)
            try await testHooks?.reach(.archiveInstalledBeforeRecoveryDelivery)
            await store.adopt(created: created.keys, archive: archive, project: project)
            return .init(store: store, recoveryCode: created.recoveryCode)
        } catch {
            if let installedArchive { try? await store.removeUnhandedArchive(matching: installedArchive) }
            await store.close()
            throw error
        }
    }
    public static func open(at fileURL: URL, passphrase: String) async throws -> RDMFileStore {
        let store = try RDMFileStore(fileURL: fileURL, projectID: UUID(), createParent: false)
        do {
            let bytes = try await store.readArchive()
            let opened = try await RDMArchive.open(bytes, passphrase: passphrase)
            await store.adopt(opened: opened)
            return store
        } catch { await store.close(); throw error }
    }
    public static func open(at fileURL: URL, recoveryCode: String) async throws -> RDMFileStore {
        let store = try RDMFileStore(fileURL: fileURL, projectID: UUID(), createParent: false)
        do {
            let opened = try RDMArchive.open(try await store.readArchive(), recoveryCode: recoveryCode)
            await store.adopt(opened: opened)
            return store
        } catch { await store.close(); throw error }
    }
    private init(fileURL: URL, projectID: UUID, createParent: Bool, testHooks: RDMTestHooks? = nil) throws {
        guard fileURL.isFileURL, fileURL.pathExtension.lowercased() == "rdm" else { throw RDMError.invalidFormat }
        let parent = fileURL.deletingLastPathComponent()
        let fs = try VaultFileSystem(url: parent, afterAtomicExchange: testHooks?.afterAtomicExchange)
        do {
            try fs.directory(".folio")
            try fs.acquireLock()
            let destination = try fs.stat(fileURL.lastPathComponent)
            if createParent {
                // Creation is an explicit non-destructive operation. Never turn
                // a destination picker mistake into replacement of an existing
                // archive, directory or unrelated file.
                guard destination == nil else { throw RDMError.destinationExists }
            } else {
                guard destination != nil else { throw RDMError.invalidFormat }
            }
            self.fileURL = fileURL.standardizedFileURL; self.projectID = projectID; self.files = fs
            self.testHooks = testHooks
            self.keys = try RDMSecret.random().asPlaceholderKeys(projectID: projectID)
            self.snapshotID = ""; self.project = .init(id: projectID, name: "", notes: [])
        } catch { fs.close(); throw error }
    }
    private func adopt(opened: RDMOpenedArchive) { projectID = opened.project.id; keys.lock(); keys = opened.keys; snapshotID = opened.snapshotID; project = opened.project }
    private func adopt(created: RDMProjectKeys, archive: RDMSealedArchive, project: RDMProjectPayload) { keys.lock(); keys = created; snapshotID = archive.snapshotID; self.project = project }
    public func makeWorkingIndex() throws -> EncryptedWorkingIndex {
        try requireOpen()
        return try EncryptedWorkingIndex(projectID: projectID)
    }
    /// Creates the persistent encrypted working store for this open session.
    /// The session keeps the project advisory lock; the working store reuses
    /// that ownership instead of taking a second lock.
    public func makeWorkingStore(limits: RDMWorkingLimits = .init()) throws -> RDMWorkingStore {
        try requireOpen()
        return try RDMWorkingStore(parent: fileURL.deletingLastPathComponent(),
                                   baseName: fileURL.lastPathComponent, keys: keys, limits: limits,
                                   testHooks: testHooks)
    }
    public func currentProject() throws -> RDMProjectPayload { try requireOpen(); return project }
    public func currentSnapshotID() throws -> String { try requireOpen(); return snapshotID }
    public func lock() { keys.lock(); close() }
    public func close() { guard !closed else { return }; keys.lock(); files.close(); closed = true }

    public func checkpoint(_ next: RDMProjectPayload) throws -> RDMSealedArchive {
        try checkpoint(next, expectedBaseSnapshotID: snapshotID)
    }

    /// Session-only expected-base entry point. The caller captures its base
    /// before any actor-reentrant preparation awaits.
    func checkpoint(_ next: RDMProjectPayload, expectedBaseSnapshotID: String) throws -> RDMSealedArchive {
        try requireOpen()
        guard next.id == projectID else { throw RDMError.wrongProject }
        guard expectedBaseSnapshotID == snapshotID else { throw RDMError.staleCheckpoint }

        let expectedFile: FileBytes
        do {
            expectedFile = try readArchiveFile()
        } catch {
            throw RDMError.staleCheckpoint
        }
        let current: RDMEnvelopeSummary
        do {
            current = try RDMArchive.inspect(expectedFile.data)
        } catch {
            throw RDMError.staleCheckpoint
        }
        guard current.snapshotID == expectedBaseSnapshotID else { throw RDMError.staleCheckpoint }

        let sealed = try RDMArchive.seal(next, keys: keys, parentSnapshotID: expectedBaseSnapshotID,
                                         credentialVerified: true)
        try testHooks?.onCheckpointPrepared?()
        do {
            try writeArchive(sealed.bytes, expectedTarget: expectedFile)
        } catch is VaultExpectedTargetChanged {
            throw RDMError.staleCheckpoint
        } catch {
            if files.consumeAtomicWriteUncertain() { uncertainCheckpoint = true }
            throw error
        }
        project = next
        snapshotID = sealed.snapshotID
        return sealed
    }

    private func requireOpen() throws {
        if uncertainCheckpoint { throw RDMError.recoveryRequired }
        if closed || keys.isLocked { throw RDMError.locked }
    }

    private func removeUnhandedArchive(matching bytes: Data) throws {
        guard let current = try files.readIfPresent(fileURL.lastPathComponent,
                                                   limit: RDMArchive.maximumArchiveBytes),
              current.data == bytes else { return }
        try files.remove(fileURL.lastPathComponent)
    }

    private func readArchiveFile() throws -> FileBytes {
        try files.read(fileURL.lastPathComponent, limit: RDMArchive.maximumArchiveBytes)
    }

    private func readArchive() throws -> Data { try readArchiveFile().data }

    private func writeArchive(_ data: Data, expectedTarget: FileBytes? = nil) throws {
        guard data.count <= RDMArchive.maximumArchiveBytes else { throw RDMError.resourceLimit }
        try files.writeAtomic(fileURL.lastPathComponent, bytes: data, expectedTarget: expectedTarget)
    }
}

private extension RDMSecret {
    func asPlaceholderKeys(projectID: UUID) throws -> RDMProjectKeys {
        .init(projectID: projectID, master: self, slots: [])
    }
}
