# Sourced by the Brewfile scripts; expects SOURCE_DIR (this repo). Sets:
#   BREW               the brew to call (scripts run without the shell's PATH;
#                      tests point it at a stub)
#   overlay_brewfiles  the Brewfile of every overlay that has one
#   declared_files     every Brewfile this machine declares, in install order:
#                      Brewfile (shared) first, then the overlay Brewfiles
#   own_brewfile       this machine's own Brewfile (its overlay's), where
#                      sync-brewfile writes; empty without an overlay
#   own_config         the chezmoi config of that overlay
#   brew_removed       entries deleted from a Brewfile but still installed:
#                      sync-brewfile writes it, brew-cleanup.sh clears it
# shellcheck shell=bash disable=SC2034

# shellcheck source=bin/lib/overlays.sh
. "${SOURCE_DIR}/bin/lib/overlays.sh"

BREW="${BREW:-/opt/homebrew/bin/brew}"

overlay_brewfiles=()
own_config=""
for _i in ${overlay_sources[@]+"${!overlay_sources[@]}"}; do
  _brewfile="${overlay_sources[$_i]}/dot_config/dotfiles-overlay/Brewfile"
  [ -f "$_brewfile" ] || continue
  overlay_brewfiles+=("$_brewfile")
  own_config="${own_config:-${overlay_configs[$_i]}}"
done
unset _i _brewfile

shared_brewfile="${SOURCE_DIR}/dot_config/dotfiles-base/Brewfile"
declared_files=("$shared_brewfile" ${overlay_brewfiles[@]+"${overlay_brewfiles[@]}"})

own_brewfile="${overlay_brewfiles[0]:-}"

brew_removed="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/brewfile-removed"
