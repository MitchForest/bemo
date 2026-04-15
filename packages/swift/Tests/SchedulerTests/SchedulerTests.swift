import Scheduler
import Testing

@Suite("Scheduler")
struct SchedulerTests {
    @Test func moduleImports() {
        _ = FSRSScheduler()
    }
}
