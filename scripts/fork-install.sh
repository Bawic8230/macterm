#!/usr/bin/env bash
# The fork's one way to build and install Macterm (AGENTS.md, "This fork").
#   1. scripts/check-fork.sh: the fork's changes are there, and their tests pass.
#   2. A Release build, signed with the local "Macterm Development" certificate.
#   3. The install to /Applications.
# The certificate gives each build the same designated requirement, so macOS
# keeps the folder and privacy permissions across builds. An ad-hoc build
# changes its cdhash at each build, and macOS asks again for each folder.
#   scripts/fork-install.sh            check + tests + build + install
#   scripts/fork-install.sh --no-test  check (no tests) + build + install
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${MACTERM_CODESIGN_IDENTITY:-Macterm Development}"
if ! security find-identity -v -p codesigning | grep -qF "\"$IDENTITY\""; then
  echo "ERROR: no code-signing identity \"$IDENTITY\" in the keychain." >&2
  echo "Make it with the steps in CONTRIBUTING.md (\"Keeping macOS permissions across Debug builds\")." >&2
  exit 1
fi

./scripts/check-fork.sh "$@"
MACTERM_CODESIGN_IDENTITY="$IDENTITY" mise exec -- ./scripts/build.sh
./scripts/install.sh
codesign -dr - /Applications/Macterm.app 2>&1 | tail -1
echo "Installed. Quit Macterm with Cmd+Q and open it again."
