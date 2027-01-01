#!/usr/bin/env bats
# bin/sync-brewfile.sh against fixture Brewfiles. brew and osascript are
# stubs: `brew bundle dump` writes $BATS_TEST_TMPDIR/live (what is
# "installed"). The machine's own Brewfile is an overlay's ($own).

load helpers

setup() {
  common_setup

  cat > "$BATS_TEST_TMPDIR/stubs/brew" <<'STUB'
#!/bin/bash
for a; do case $a in --file=*) cp "$BATS_TEST_TMPDIR/live" "${a#--file=}";; esac; done
STUB
  printf '#!/bin/bash\n' > "$BATS_TEST_TMPDIR/stubs/osascript"
  chmod +x "$BATS_TEST_TMPDIR"/stubs/*
  export PATH="$BATS_TEST_TMPDIR/stubs:$PATH" BREW="$BATS_TEST_TMPDIR/stubs/brew"

  printf 'brew "git"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  overlay personal
  own="$BATS_TEST_TMPDIR/sources/personal/dot_config/dotfiles-overlay/Brewfile"
  mkdir -p "${own%/*}"
  : > "$own"
}

installed() { printf '%s\n' "$@" > "$BATS_TEST_TMPDIR/live"; }
sync() { run "$src/bin/sync-brewfile.sh"; [ "$status" -eq 0 ]; }
pending() { cat "$HOME/.local/state/dotfiles/brewfile-removed"; }

@test "an ad-hoc install is appended to the overlay Brewfile with its description" {
  installed 'brew "git"' '# Friendly cat' 'brew "bat"'
  sync
  [ "$(cat "$own")" = $'# Friendly cat\nbrew "bat"' ]
  [ "$(cat "$src/dot_config/dotfiles-base/Brewfile")" = 'brew "git"' ]
}

@test "an uninstalled entry leaves the overlay Brewfile together with its comment" {
  printf '# Friendly cat\nbrew "bat"\n# Search\nbrew "ripgrep"\n' > "$own"
  installed 'brew "git"' 'brew "ripgrep"'
  sync
  [ "$(cat "$own")" = $'# Search\nbrew "ripgrep"' ]
}

@test "the shared Brewfile is only reported, never written" {
  printf 'brew "git"\nbrew "jq"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  installed 'brew "git"'
  sync
  [[ $output == *'not installed here'*'brew "jq"'* ]]
  [ "$(cat "$src/dot_config/dotfiles-base/Brewfile")" = $'brew "git"\nbrew "jq"' ]
}

@test "an entry deleted from a Brewfile is held back as an uninstall request" {
  printf 'brew "git"\nbrew "jq"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  installed 'brew "git"' 'brew "jq"'
  sync
  printf 'brew "git"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  sync
  [ ! -s "$own" ]
  [ "$(pending)" = 'brew "jq"' ]
  # Still pending on the next run, until it is uninstalled.
  sync
  [ "$(pending)" = 'brew "jq"' ]
  installed 'brew "git"'
  sync
  [ ! -s "$HOME/.local/state/dotfiles/brewfile-removed" ]
}

@test "declaring an entry again cancels its uninstall request" {
  printf 'brew "git"\nbrew "jq"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  installed 'brew "git"' 'brew "jq"'
  sync
  printf 'brew "git"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  sync
  printf 'brew "jq"\n' > "$own"
  sync
  [ ! -s "$HOME/.local/state/dotfiles/brewfile-removed" ]
}

@test "after brew-cleanup clears the requests, a kept package is recorded" {
  printf 'brew "git"\nbrew "jq"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  installed 'brew "git"' 'brew "jq"'
  sync
  printf 'brew "git"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  sync
  rm "$HOME/.local/state/dotfiles/brewfile-removed"   # what brew-cleanup.sh does
  sync
  [ "$(cat "$own")" = 'brew "jq"' ]
}

@test "without an overlay, drift is only reported" {
  rm -r "$HOME/.config/chezmoi-personal" "$BATS_TEST_TMPDIR/sources/personal"
  installed 'brew "git"' 'brew "bat"'
  sync
  [[ $output == *'reporting only'*'brew "bat"'* ]]
  [ ! -e "$own" ]
}

@test "an entry that moved to the shared Brewfile leaves the overlay Brewfile" {
  printf 'brew "git"\nbrew "bats-core"\n' > "$src/dot_config/dotfiles-base/Brewfile"
  printf '# Testing\nbrew "bats-core"\n# Friendly cat\nbrew "bat"\n' > "$own"
  installed 'brew "git"' 'brew "bats-core"' 'brew "bat"'
  sync
  [ "$(cat "$own")" = $'# Friendly cat\nbrew "bat"' ]
  [[ $output == *'in the shared Brewfile now'*'brew "bats-core"'* ]]
  [ ! -s "$HOME/.local/state/dotfiles/brewfile-removed" ]
}

@test "the overlay Brewfile is applied, so what sync wrote isn't drift" {
  overlay another   # sorts first, but has no Brewfile
  installed 'brew "git"' 'brew "bat"'
  sync
  [ "$(cat "$BATS_TEST_TMPDIR/chezmoi.log")" = "personal apply $HOME/.config/dotfiles-overlay/Brewfile" ]
}

@test "a failed apply is reported and retried on the next run" {
  installed 'brew "git"' 'brew "bat"'
  touch "$BATS_TEST_TMPDIR/fail-personal"
  sync
  [[ $output == *"Couldn't apply"*'Updated'* ]]
  rm "$BATS_TEST_TMPDIR/fail-personal"
  sync
  [ "$(grep -c '^personal apply ' "$BATS_TEST_TMPDIR/chezmoi.log")" -eq 2 ]
  [[ $output != *"Couldn't apply"* ]]
}
