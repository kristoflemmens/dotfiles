#!/bin/bash
# Keeps this machine's own Brewfile in sync with what is actually installed,
# so an ad-hoc `brew install X` / `brew uninstall Y` ends up in chezmoi
# instead of silently drifting.
#
# Declared = Brewfile (shared) + the Brewfile of every overlay source
# (bin/lib/overlays.sh).
#
# Writes go to exactly one file, the machine's own: its overlay's Brewfile
# (personal or work). Without an overlay nothing is written, drift is only
# reported.
# - installed but declared nowhere   -> appended to the machine's own file
# - in the machine's own file but no longer installed -> removed from it
# - in the machine's own file and in the shared one -> removed from it
#   (the entry moved to the shared Brewfile)
# The shared Brewfile is curated by hand and never written: shared entries
# that aren't installed are only reported (`chezmoi apply` installs them).
# - deleted from a Brewfile since the last run but still installed -> an
#   uninstall request, not an ad-hoc install: kept out of the machine's own
#   file until bin/brew-cleanup.sh (on `chezmoi apply`) removes or keeps it
#
# The machine's own file is then applied to ~/.config/dotfiles-overlay/Brewfile,
# so that what this script wrote isn't reported as drift.
#
# Nothing is committed. Review with `chezmoi --config <overlay config> git
# diff` and commit, or move entries to the shared Brewfile.
#
# Runs automatically via a LaunchAgent (login + every 4 hours). Logs to
# ~/.local/state/dotfiles/logs/sync-brewfile.log.
#
# Usage: bin/sync-brewfile.sh

set -euo pipefail

SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=bin/lib/brewfiles.sh
. "${SOURCE_DIR}/bin/lib/brewfiles.sh"

target="$own_brewfile"

# Normalise Brewfile lines to `type "name"` so options/comments don't matter.
keys() {
  grep -hoE '^[a-z_]+ "[^"]+"' "$@" | sort -u || true
}

tmp_dump="$(mktemp)"
tmp_live="$(mktemp)"
tmp_declared="$(mktemp)"
tmp_add="$(mktemp)"
tmp_remove="$(mktemp)"
tmp_target="$(mktemp)"
tmp_pending="$(mktemp)"
tmp_shared="$(mktemp)"
trap 'rm -f "$tmp_dump" "$tmp_live" "$tmp_declared" "$tmp_add" "$tmp_remove" "$tmp_target" "$tmp_pending" "$tmp_shared"' EXIT

"$BREW" bundle dump --force --file="$tmp_dump"
keys "$tmp_dump" > "$tmp_live"
keys "${declared_files[@]}" > "$tmp_declared"

# Uninstall requests: deleted since the last run (or still pending), still
# installed, not declared again.
declared_last="${brew_removed%/*}/brewfile-declared"
mkdir -p "${brew_removed%/*}"
touch "$brew_removed"
{ [ -f "$declared_last" ] && comm -23 "$declared_last" "$tmp_declared"; cat "$brew_removed"; } |
  sort -u | comm -12 - "$tmp_live" | comm -23 - "$tmp_declared" > "$tmp_pending"
cp "$tmp_pending" "$brew_removed"
cp "$tmp_declared" "$declared_last"

comm -23 "$tmp_live" "$tmp_declared" | comm -23 - "$brew_removed" > "$tmp_add"
shared_missing="$(comm -13 "$tmp_live" <(keys "$shared_brewfile"))"

report_removed() {
  if [ -s "$brew_removed" ]; then
    echo "Deleted from a Brewfile but still installed (chezmoi apply offers to uninstall them):"
    sed 's/^/  /' "$brew_removed"
  fi
}

report_shared_missing() {
  if [ -n "$shared_missing" ]; then
    echo "In the shared Brewfile but not installed here (chezmoi apply installs them):"
    # shellcheck disable=SC2001
    sed 's/^/  /' <<< "$shared_missing"
  fi
}

if [ -z "$target" ]; then
  echo "==> No overlay Brewfile: reporting only."
  if [ -s "$tmp_add" ]; then
    echo "Installed but declared nowhere:"
    sed 's/^/  /' "$tmp_add"
  fi
  report_removed
  report_shared_missing
  exit 0
fi

comm -12 <(comm -13 "$tmp_live" "$tmp_declared") <(keys "$target") > "$tmp_remove"
# Entries that moved to the shared Brewfile are duplicates here.
comm -12 <(keys "$target") <(keys "$shared_brewfile") > "$tmp_shared"
sort -u "$tmp_remove" "$tmp_shared" -o "$tmp_remove"

# Rewrite the target: drop removed entries (with the description comment
# brew puts above them), then append new entries as `brew bundle dump`
# wrote them (options and description included).
awk -v remove_file="$tmp_remove" -v add_file="$tmp_add" -v dump_file="$tmp_dump" '
  function key(line) { match(line, /^[a-z_]+ "[^"]+"/); return substr(line, RSTART, RLENGTH) }
  BEGIN {
    while ((getline k < remove_file) > 0) remove[k] = 1
    while ((getline k < add_file) > 0) add[k] = 1
  }
  FILENAME != dump_file {
    if (/^# /) { pending = pending $0 "\n"; next }
    if (/^[a-z_]+ "/ && (key($0) in remove)) { pending = ""; next }
    printf "%s", pending; pending = ""; print
    next
  }
  /^# / { comment = $0; next }
  /^[a-z_]+ "/ && (key($0) in add) {
    if (comment != "") added = added comment "\n"
    added = added $0 "\n"
  }
  { comment = "" }
  END { printf "%s", pending; printf "%s", added }
' "$target" "$tmp_dump" > "$tmp_target"

changed=0
if ! cmp -s "$target" "$tmp_target"; then
  changed=1
  cp "$tmp_target" "$target"
fi

echo "==> Writing to: ${target}"
if [ -s "$tmp_add" ]; then
  echo "Added (installed but declared nowhere):"
  sed 's/^/  /' "$tmp_add"
fi
if [ -s "$tmp_shared" ]; then
  echo "Removed (in the shared Brewfile now):"
  sed 's/^/  /' "$tmp_shared"
fi
if grep -q . < <(comm -23 "$tmp_remove" "$tmp_shared"); then
  echo "Removed (no longer installed):"
  comm -23 "$tmp_remove" "$tmp_shared" | sed 's/^/  /'
fi
report_removed
report_shared_missing

# On every run, so a failed apply is made up for by the next one. No --force:
# a copy edited by hand is left alone, and the drift check reports it.
"$DOTFILES_CHEZMOI" --config "$own_config" apply "${HOME}/.config/dotfiles-overlay/Brewfile" ||
  echo "==> Couldn't apply ~/.config/dotfiles-overlay/Brewfile; the drift check reports it."

if [ "$changed" -eq 0 ]; then
  echo "==> ${target##*/} is up to date."
  exit 0
fi

echo "==> Updated ${target}. Review and commit it."
if command -v osascript >/dev/null 2>&1; then
  osascript -e 'display notification "Review the Brewfile changes in your dotfiles repo." with title "Brewfile updated" sound name "Funk"' >/dev/null 2>&1 || true
fi
