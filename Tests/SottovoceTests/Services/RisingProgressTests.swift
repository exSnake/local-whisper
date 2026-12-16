import Synchronization
import Testing
@testable import Sottovoce

struct RisingProgressTests {
    private func passed(_ values: [Double], step: Double = 0.01, ceiling: Double = 0.99) -> [Double] {
        let progress = RisingProgress(step: step, ceiling: ceiling)
        var passed: [Double] = []
        for value in values {
            progress.report(value) { passed.append($0) }
        }
        return passed
    }

    @Test func passesTheFirstValueAndThenOnlyRisesOfAtLeastOneStep() {
        #expect(passed([0, 0.004, 0.009, 0.01, 0.015, 0.02, 0.5]) == [0, 0.01, 0.02, 0.5])
    }

    @Test func componentsThatRestartNeverMakeItFallOrReachOne() {
        #expect(passed([0, 0.5, 1, 0.5, 1, 0.5, 1, 0.5]) == [0, 0.5, 0.99])
    }

    @Test func risesAgainAfterAComponentRestartsBelowTheLastValue() {
        #expect(passed([0, 0.3, 0.1, 0.2, 0.4]) == [0, 0.3, 0.4])
    }

    @Test func concurrentReportsArePassedOnInRisingOrder() async {
        let progress = RisingProgress(step: 0.001, ceiling: 0.99)
        let passed = Collected()
        await withTaskGroup(of: Void.self) { group in
            for index in 0..<500 {
                group.addTask {
                    progress.report(Double(index % 250) / 250) { value in
                        passed.values.withLock { $0.append(value) }
                    }
                }
            }
        }
        let values = passed.values.withLock { $0 }
        #expect(values == values.sorted())
        #expect(Set(values).count == values.count)
    }
}

/// Values passed on by concurrent reports, shared by reference with every task.
private final class Collected: Sendable {
    let values = Mutex<[Double]>([])
}
