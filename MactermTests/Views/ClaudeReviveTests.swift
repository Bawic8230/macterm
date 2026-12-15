import Foundation
@testable import Macterm
import Testing

struct ClaudeReviveTests {
    private let plan = """
    {"todo": [{"id": "a", "tab": 6, "name": "Finder", "deepseek": false}],
     "skipped": [{"id": "b", "tab": 16, "name": "UGREEN", "deepseek": true, "reason": "作業中"}],
     "done": 0, "failed": null, "again": 0}
    """

    @Test
    func confirmation_lists_the_sessions_and_the_reasons() throws {
        let report = try #require(ClaudeRevive.decode(plan))
        let text = ClaudeRevive.confirmText(report)
        #expect(report.todo.map(\.id) == ["a"])
        #expect(text.contains("6  Finder"))
        #expect(text.contains("16  UGREEN（作業中）"))
        #expect(text.contains("書きかけの文は消えます"))
    }

    @Test
    func failure_shows_the_command_that_resumes_by_hand() throws {
        let report = try #require(ClaudeRevive.decode("""
        {"todo": [], "skipped": [], "done": 2, "again": 0,
         "failed": {"id": "a", "tab": 6, "name": "Finder", "deepseek": false, "message": "止まった", "command": "claude --resume a"}}
        """))
        let text = try ClaudeRevive.failureText(report, #require(report.failed))
        #expect(text.contains("claude --resume a"))
        #expect(text.contains("2 件は開き直しました"))
    }

    @Test
    func output_that_is_not_a_report_is_refused() {
        #expect(ClaudeRevive.decode("Macterm に接続できません") == nil)
    }
}
