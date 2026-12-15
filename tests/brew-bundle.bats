#!/usr/bin/env bats
# bin/brew-bundle.sh (and the bin/brew-cleanup.sh it ends with) against
# fixture Brewfiles. The brew stub logs each call as `<command> <file
# contents>`, so a test sees which Brewfile was installed in which order.

load helpers

setup() {
  common_setup
  log="$BATS_TEST_TMPDIR/brew.log"

  cat > "$BATS_TEST_TMPDIR/stubs/brew" <<'STUB'
#!/bin/bash
for a; do case $a in --file=*) file=${a#--file=};; esac; done
echo "$2 $(tr '\n' ' ' < "$file")" >> "$BATS_TEST_TMPDIR/brew.log"
grep -q 'brew "broken"' "$file" && exit 1
exit 0
STUB
  chmod +x "$BATS_TEST_TMPDIR/stubs/brew"
  export BREW="$BATS_TEST_TMPDIR/stubs/brew"

  printf 'brew "git"\n' > "$src/dot_config/dotfiles-base/Brewfile"
}

@test "installs the shared Brewfile, then each overlay's, then cleans up over all of them" {
  overlay personal 'brew "bat"'
  overlay work 'brew "jq"'
  run "$src/bin/brew-bundle.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$log")" = 'install brew "git" 
install brew "bat" 
install brew "jq" 
cleanup brew "git" brew "bat" brew "jq" ' ]
}

@test "an overlay that keeps its Brewfile in the source root is still installed" {
  overlay legacy
  printf 'brew "old-place"\n' > "$BATS_TEST_TMPDIR/sources/legacy/Brewfile"
  run "$src/bin/brew-bundle.sh"
  [ "$status" -eq 0 ]
  grep -q 'old-place' "$BATS_TEST_TMPDIR/brew.log"
}

@test "without an overlay only the shared Brewfile is installed" {
  run "$src/bin/brew-bundle.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$log")" = 'install brew "git" 
cleanup brew "git" ' ]
}

@test "a failing Brewfile stops the run before the cleanup" {
  overlay personal 'brew "broken"'
  overlay work 'brew "jq"'
  run "$src/bin/brew-bundle.sh"
  [ "$status" -ne 0 ]
  [ "$(cat "$log")" = 'install brew "git" 
install brew "broken" ' ]
}

@test "only overlay configs count: an overlay without a Brewfile, a stray chezmoi-* dir" {
  overlay personal
  mkdir -p "$HOME/.local/share/chezmoi-logs"
  printf 'brew "stray"\n' > "$HOME/.local/share/chezmoi-logs/Brewfile"
  run "$src/bin/brew-bundle.sh"
  [ "$status" -eq 0 ]
  [ "$(grep -c '^install' "$log")" -eq 1 ]
}

@test "cleanup without a terminal only lists and keeps the uninstall requests" {
  mkdir -p "$HOME/.local/state/dotfiles"
  echo 'brew "jq"' > "$HOME/.local/state/dotfiles/brewfile-removed"
  run "$src/bin/brew-cleanup.sh" < /dev/null
  [ "$status" -eq 0 ]
  [[ $output == *'No terminal: nothing uninstalled'* ]]
  [ -s "$HOME/.local/state/dotfiles/brewfile-removed" ]
}

@test "cleanup: a requested type no Brewfile lists any more gets a placeholder entry" {
  mkdir -p "$HOME/.local/state/dotfiles"
  printf 'krew "resource-capacity"\nbrew "jq"\n' > "$HOME/.local/state/dotfiles/brewfile-removed"
  run "$src/bin/brew-cleanup.sh" < /dev/null
  [ "$status" -eq 0 ]
  [ "$(cat "$log")" = 'cleanup brew "git" krew "dotfiles-cleanup-placeholder" ' ]
}

@test "cleanup: no placeholder for a type a Brewfile still lists, or without requests" {
  overlay personal 'krew "ctx"'
  mkdir -p "$HOME/.local/state/dotfiles"
  echo 'krew "ns"' > "$HOME/.local/state/dotfiles/brewfile-removed"
  run "$src/bin/brew-cleanup.sh" < /dev/null
  rm "$HOME/.local/state/dotfiles/brewfile-removed"
  run "$src/bin/brew-cleanup.sh" < /dev/null
  [ "$(cat "$log")" = 'cleanup brew "git" krew "ctx" 
cleanup brew "git" krew "ctx" ' ]
}
