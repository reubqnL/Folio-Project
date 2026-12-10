import Foundation

/// Internal deterministic fault-injection points for encrypted-storage tests.
/// Production entry points use `nil`; hooks never receive keys or credentials.
enum RDMTestStage: Sendable, Equatable {
    case sessionCheckpointPrepared
    case archiveInstalledBeforeRecoveryDelivery
}

struct RDMTestHooks: Sendable {
    var onCheckpointPrepared: (@Sendable () throws -> Void)?
    var onStage: (@Sendable (RDMTestStage) async throws -> Void)?
    var afterAtomicExchange: (@Sendable () throws -> Void)?

    init(onCheckpointPrepared: (@Sendable () throws -> Void)? = nil,
         onStage: (@Sendable (RDMTestStage) async throws -> Void)? = nil,
         afterAtomicExchange: (@Sendable () throws -> Void)? = nil) {
        self.onCheckpointPrepared = onCheckpointPrepared
        self.onStage = onStage
        self.afterAtomicExchange = afterAtomicExchange
    }

    func reach(_ stage: RDMTestStage) async throws {
        try await onStage?(stage)
    }
}
