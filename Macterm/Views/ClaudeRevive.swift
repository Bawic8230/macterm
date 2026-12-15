import AppKit
import os
import SwiftUI

private let logger = Logger(subsystem: appBundleID, category: "ClaudeRevive")

/// Restarts the Claude Code sessions whose program file an update deleted,
/// each in its own tab and with its own conversation.
///
/// `~/.local/bin/claude-revive` does the work and has the rules of which
/// session to restart. This type asks the user, runs the script and shows the
/// result. The texts are in Japanese only, as the script's reasons are.
@MainActor
@Observable
final class ClaudeRevive {
    static let shared = ClaudeRevive()

    private(set) var isRunning = false

    /// The output of `claude-revive --json`.
    struct Report: Decodable, Equatable {
        struct Row: Decodable, Equatable {
            let id: String
            let tab: Int
            let name: String
            let deepseek: Bool
            /// Why the script leaves this session alone.
            var reason: String?
            /// What went wrong, and the command that resumes it by hand.
            var message: String?
            var command: String?
        }

        let todo: [Row]
        let skipped: [Row]
        let done: Int
        let failed: Row?
        /// Restarted sessions that an update made stale again meanwhile.
        let again: Int
    }

    nonisolated private static var script: String {
        NSHomeDirectory() + "/.local/bin/claude-revive"
    }

    func start(_ appState: AppState) async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }

        guard let plan = await Self.run(["--dry-run", "--json"], timeout: .seconds(60)) else {
            return await Self.showFailure("対象を調べられませんでした", Self.script + " を確認してください。")
        }
        guard !plan.todo.isEmpty else {
            if plan.skipped.isEmpty {
                appState.presentToast("開き直す必要はありません")
            } else {
                await Self.showFailure("いま開き直せる Claude はありません", Self.skippedText(plan.skipped))
            }
            return
        }
        guard await Self.confirm(plan) else { return }

        // Only the sessions that the user saw: the set can change while the
        // question is open.
        let ids = plan.todo.map(\.id).joined(separator: ",")
        // The script bounds each step itself. A kill in the middle leaves a
        // tab without its Claude, so this bound is only for a script that hangs.
        guard let result = await Self.run(["-y", "--json", "--id", ids], timeout: .seconds(3600)) else {
            return await Self.showFailure("結果を確認できませんでした", "各タブの状態を確認してください。")
        }
        if let failed = result.failed {
            await Self.showFailure("\(failed.tab)番「\(failed.name)」で止まりました", Self.failureText(result, failed))
        } else {
            appState.presentToast("\(result.done) 件を開き直しました", subtitle: Self.resultNote(result))
        }
    }

    private static func run(_ arguments: [String], timeout: Duration) async -> Report? {
        // The script leaves out the session that it runs in. The app has none.
        var environment = ProcessInfo.processInfo.environment
        environment["MACTERM_SESSION"] = nil
        guard let outcome = await ProcessRunner.run(script, arguments, environment: environment, timeout: timeout) else { return nil }
        guard let report = decode(outcome.stdout) else {
            logger.error("claude-revive exited \(outcome.status): \(outcome.stderr, privacy: .public)")
            return nil
        }
        return report
    }

    nonisolated static func decode(_ output: String) -> Report? {
        try? JSONDecoder().decode(Report.self, from: Data(output.utf8))
    }

    // MARK: - Texts

    nonisolated static func confirmText(_ plan: Report) -> String {
        var parts = [
            "入力欄の書きかけの文は消えます。会話は残ります。",
            plan.todo.map { "\($0.tab)  \($0.name)" }.joined(separator: "\n"),
        ]
        if !plan.skipped.isEmpty { parts.append(skippedText(plan.skipped)) }
        return parts.joined(separator: "\n\n")
    }

    nonisolated static func skippedText(_ rows: [Report.Row]) -> String {
        "飛ばすタブ:\n" + rows.map { "\($0.tab)  \($0.name)（\($0.reason ?? "")）" }.joined(separator: "\n")
    }

    nonisolated static func failureText(_ result: Report, _ failed: Report.Row) -> String {
        """
        \(failed.message ?? "")

        \(result.done) 件は開き直しました。残りには触っていません。このタブを手で戻すコマンド:
        \(failed.command ?? "")
        """
    }

    nonisolated static func resultNote(_ result: Report) -> String? {
        if result.again > 0 { return "途中で自動更新が入りました。もう一度押してください" }
        if !result.skipped.isEmpty { return "\(result.skipped.count) 件は飛ばしました" }
        return nil
    }

    // MARK: - Sheets

    private static func confirm(_ plan: Report) async -> Bool {
        let alert = NSAlert()
        alert.messageText = "\(plan.todo.count) 件の Claude を開き直しますか？"
        alert.informativeText = confirmText(plan)
        alert.addButton(withTitle: "開き直す")
        alert.addButton(withTitle: "キャンセル").keyEquivalent = "\u{1b}"
        return await show(alert) == .alertFirstButtonReturn
    }

    private static func showFailure(_ title: String, _ text: String) async {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        _ = await show(alert)
    }

    private static func show(_ alert: NSAlert) async -> NSApplication.ModalResponse {
        guard let window = SSHLoginPrompts.sheetParent() else { return alert.runModal() }
        return await withCheckedContinuation { continuation in
            alert.beginSheetModal(for: window) { continuation.resume(returning: $0) }
        }
    }
}

/// The toolbar button of `ClaudeRevive`. It shows a spinner while it works.
struct ClaudeReviveToolbarButton: View {
    @Environment(AppState.self)
    private var appState

    private let title = "Claude を開き直す"
    private let help = "自動更新で古くなった Claude を、同じタブで同じ会話のまま開き直します"

    var body: some View {
        Button {
            Task { await ClaudeRevive.shared.start(appState) }
        } label: {
            if ClaudeRevive.shared.isRunning {
                ProgressView().controlSize(.small)
            } else {
                Label(title, systemImage: "arrow.clockwise")
            }
        }
        .disabled(ClaudeRevive.shared.isRunning)
        .help(help)
        .accessibilityLabel(title)
    }
}
