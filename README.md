# dotfiles

Personal macOS dotfiles and machine bootstrap, managed with [chezmoi](https://www.chezmoi.io/).
Public and generic: nothing machine-, employer- or client-specific lives
here. That comes from a private overlay repo per Mac, personal or work (see
[Overlays](#overlays)).

## What's in here

- Shell: zsh without a framework. `.zshenv`, `.zprofile`, `.zshrc`,
  `~/.config/zsh/path.zsh` (PATH setup shared by `.zshenv` and `.zprofile`, see
  comments there). Prompt: Starship (`~/.config/starship.toml`, Tokyo Night
  preset; on the right exit status, duration, terraform, Azure (from the
  overlay's fragment) and the kube context, production in red). `cd` jumps
  through zoxide (`cd homelab`; `cdi` picks with fzf, `wd` is an alias). fzf: ctrl-r searches history,
  ctrl-t inserts a file, `**<tab>` completes paths, processes and hosts.
- Replacements under the classic name: `cat` (bat), `top` (btop), `df` (duf),
  `dig` (doggo; `+trace` and other dig-only options run the real dig). Under
  their own name: `fd`, `rg`, `dust` (du), `tldr` (short examples per command).
- zsh plugins via antidote, listed in `~/.config/zsh/plugins.txt` (oh-my-zsh
  alias sets for git, kubectl, brew and eza without the framework,
  autosuggestions, syntax highlighting); an overlay adds
  `~/.config/dotfiles-overlay/zsh/plugins.txt`. `antidote update` updates the
  clones. Completions: zsh's own plus what Homebrew packages install.
- Git: `.gitconfig` (delta side-by-side as pager, Tokyo Night theme from `~/.config/bat/themes`), global ignore in `~/.config/git/ignore`, commit signing via
  1Password with `~/.ssh/allowed_signers` for verification, `~/.git-template`
  with a prek/pre-commit hook
- SSH client config (1Password agent, colima + `~/.ssh/config.d/*.conf` includes)
- lazygit (`~/.config/lazygit`, also on macOS): diffs through delta (settings from `.gitconfig`), and `e` from
  lazygit.nvim opens the file in the surrounding Neovim (`nvim-remote`)
- VS Code user settings, Ghostty, gh, colima template, OpenLogi (app
  settings and per-model mouse settings, merged into its config.toml), herdr
  (preferences merged into its config.toml), 1Password (preferences merged
  into the app's `settings.json` once the app has created it; the drift check
  skips it, as macOS keeps LaunchAgents out of other apps' data)
- Rectangle: `RectangleConfig.json` (an export from Rectangle's settings),
  staged for Rectangle's own import by `run_onchange_after_05`
- Neovim: `~/.config/nvim` is cloned from the kickstart.nvim fork when missing
  (`.chezmoiexternals/nvim.yaml`) and never pulled; commit and push in the fork
- Agent skills and MCP servers, installed by APM into each agent (see
  [Agent skills and MCP servers](#agent-skills-and-mcp-servers))
- `~/.config/dotfiles-base/Brewfile` (shared, curated by hand); each overlay adds its own, maintained by `bin/sync-brewfile.sh`
- `macos-defaults.tsv` — Dock, Finder, trackpad, keyboard defaults
- Scripts run by `chezmoi apply`:
  - `run_once_before_01` install Homebrew
  - `run_onchange_before_02` `bin/brew-bundle.sh`: `brew bundle install` for the shared `Brewfile`, then for each overlay's, then `bin/brew-cleanup.sh` offers to uninstall what no Brewfile declares any more. Overlays have no brew script of their own
  - `run_onchange_after_02` apply `macos-defaults.tsv`
  - `run_onchange_after_03` (re)load the LaunchAgents listed in `.chezmoidata.yaml`
  - `run_onchange_after_05` put `RectangleConfig.json` where Rectangle imports it
    on its next launch (after asking); re-export over the file to change it
  - `run_onchange_after_06` agent skills and MCP servers: `apm install --global`; runs when a layer's `apm.yml` changes
  - `run_onchange_after_08` sets the Docker CLI keys (colima context, buildx alias and plugin dir) plus the overlay's `credHelpers` in `~/.docker/config.json`, leaving the rest to Docker; the `credHelpers` also go into helm's registry config
  - `run_onchange_after_09` lets herdr install its integration (`herdr integration install`) for each coding agent the machine has (claude, opencode); herdr owns those hook/plugin files, so chezmoi doesn't keep them
  - `run_onchange_after_10` reruns `bin/brew-cleanup.sh` when `bin/sync-brewfile.sh` recorded new uninstall requests (a Brewfile entry deleted while no Brewfile changed since)
  - `run_onchange_after_11` sudo with the Apple Watch or Touch ID, also inside herdr/tmux: builds [pam-watchid](https://github.com/mostpinkest/pam-watchid) (not in Homebrew; `pamWatchid` in `.chezmoidata.yaml` pins the commit and archive checksum) into `/usr/local/lib/pam`, and owns `/etc/pam.d/sudo_local`: `pam_reattach` (Brewfile), `pam_watchid`, then `pam_tid` as fallback. The `pam_watchid` line is written only once the module is installed. Needs sudo: without a terminal it prints what to do and keeps running on every apply until done (its rendered content checks the live file, unlike the other scripts)

## Agent rules and plugins

`~/.claude/rules/*.md` holds rules Claude Code loads in every project
(`dot_claude/rules/`); `~/.claude/CLAUDE.md` is left to installers such as
graphify. Third-party Claude plugins are enabled in
`~/.config/dotfiles-base/claude-settings.jsonc`, their marketplace pinned by tag:
ponytail (lazy senior dev mode), with `rules/ponytail.md` so it lists its
shortcuts instead of writing `shortcut:` comments in code, and i-have-adhd
(replies shaped for an ADHD reader), on in every session through the flag file
`~/.claude/.i-have-adhd-always`.

## Agent skills and MCP servers

[APM](https://microsoft.github.io/apm/) installs them at user scope, into
every agent in the manifest's `targets` (`~/.claude/skills/` and
`~/.claude.json` for Claude Code). `~/.apm/apm.yml` depends on the two
layers, each a local APM package with its own `apm.yml`:
`~/.config/dotfiles-base/apm.yml` for every Mac and, from an overlay,
`~/.config/dotfiles-overlay/apm.yml`. `dot_apm/modify_apm.yml` owns the
dependencies and the targets (`claude`, plus an overlay `apm.yml`'s
`targets:`) and leaves the rest to APM.

- **Skills:** under `dependencies.apm`, one entry per skill, written out in
  full: `git` (the repository URL), `path` (the skill's directory) and `ref`
  (a tag or commit). No shorthand, and no `skills:` selection: at user scope
  APM parks one for Claude instead of installing it.
- **MCP servers:** under `dependencies.mcp`, self-defined (`registry: false`)
  with the version pinned in the command. Secrets stay in 1Password: the
  command runs under `op run --env-file`, whose file holds only `op://`
  references.
- **Own skills:** in a chezmoi source, linked into each agent's skills
  directory (`dot_claude/skills/symlink_<name>.tmpl`), so an edit is live
  at once.

To add one, add it to a layer and apply; an `apm install -g <pkg>` (or
`--mcp`) shows up as drift until it's in a layer. A removed entry is
uninstalled on the next apply.

Renovate proposes newer versions every Monday (`.github/renovate-apm.json`,
a preset the overlays extend): one pull request for the skills, one per MCP
server, one for GitHub Actions (pinned to a commit) and one for the shared
workflows. Each repository runs it itself (`.github/workflows/renovate.yml`),
as a GitHub App: the variable `RENOVATE_APP_CLIENT_ID` and the secret
`RENOVATE_APP_PRIVATE_KEY`. Nothing merges by itself: a skill is instructions
for an agent, so read its diff, and try an MCP server on the Mac. A skill
pinned to a commit follows `main`, or the branch named in a comment behind it:
`ref: <commit> # master`. Commented-out entries aren't bumped.

Plugins APM can't install (ponytail: hooks for several agents, `userConfig`)
stay in the agent's own settings, such as `claude-settings.jsonc`.

## Bootstrap a new Mac

```sh
xcode-select --install
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --apply kristoflemmens
```

Homebrew, all CLI tools/casks, dotfiles, shell plugins and macOS defaults
are set up automatically.

## Bootstrap a Linux server

On Debian, as a user with passwordless sudo and zsh as login shell:

```sh
sudo apt-get install -y zsh build-essential procps curl file git
sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin init --apply kristoflemmens
```

This installs Homebrew in `/home/linuxbrew`, the tools from `Brewfile.linux` and
the shell, git and editor config, and makes Homebrew's zsh the login shell (apt's
zsh only bootstraps; terminfo also comes from Homebrew). Everything macOS-only is skipped (see
`.chezmoiignore`), and commits aren't signed. There is no overlay and no drift
detection: `chezmoi update` by hand.

### Overlays

Machine-specific config that doesn't belong in a public repo (personal
packages and hosts, a work identity, employer tools, client settings) lives in
a separate private repo per Mac, applied as
an independent chezmoi source **with its own config and state** after the base
bootstrap (by then 1Password, gh and SSH work, so cloning a private repo is no
chicken-and-egg problem). See that repo's README.

An overlay is found by its config, `~/.config/chezmoi-<name>/chezmoi.yaml`
(written by `chezmoi --config <that file> init`); its source dir is whatever
that config's `sourceDir` says. `bin/lib/overlays.sh` is the one place that
lists them (`dotfiles`, the Brewfile scripts and the drift check use it), and
`.zshrc` defines `chez<name>` for each: chezmoi with that overlay's own config
and state.

Base and overlay are configured the same way. The base's own configuration
lives in `dot_config/dotfiles-base/`, installed as `~/.config/dotfiles-base/`
(`apm.yml`, `claude-settings.jsonc`, `vscode-settings.jsonc`,
`1password-settings.jsonc`, `herdr-settings.toml`, `openlogi-settings.toml`,
`Brewfile`), so `chezmoi edit ~/.config/dotfiles-base/apm.yml` works like
`chez<name> edit ~/.config/dotfiles-overlay/apm.yml`. The templates read
the base layer from this repo's source, then the overlay's file of the same
name from `~/.config/dotfiles-overlay/`; neither layer is rendered (write
`$HOME` where the app expands it). The copy in `$HOME` is only the handle for
`chezmoi edit`.

This repo never refers to a specific overlay. It reads these optional files
when they exist, all under `~/.config/dotfiles-overlay/`:

| Overlay file                                          | Used by                                                                                  |
| ----------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| `gitconfig`                                           | `[include]` in `.gitconfig` (e.g. includeIf identities)                                  |
| `allowed_signers`                                     | appended to `~/.ssh/allowed_signers`                                                     |
| `vscode-settings.jsonc`                               | VS Code `settings.json`: a JSONC object merged over the shared ones                      |
| `claude-settings.jsonc`                               | `~/.claude/settings.json`: a JSONC object merged over the shared ones                    |
| `1password-settings.jsonc`                            | 1Password's `settings.json`: a JSONC object merged over the shared ones                  |
| `openlogi-settings.toml`                              | OpenLogi's `config.toml`: `app_settings` and `models` merged over the shared ones        |
| `herdr-settings.toml`                                 | `~/.config/herdr/config.toml`: TOML tables merged over the shared ones                   |
| `zsh/zshenv.zsh`, `zsh/zprofile.zsh`, `zsh/zshrc.zsh` | sourced by the zsh files                                                                 |
| `zsh/plugins.txt`                                     | extra antidote bundles, appended to `~/.config/zsh/plugins.txt`                          |
| `apm.yml`                                             | an APM package `~/.apm/apm.yml` depends on (skills, MCP servers); its `targets:` are added to the manifest's |
| `docker-config.json`                                  | a JSON object (its `credHelpers`) merged into `~/.docker/config.json` by `run_onchange_after_08`, `credHelpers` also into helm's registry config |
| `Brewfile`                                            | installed by `bin/brew-bundle.sh` after the shared one; ad-hoc installs land here |

Adding an overlay `<name>` to a Mac, after the base bootstrap, with 1Password's
SSH agent on (overlays are private and clone over SSH):

```sh
chezmoi --config ~/.config/chezmoi-<name>/chezmoi.yaml \
  --source ~/.local/share/chezmoi-<name> \
  init --apply git@github.com:<owner>/<repo>.git
exec zsh          # chez<name> now exists
dotfiles apply    # the base picks up the fragments and installs the overlay's Brewfile
dotfiles apply    # once more: overlay scripts that need a tool from that Brewfile
```

An overlay's own README lists only what it contains and what to do by hand
(sign-ins); everything about how it plugs in is here.

Because the base templates read overlay files, apply the overlay **first** and
the base second when both changed: `dotfiles apply` does this for every
overlay, `dotfiles update` pulls them all first (and fast-forwards the
Neovim config), `dotfiles status` shows what is left to apply in each,
`dotfiles diff` what would change and `dotfiles push` pushes them;
`dotfiles git <command>` runs any git command in each of them and
`dotfiles incoming` shows what `dotfiles update` would pull.
`dotfiles-apply` and `dotfiles-update` are aliases for the first two.

## Day to day

```sh
chezmoi edit ~/.zshrc   # edit through chezmoi
chezmoi diff            # what would change
chezmoi apply           # apply
chezmoi update          # git pull + apply (base only)
dotfiles update         # every overlay and the base: pull, then apply
dotfiles status         # anything left to apply, per repo
dotfiles diff           # chezmoi diff of each repo with something to apply
dotfiles push           # git push each repo with unpushed commits
dotfiles git status -sb # any git command in each repo (git diff, git log, ...)
dotfiles incoming       # fetch, then what a pull would bring in, per repo
```

## Drift detection

LaunchAgents (listed in `.chezmoidata.yaml`, plus any `com.kristoflemmens.dotfiles.*` agent an overlay installs) run at login and every 4 hours (logs in
`~/.local/state/dotfiles/logs/`, every line timestamped by `dotfiles timestamp`; macOS notification on changes). Nothing is ever
committed automatically.

| Script                        | What it does                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `bin/sync-brewfile.sh`        | Writes Homebrew drift into **this machine's own Brewfile**: the overlay's `Brewfile` (or only reports, without an overlay). New installs are appended, uninstalled entries removed, and the result is applied to `~/.config/dotfiles-overlay/Brewfile` so it isn't reported as drift. An entry you delete from a Brewfile is held back as an uninstall request (not re-added) until `chezmoi apply` uninstalls it or you decline. The shared `Brewfile` is curated by hand and never written; shared entries that aren't installed are only reported. |
| `bin/brew-cleanup.sh`         | Uninstalls what no Brewfile of this machine declares (shared + overlays) after brew asks; run by `bin/brew-bundle.sh`, on the next `chezmoi apply` after sync-brewfile records new uninstall requests, or by hand. Without a terminal it only lists.                                                                                                                                                                                                                                                                            |
| `bin/sync-macos-defaults.sh`  | Writes live macOS defaults back into `macos-defaults.tsv` (`--check` to only report).                                                                                                                                                                                                                                                                                                                                                               |
| `bin/check-dotfiles-drift.sh` | Reports `chezmoi status` for this repo and every overlay (`bin/lib/overlays.sh`). Never writes.                                                                                                                                                                                                                                                                                                                                                            |

`tests/` holds bats tests (`bats tests/`, all in a throwaway HOME): the `bin/` scripts, with brew, chezmoi and defaults stubbed (`tests/helpers.bash`), the drift check with the real chezmoi, and `overlay-render.bats`, which renders this repo with the overlay fixture in `tests/fixtures/dotfiles-overlay/` so every template branch that reads an overlay runs.

`chezmoi update` pulls with `--autostash --rebase`, so uncommitted sync results
don't block it.

Resolving drift:

- **Homebrew:** review `chezmoi git diff` (or `chez<overlay> git diff`), commit, and
  move packages you want everywhere to the shared `Brewfile` yourself.
- **macOS defaults:** review `chezmoi git diff -- macos-defaults.tsv` and commit,
  or discard and force a re-apply (below).
- **Dotfiles:** `chezmoi add <path>` to keep the live change, or
  `chezmoi apply <path>` to restore the declared one. Files composed from
  overlay fragments (VS Code settings, `allowed_signers`) must be
  edited in the right repo, never with `chezmoi re-add`.

### Forcing a run_onchange script

chezmoi re-runs a `run_onchange_` script only when its rendered content's hash
changes; it never inspects the live system. After reverting a file to a
previously applied state, forget that one script's state and apply again:

```sh
chezmoi state delete --bucket=entryState --key="$HOME/02-macos-defaults.sh"
chezmoi apply
```

## Gotchas

- `.chezmoi.yaml.tmpl` contains the merge command with literal `{{ .Target }}`
  placeholders wrapped in a raw string, so they survive `chezmoi init` and are
  evaluated by chezmoi at merge time.
- `sync-macos-defaults.sh` doesn't write while chezmoi still has to run the
  macOS defaults script (after a pull or an apply with `--exclude=scripts`):
  the live values are stale then, not drift.
- Don't manage `~/.config/chezmoi/chezmoi.yaml` itself: it's generated by
  `chezmoi init` from `.chezmoi.yaml.tmpl`.
