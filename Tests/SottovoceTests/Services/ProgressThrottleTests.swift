import Testing
@testable import Sottovoce

struct ProgressThrottleTests {
    @Test func admitsTheFirstValueAndThenOnlyStepsOfAtLeastTheGivenSize() {
        let throttle = ProgressThrottle(step: 0.01)
        let admitted = [0, 0.004, 0.009, 0.01, 0.015, 0.02, 0.5, 0.499].filter(throttle.admits)
        #expect(admitted == [0, 0.01, 0.02, 0.5])
    }
}
