# Work in worktrees

Never create a branch, switch branches or leave changes in a repo's main
checkout: its HEAD stays on the default branch. Some checkouts are read by
something else (chezmoi applies from them, symlinks point at them), and a
branch left checked out there gets applied or used by accident.

Start every change in a worktree of its own: `git -C <repo> worktree add -b
<branch> <project folder>/.worktrees/<repo>-<branch> <default branch>`, where
the project folder is where the session started (create `.worktrees/` if
missing; inside a repo, add it to `.git/info/exclude`). Work, commit, push and
open the PR from there. After the merge, `git worktree remove` it.

A change the user already made in the main checkout is theirs: move it into a
worktree only when asked, and leave the rest of their work alone.
