---
name: commit-message
description: Commit message convention for the allcasting/kidscasting (web-*-com / ENTR) repos. Use whenever the user asks to commit changes in one of these repos (e.g. "commit", "commit this").
---

# Commit message convention

Format: `ENTR-<ticket> [<type>]: <lowercase summary>`

- `<ticket>` — Jira ticket, usually taken from the current branch name (e.g. `ENTR-5759-...`).
- `<type>` — `[feature]` for new functionality (e.g. a new reusable component), `[patch]` for fixes and small tweaks. Don't default to `[patch]`; pick the one that fits.
- `<summary>` — lowercase, imperative, concise.

Do **not** append a `Co-Authored-By: Claude` trailer in these repos.

Only commit when the user explicitly asks.

Example: `ENTR-5759 [patch]: render newlines in message bubble`
