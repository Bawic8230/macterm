#!/bin/zsh
# Fork maintenance reminders for Bawic8230/macterm (this fork only).
#
# Runs daily from launchd (scripts/launchd/com.satoshi.macterm-fork-watch.plist).
# 1. Every day: shows a macOS notification for each new GitHub security
#    advisory of ghostty-org/ghostty (the engine in GhosttyKit) and of
#    macterm/macterm. Seen advisories are kept in $state/seen.txt.
# 2. On day 1 of the month: shows how many upstream commits ja-labels lacks.
#
# Usage: fork-watch.sh [--init | --monthly]
#   --init     record the current advisories as seen, show nothing
#   --monthly  do the monthly reminder now, whatever the day
emulate -L zsh
setopt err_return pipe_fail
export PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin

repo=${0:A:h:h}
state="$HOME/Library/Application Support/MactermForkWatch"
seen="$state/seen.txt"
log="$state/watch.log"
mkdir -p "$state"
touch "$seen"

say() { print -r -- "$(date '+%F %T') $*" >> "$log" }

notify() { # title, message
  /usr/bin/osascript - "$1" "$2" <<'OSA'
on run argv
  display notification (item 2 of argv) with title (item 1 of argv) sound name "Glass"
end run
OSA
  say "notified: $1 | $2"
}

check_advisories() { # init(0|1)
  local init=$1 r line id sev summary new=0
  for r in ghostty-org/ghostty macterm/macterm; do
    gh api "/repos/$r/security-advisories?per_page=100" \
      --jq '.[] | [.ghsa_id, .severity, .summary] | @tsv' > "$state/adv.tmp" || {
      say "advisory fetch failed for $r"; continue; }
    while IFS=$'\t' read -r id sev summary; do
      [[ -n $id ]] || continue
      grep -qx -- "$id" "$seen" && continue
      print -r -- "$id" >> "$seen"
      (( init )) && continue
      new=1
      notify "Macterm: ${r:t} の脆弱性 ($sev)" "$summary — Claude に「Macterm 更新して」"
    done < "$state/adv.tmp"
  done
  rm -f "$state/adv.tmp"
  (( init )) && say "init: $(wc -l < "$seen" | tr -d ' ') advisories marked seen"
  (( init || new )) || say "no new advisories"
}

monthly() {
  git -C "$repo" fetch -q upstream || { say "fetch upstream failed"; return 1; }
  local n
  n=$(git -C "$repo" rev-list --count ja-labels..upstream/main)
  notify "Macterm 月次更新の日" "本家に未取り込みの変更が ${n} コミットあります。Claude に「Macterm 更新して」"
}

case ${1:-} in
  --init) check_advisories 1 ;;
  --monthly) monthly ;;
  *)
    check_advisories 0
    [[ $(date +%d) == 01 ]] && monthly
    ;;
esac
return 0
