import AppKit
import os

private let logger = Logger(subsystem: appBundleID, category: "ClaudeSessionName")

/// Claude Code titles its terminal `<status glyph> <session name>`: `✳` while
/// idle, a spinner frame while working. A tab that runs Claude has the name of
/// that session. The session name is the single source of the tab's name: the
/// glyph is dropped for display (the tab's own badge shows the activity), and
/// a rename from Macterm becomes a `/rename` of the session.
enum ClaudeSessionName {
    /// Glyphs Claude Code puts in front of the session name.
    private static let statusGlyphs: Set<Character> = ["✳", "✢", "✶", "✻", "✽", "·", "*", "◐", "◓", "◑", "◒"]

    /// `title` without Claude Code's leading status glyph. A title that is
    /// only the glyph, or that does not start with one, comes back unchanged.
    static func strippingStatusGlyph(_ title: String) -> String {
        guard let first = title.first, isStatusGlyph(first) else { return title }
        let rest = title.dropFirst()
        guard rest.first == " " else { return title }
        let name = rest.drop(while: { $0 == " " })
        return name.isEmpty ? title : String(name)
    }

    /// What is typed into the session (without the submitting Return).
    static func renameCommand(_ name: String) -> String {
        "/rename \(name)"
    }

    private static func isStatusGlyph(_ character: Character) -> Bool {
        if statusGlyphs.contains(character) { return true }
        // Braille spinner frames (U+2800–U+28FF).
        guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else { return false }
        return (0x2800 ... 0x28FF).contains(scalar.value)
    }
}

extension AppState {
    /// The pane in `tab` that runs Claude Code: the focused pane when it is
    /// one, else the first. Nil when no pane of the tab runs Claude, so a
    /// slash command never lands in a plain shell.
    func claudePane(in tab: TerminalTab) -> Pane? {
        let claudePanes = tab.splitRoot.allPanes().filter { $0.agentIcon == .claude }
        if let focused = tab.focusedPaneID, let pane = claudePanes.first(where: { $0.id == focused }) {
            return pane
        }
        return claudePanes.first
    }

    /// Type `line` and Return into the tab's Claude session. The text goes
    /// through the paste path and Return through the key-encoding path, so
    /// the line is submitted, not pasted with a literal newline. False when
    /// the tab has no live Claude pane.
    @discardableResult
    func submitToClaude(_ line: String, in tab: TerminalTab) -> Bool {
        guard let pane = claudePane(in: tab), let view = SurfaceRegistry.shared.view(of: pane) else {
            logger.info("no live Claude pane in tab \(tab.id.uuidString, privacy: .public)")
            return false
        }
        guard view.sendText(line) else { return false }
        // 36 = Return, on the next turn so that the pasted text is in
        // Claude Code's input before the submit comes.
        DispatchQueue.main.async {
            _ = view.sendKey(keyCode: 36, mods: [])
        }
        return true
    }

    /// A rename of a tab that runs Claude Code renames the session
    /// (`/rename <name>`) and keeps no custom title, so the tab goes on with
    /// the session's name, also after a `/rename` typed in Claude. True when
    /// the rename went to the session.
    func renameClaudeSession(in tab: TerminalTab, to title: String?) -> Bool {
        let name = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !name.isEmpty, submitToClaude(ClaudeSessionName.renameCommand(name), in: tab) else { return false }
        logger.info("renamed Claude session in tab \(tab.id.uuidString, privacy: .public)")
        return true
    }
}
