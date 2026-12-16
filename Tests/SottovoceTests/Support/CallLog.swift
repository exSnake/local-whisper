/// The calls the fakes received, in the order they arrived.
actor CallLog: MainExecutorActor {
    private(set) var entries: [String] = []

    func record(_ entry: String) {
        entries.append(entry)
    }
}
