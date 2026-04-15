import Evaluators
import Testing

@Suite("Evaluators")
struct EvaluatorsTests {
    @Test func moduleImports() {
        _ = ExactMatchEvaluator()
    }
}
