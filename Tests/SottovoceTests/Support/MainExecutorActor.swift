/// Fakes and their call log run on the main executor, the same one as the coordinator.
/// A call between them then needs no hop, so the coordinator's code around a fake call runs
/// in one main-actor job, and a test observing the log also sees the state the coordinator
/// reached right after that call.
protocol MainExecutorActor: Actor {}

extension MainExecutorActor {
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        MainActor.sharedUnownedExecutor
    }
}
