# Ponytail shortcuts

Don't write `shortcut:` comments (or any other marker for a deliberate
shortcut) into code: they end up in repos and PRs other people read. List each
shortcut instead, at the end of your answer and in the PR description when you
open one, as one line: what you simplified, what it doesn't handle, and when to
revisit it. For example: "Retries are fixed at 3 without backoff; revisit if
the API starts rate-limiting."
