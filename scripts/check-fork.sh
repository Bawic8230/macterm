#!/usr/bin/env bash
# Checks that the fork's changes are still in the tree, and runs their tests.
# Run it after each merge of upstream/main into ja-labels (AGENTS.md, "This fork").
#   scripts/check-fork.sh            symbols + the fork's tests
#   scripts/check-fork.sh --no-test  symbols only
set -euo pipefail
cd "$(dirname "$0")/.."

# file | text that must be in it
CHECKS=(
  "Macterm/Model/Pane.swift|titleBeforeFirstReport"
  "Macterm/Model/Pane.swift|static func displayName(ofProcess"
  "Macterm/Views/Terminal/GhosttyTerminalNSView.swift|sendsToTerminalBeforeAppKit"
  "Macterm/Views/Terminal/GhosttyTerminalNSView.swift|endsDictation"
  "Macterm/Views/Terminal/GhosttyTerminalNSView.swift|func firstRect"
  "Macterm/System/SystemDictation.swift|SystemDictation"
  "Macterm/App/AppState+Preview.swift|togglePreviewPanel"
  "Macterm/App/AppState+ClaudeModel.swift|ClaudeModelChoice"
  "Macterm/App/AppState+ClaudeSessionName.swift|renameClaudeSession"
  "Macterm/Model/Pane.swift|var shownAgentIcon"
  "Macterm/Model/AgentIcon.swift|AgentDeepSeek"
  "Macterm/Assets.xcassets/AgentDeepSeek.imageset/shark.svg|<path"
  "Macterm/Views/TabIcon.swift|tab.shownAgentIcon"
  "Macterm/System/ProcessInspector.swift|func environmentValue"
  "Macterm/Views/ClaudeRevive.swift|struct ClaudeReviveToolbarButton"
  "Macterm/Views/MainWindow.swift|ClaudeReviveToolbarButton()"
  "scripts/macterm-preview|preview.open"
  "scripts/fork-watch.sh|advisor"
)

missing=0
for c in "${CHECKS[@]}"; do
  file=${c%%|*}; text=${c#*|}
  if [[ ! -f $file ]] || ! grep -qF -- "$text" "$file"; then
    echo "MISSING: '$text' in $file"
    missing=1
  fi
done
if [[ $missing -ne 0 ]]; then
  echo "A change of the fork is gone. Apply it again before you install." >&2
  exit 1
fi
echo "Fork changes: all ${#CHECKS[@]} present."

[[ ${1:-} == --no-test ]] && exit 0
exec mise exec -- ./scripts/test.sh \
  -only-testing:MactermTests/PaneTitleTests \
  -only-testing:MactermTests/GhosttyTerminalNSViewTests \
  -only-testing:MactermTests/AgentIconTests \
  -only-testing:MactermTests/ClaudeReviveTests \
  -only-testing:MactermTests/ProcessInspectorTests \
  -only-testing:MactermTests/ControlCommandFreezeTests
