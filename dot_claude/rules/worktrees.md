# Work in worktrees

Never create a branch, switch branches or leave changes in a repo's main
checkout: its HEAD stays on the default branch. Some checkouts are read by
something else (chezmoi applies from them, symlinks point at them), and a
branch left checked out there gets applied or used by accident.

Already in a worktree made for this change (by the app, the harness or a
lead)? Use it; don't make a second one.

Otherwise start every change in a worktree of its own, from the default branch
as the remote has it now: `git -C <repo> fetch`, then `git -C <repo> worktree
add --no-track -b <branch> <repo>/.worktrees/<branch> origin/<default branch>`
(no remote: skip the fetch and use the local default branch). Add `.worktrees`
to the repo's `.git/info/exclude` first (not its .gitignore). Work, commit,
push and open the PR from there. After the merge, `git worktree remove` it. chezmoi
ignores dot-directories in a source dir, so this is fine in the chezmoi repos too.

A change the user already made in the main checkout is theirs: move it into a
worktree only when asked, and leave the rest of their work alone.
