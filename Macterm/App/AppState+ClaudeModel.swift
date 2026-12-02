import AppKit
import os

private let logger = Logger(subsystem: appBundleID, category: "ClaudeModel")

/// A Claude model that the sidebar's "Claude Model" menu can switch a tab's
/// Claude Code session to. The switch types `/model <id>` into the session.
/// `/model` is an immediate command, which Claude Code accepts also while it
/// works. This list is the only thing to update when a model ships or
/// retires. Claude Code refuses a model that the account cannot use, and the
/// model then does not change.
struct ClaudeModelChoice: Identifiable, Equatable {
    let title: String
    let id: String

    static let all: [ClaudeModelChoice] = [
        ClaudeModelChoice(title: "Opus 5.5", id: "claude-opus-5-5"),
        ClaudeModelChoice(title: "Opus 5", id: "claude-opus-5"),
        ClaudeModelChoice(title: "Opus 4.8", id: "claude-opus-4-8"),
        ClaudeModelChoice(title: "Opus 4.7", id: "claude-opus-4-7"),
        ClaudeModelChoice(title: "Opus 4.6", id: "claude-opus-4-6"),
        ClaudeModelChoice(title: "Fable 5.2", id: "claude-fable-5-2"),
        ClaudeModelChoice(title: "Fable 5.1", id: "claude-fable-5-1"),
        ClaudeModelChoice(title: "Sonnet 5.5", id: "claude-sonnet-5-5"),
        ClaudeModelChoice(title: "Sonnet 5", id: "claude-sonnet-5"),
        ClaudeModelChoice(title: "Haiku 5.5", id: "claude-haiku-5-5"),
        ClaudeModelChoice(title: "Haiku 4.5", id: "claude-haiku-4-5-20251001"),
    ]

    /// What is typed into the session (without the submitting Return).
    var command: String { "/model \(id)" }
}

extension AppState {
    /// Switch the tab's Claude session to `model`.
    @discardableResult
    func switchClaudeModel(_ model: ClaudeModelChoice, in tab: TerminalTab) -> Bool {
        guard submitToClaude(model.command, in: tab) else { return false }
        logger.info("switched Claude model to \(model.id, privacy: .public)")
        return true
    }
}
