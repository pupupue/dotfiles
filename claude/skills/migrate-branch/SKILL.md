---
name: migrate-branch
description: "Move a feature branch from one local repo to a similar sister repo. Routes through three paths by drift level: direct copy for new files, hunk-by-hunk targeted edits for low-drift modifications, and full semantic adaptation for high-drift files. Trigger when the user says 'move this ticket to X', 'port this branch to Y repo', or 'apply this work to the other project'."
---

Move a feature branch from a source repo to a target repo on the local filesystem. Both repos must be accessible by path. Handles the full spectrum from trivial file copies to semantic adaptation for diverged codebases.

**Typical setup:** Source is `web-allcasting-com`, target is `web-kidscasting-com`, sibling directories on disk. Pre-flight Step 0 resolves the actual path. The agent stays in the source repo's cwd throughout — target-side git calls use `git -C <target>`, target-side file ops use absolute paths.

By default, commit changes as you go, mirroring the source commit sequence. If the user says "don't commit yet" or "I'll commit myself", stop at staged changes instead.

**Adaptations are derived at wrap-up, not tracked mid-run.** Do not try to maintain a mental log of every deviation while migrating — it is unreliable across a long run. Instead, at Phase 4, diff each replayed target commit against its source counterpart and read off the differences. This is more mechanical and avoids forgotten entries.

---

## Pre-flight — Tools & Permissions

**This is a hard gate. Do not start Phase 1 until permissions are pre-authorised.** A migration runs 10+ commits and dozens of file writes; if each one prompts, the run is unusable. Past failure mode: the assistant assumed "Yes" on the first prompt would cover the rest of the session — it does not. Each `git commit -m "..."` has a unique message string and re-prompts unless the *pattern* is allowlisted.

### Step 0 — Resolve the target absolute path

Pre-flight needs the target repo's absolute path to write into the permission patterns. Get it before doing anything else:

```
ls ..                                      # find the sibling directory
realpath ../<dirname>                      # resolve to absolute path
```

Hold that path in mind for Step 2. If `ls ..` shows nothing matching the user's shorthand, ask the user where the target repo lives — this is the single ambiguity that can legitimately block pre-flight.

### Step 1 — Enumerate the patterns this migration will need

Reason through every tool that will fire on the *target* repo. The target is almost always a sibling directory of the primary working dir, so file-tool calls against it are out-of-scope by default and will prompt — same problem as Bash patterns. Cover both.

Bash (target-side writes):
- `Bash(git checkout:*)` — create the feature branch on the target
- `Bash(git add:*)` — stage migrated changes
- `Bash(git commit:*)` — commit each replayed source commit
- `Bash(rm:*)` or `Bash(git rm:*)` — only if the source branch deletes files

Bash (read-only, usually already allowed but worth listing):
- `Bash(git status:*)`, `Bash(git diff:*)`, `Bash(git log:*)`, `Bash(ls:*)`

File tools, scoped to the target repo path:
- `Read(//<absolute-target-path>/**)` — reading the target's current file versions during divergence assessment
- `Write(//<absolute-target-path>/**)` — copying NEW files
- `Edit(//<absolute-target-path>/**)` — patching MODIFIED files

Resolve `<absolute-target-path>` to a real path before writing the config — e.g. `/Users/j.laurins/Documents/repos/web-kidscasting-com`. Do not use `~` or a relative path in the pattern; the matcher needs the absolute form.

### Step 2 — Allowlist them in `.claude/settings.local.json`

Before doing anything else, open the *source* repo's `.claude/settings.local.json` (the file lives at the project root of the working directory the assistant is operating in — i.e. the source repo, not the target). Create it if missing. Add the patterns above to `permissions.allow`. Example with the AC→KC default:

```json
{
  "permissions": {
    "allow": [
      "Bash(git checkout:*)",
      "Bash(git add:*)",
      "Bash(git commit:*)",
      "Read(//Users/j.laurins/Documents/repos/web-kidscasting-com/**)",
      "Write(//Users/j.laurins/Documents/repos/web-kidscasting-com/**)",
      "Edit(//Users/j.laurins/Documents/repos/web-kidscasting-com/**)"
    ]
  }
}
```

Editing this file itself will prompt once — that is the single prompt the user should expect during pre-flight. Tell the user: *"I'm about to edit `.claude/settings.local.json` to allowlist this migration's Bash patterns (`git checkout`, `git add`, `git commit`) plus `Read`/`Write`/`Edit` scoped to the target repo path. This is a one-time prompt; after it, the rest of the migration runs without interruption."*

If the user declines the settings edit, fall back to: *"Then please pick **'Yes, and don't ask again for this pattern'** on the first prompt for each of these tools — picking plain 'Yes' will re-prompt because each commit message and each file path is a unique string."* Do not start Phase 1 until the user has acknowledged one of these paths.

### Step 3 — Verify

After the settings edit, the allowlisted patterns take effect immediately. Proceed to Phase 1.

> **Why not just ask the user to type `/permissions add ...` manually?** It works, but requires the user to type N commands correctly. Editing settings.local.json is one action, declarative, and visible in the diff if anything goes wrong.

---

## Execution Discipline (context-light)

A migration touches dozens of files. Naïve patterns (read every file, then write every file) balloon context within a few commits and force compaction, after which the model loses the plan it just built. Follow these rules to keep the working set small.

**Stream commit-by-commit.** Process one source commit end-to-end (get its diff → handle each file → commit) before looking at the next. Do not pre-load all commits' files. The earlier commits' working state is discardable once they're applied.

**Prefer Bash for verbatim content moves.** When a file is being copied unchanged from source to target (NEW files, shared-package files copied as-is), use `cp` via Bash — not `Read` + `Write`. `Read`+`Write` loads the entire file into your context just to write it back out. `cp` moves zero bytes through the model.

**Use `git show <sha>:<path>` instead of reading source files.** When you need the source-side version of a file at a particular commit, `git show <commit>:<relative-path>` streams it through Bash, which is summarisable and less anchoring than a `Read`. Same for `git diff <base>...<branch> -- <path>` to get a single file's patch.

**Read narrow ranges, not whole files.** When you must read a target file to find an anchor for an `Edit`, locate it first with `grep -n "anchor-name" <path>` (cheap), then `Read` with `offset` and `limit` to grab only the surrounding ~30 lines.

**Defer reading until you need to write.** Phase 2 should classify files using diffs and existence checks — do not read target file *contents* there. Save the reads for Phase 3, when the file is actually being touched.

**Use `grep` for cross-file scans.** Token/alias/import divergence checks are `grep`s over a small set of files, not full reads. Example: `grep -hoE '\$[a-z][a-z0-9-]*' <scss-files>` lists all SCSS variables referenced; one `grep -F -f <list> <target-vars-file>` checks which exist in the target.

### Preferred command patterns

| Need | Use | Avoid |
|---|---|---|
| Copy a NEW file verbatim | `cp <src> <dst>` | `Read` + `Write` |
| Get source-side version of a file | `git show <sha>:<path>` | `Read <source-path>` |
| Get one file's patch | `git diff <base>...<branch> -- <path>` | Reading both versions and diffing manually |
| Find an anchor in a target file | `grep -n "<anchor>" <path>` | Reading the whole file to scan |
| Read a known section | `Read` with `offset`/`limit` | `Read` with no bounds |
| Check token/alias existence | `grep -l "<token>" <target-vars-file>` | Reading the whole variables file |
| Test if a target file exists | `test -f <path> && echo yes` | `Read` (errors if missing, noisy) |
| List files in a directory | `ls <path>` | `Read` of a directory |

These are the defaults. The dedicated `Read`/`Write`/`Edit` tools are still correct when you need to actually modify content with surgical precision — but every avoidable read is context you keep for the *next* commit's work.

---

## Phase 1 — Identify & Scope

**Goal:** Know exactly what the branch changed before touching anything in the target.

1. **Infer first, ask only when truly ambiguous.** The user's invocation is usually enough context — do not interrupt with confirmation questions when the answer is derivable.

   | Item | How to infer | When to ask |
   |---|---|---|
   | Source repo path | Current working directory | Never — it's the cwd |
   | Source branch | `git branch --show-current` | If the result is `main` or `master` (no feature branch active) |
   | Base branch | `main` (default) | If `main` does not exist (`git rev-parse --verify main`) — fall back to `master`, then ask |
   | Target repo path | `ls ..` and match the user's shorthand (e.g. "kc" → `web-kidscasting-com`) | If no sibling matches |
   | Shared git history | `git -C <target-path> log --oneline main \| head -1` and compare to source — informational only | Never — it's just context |

   Bundle any genuine ambiguity into a single multi-question ask. Do not ask one question at a time.

2. In the source repo, run:
   ```
   git diff <base>...<branch> --stat
   git diff <base>...<branch> --name-only
   git log <base>..<branch> --oneline
   ```

3. Classify each changed file:
   - **NEW** — file was created on the branch (not in base)
   - **MODIFIED** — file existed in base and was changed
   - **DELETED** — file existed in base and was removed

**Output:** A mental manifest of files by bucket, and the ordered list of commits to replay.

---

## Phase 2 — Assess Divergence (coarse plan only)

**Goal:** Produce a *coarse* plan the user can approve. Do not read target file contents here — that happens lazily in Phase 3, when the file is actually being touched. Phase 2's job is metadata only: counts, existence checks, cross-file flags.

For each changed file, classify using only Bash:

**NEW files**
- `test -f <target-path>` to check existence in target
  - Missing → tag NEW (will use 3A direct copy in Phase 3)
  - Present → tag CONFLICT (target has its own version; will use 3B/3C in Phase 3)

**MODIFIED files**
- Tag as MODIFIED. Do *not* read either side's content yet. The 3B vs 3C decision is per-hunk and per-file; making it here would require reading every file twice (now and again in Phase 3). Defer it.

**DELETED files**
- `test -f <target-path>`
  - Missing → no-op
  - Present → tag DELETION; list it in the plan so the single approval gate covers it. Do not ask separately during execution.

That's the whole Phase 2 classification: NEW / CONFLICT / MODIFIED / DELETION / no-op. The 3A/3B/3C routing is decided per-file at execution time in Phase 3.

### Cross-file divergence checks

Before finalising the plan, scan for cross-cutting differences that aren't visible from per-file diffing. These are the surprises that cause mid-run rework if missed — catching them now folds them into the single Phase 2 approval gate instead of becoming separate interrupts later.

- **Design tokens / SCSS variables.** For each new or modified `.scss`/`.css` file, list the `$variables` and CSS custom properties it references. Check each against the target's variables file (`_variables.scss` or equivalent). If a referenced token does not exist in the target, flag it: the user probably has an equivalent token under a different name (e.g. source uses `$violet-70` but target's brand is `$blue-100`). Do not auto-import the missing token — surface it.
- **Shared package imports.** For each new or modified file, list its `import` paths. If the source uses `@/shared/...` and the target uses `@repo/shared/...` (or similar), note the alias rewrite required. Apply this as a known mechanical substitution during execution.
- **Third-party utilities.** If source files import a utility the target doesn't have in `package.json` (e.g. `clsx` vs `classnames`), flag it. Default is to substitute to the target's existing utility, not add a dependency.

Surface every flagged divergence in the Phase 2 plan presented to the user, so the single approval gate covers them all.

### Approval gate (mandatory)

Phase 2 ends with a single text message to the user — the second and final scheduled interaction in the run. Format:

```
Plan:
- N commits to replay (list with prefixes and one-line summaries)
- M NEW files, K MODIFIED, J CONFLICT (target has its own version), D DELETIONS
- Deletions: <list, or "none">
- Cross-file divergences flagged:
  - <token mismatches, e.g. "source uses $violet-*; target has no violet scale — needs an equivalent">
  - <alias rewrites, e.g. "@/shared → @repo/shared">
  - <utility substitutions, e.g. "clsx → classnames">

Proceed?
```

Wait for a go-ahead before any write or commit. After approval, execute Phases 3 and 4 with no further confirmation prompts — interruptions are reserved for genuinely unpredictable surprises (branch already exists on target, file diverged so far it needs redesign, files of unknown provenance at wrap-up).

---

## Phase 3 — Execute (streaming loop)

Process commits one at a time. The outer loop is the *source* commit list from Phase 1; the inner loop is the files in that commit's diff. The 3A/3B/3C decision happens here, per file, at the moment of touching it.

```
For each source commit S (in chronological order):
  diff_files = `git show --name-status <S>`         # in source (cwd)
  For each (status, path) in diff_files:
    Apply 3A, 3B, or 3C below based on status + a quick probe of the target
  git -C <target> add -A
  git -C <target> commit -m "<mirrored source message>"
```

Setup (run once, before the loop). Stay in the source repo's cwd throughout — use `git -C <target>` for target-side git, never `cd`:

```
git -C <target> status        # must be clean — if not, abort
git -C <target> checkout -b <same-ticket-name>
```

If the target tree is dirty: print the dirty paths and abort the run. Tell the user to stash or commit them, then re-invoke. Do not ask whether to proceed — a dirty tree is unsafe and recovering mid-skill adds an unwanted interaction.

If the branch already exists on target (prior partial attempt), ask the user whether to delete and recreate or resume. This is one of the few legitimate mid-flow interrupts.

### Per-file routing (decided inline)

| File status in source commit | Probe | Route |
|---|---|---|
| `A` (added) and `test -f <target-path>` is false | none | **3A — direct copy** |
| `A` but target also has the file | diff source vs target | **3B/3C** as a MODIFIED |
| `M` (modified) | `grep -nF "<anchor>" <target-path>` for a distinctive line from the diff context | Anchor found → **3B**; not found → **3C** |
| `D` (deleted) and target has it | none | `git rm <target-path>` |
| `D` but target doesn't have it | none | skip |
| `R` (renamed) | treat as `D` on old path + `A` on new path | as above |

---

## Phase 3A — Direct copy (one NEW file)

**Trigger:** Source commit adds a file that does not exist in target.

Single Bash call:

```
mkdir -p <target-dir> && cp <source-path> <target-path>
```

That's it. Do not `Read` then `Write` — that loads the entire file into context for no reason. The file content never needs to enter the model's working memory; the bytes move directly through the filesystem.

The clean-up commit at the end of each source commit's worth of files is handled by Phase 3's outer loop (`git -C <target> add -A && git -C <target> commit -m "..."`), not here. Match the source prefix exactly (`[FEAT]`, `[REFACTOR]`, `[PATCH]`).

> **Why not `git format-patch`?** Format-patch embeds source author and path context. For unrelated repos, direct writes produce cleaner history.

---

## Phase 3B — Targeted edit (one MODIFIED file, low drift)

**Trigger:** MODIFIED file where the per-file routing probe found the anchor in the target.

> `git am --3way` is not used. It requires verbatim context lines and breaks as soon as the repos have diverged at all.

1. Get just this commit's patch for this file:
   ```
   git show <S> -- <filepath>
   ```
   (Not `git diff <base>...<branch>` — that's the whole-branch patch, which is wasteful at this point because you only need the current commit's slice.)
2. For each hunk:
   - You already have the anchor location from the routing probe (`grep -n` result). `Read` the target file with `offset` set to ~10 lines before that and `limit` ~40 lines — just enough to see the hunk's context.
   - `Edit` to apply the +/- lines at the anchor. Use context, not the diff's line numbers.
3. If a hunk's anchor turns out to be missing after a closer look → escalate that hunk to 3C reasoning (still in this same file).

**Avoid:** reading the whole target file just to apply a 10-line change. Use `grep -n` + bounded `Read`.

---

## Phase 3C — Semantic adaptation (one MODIFIED file, high drift)

**Trigger:** MODIFIED file where the anchor probe failed, or where the surrounding structure has been reorganised enough that the diff can't be applied mechanically.

This is the expensive path — the one place full file reads are sometimes justified. Still, prefer narrow reads where possible.

1. Get just this commit's patch for this file:
   ```
   git show <S> -- <filepath>
   ```
2. Understand what the change is *doing*, not just what lines changed. Examples: "extracting modal state to a hook", "replacing inline renders with a shared component", "adding a new API call", "replacing hardcoded string with a constant". Read the patch carefully; do not skim.
3. Read the target file (full read is acceptable here, but use `offset`/`limit` if the file is large and you know the affected region).
4. Locate the equivalent code and apply the same *intent* adapted to the target's structure.
5. If the target has already done the change, or has removed the pattern entirely → skip and note it for the adaptation summary. Do not force the change.

**When to stop and ask:** If a file has diverged so far that applying the change would require redesigning the feature (not just adapting it), surface this to the user before writing anything. This is one of the few legitimate mid-flow interrupts.

**Commit cadence is set by the outer loop**, not per file. A single source commit that touches files at different drift levels (some 3A, some 3C) produces one target commit, mirroring the source.

---

## Phase 4 — Wrap Up

**Do not report the migration as complete while there are uncommitted changes or unsummarised adaptations.** Past failure mode: the assistant replayed every source commit cleanly, then made one or more correction edits (e.g. swapping a design token, fixing an import path), left them uncommitted, told the user "the implementation is complete", and the user had to come back twice — once to ask whether it was committed, and again to explicitly say "they're supposed to be committed". Both should have been handled by the skill.

### Step 1 — Sweep for uncommitted adaptations

```
git -C <target> status
```

If the tree is clean → skip to Step 3.

If there are uncommitted changes, they fall into one of these buckets:

- **Adaptations you introduced for the target** (e.g. token swap, import-path fix, structural difference) — commit them as a single `[PATCH]` or `[REFACTOR]` commit *after* the replayed source commits. Do not amend a source-mirroring commit; keep the source replay history intact.
- **Mid-migration corrections the user requested** (e.g. "kc is supposed to use blue") — same: one trailing commit per logical correction.
- **Genuinely surprising state** (files you do not recognise) — do *not* commit. Stop and ask the user.

Default to committing without asking, the same way you commit replayed source commits. Only ask if the change is large enough to warrant a scope decision (e.g. should this be one commit or split into two?) or if the user previously said "I'll commit myself".

Commit message format for trailing adaptation commits: same prefix style as the source repo (e.g. `[PATCH]:`, `[REFACTOR]:`), and describe the adaptation — `[PATCH]: replace violet tokens with blue to match target brand`, not `[PATCH]: fix colors`.

### Step 2 — Re-run `git status`

The tree must be clean before reporting completion. If it is not, repeat Step 1.

### Step 3 — Verification checks

1. `git -C <target> diff <base>...HEAD --stat` — confirm file count and rough change volume are in the same ballpark as the source branch
2. Run lint / typecheck in the target if a fast command exists
3. If the feature is UI-facing, flag to the user that they should run the dev server and verify the happy path — do not claim the feature works without observing it

### Step 4 — Adaptation summary (mandatory)

Derive the summary mechanically, not from memory. For each source commit `S` and its mirrored target commit `T`:

```
git -C <source> show <S> -- <path>
git -C <target> show <T> -- <path>
```

Compare the two patches. Anywhere they differ in *content* (not just line numbers) is an adaptation. Group differences by reason. You don't need to do this for every file — just the files where the patches obviously diverge. Mechanical scans help:

```
# What identifiers in source files are absent from target's equivalent file?
grep -hoE '\$[a-z][a-z0-9-]*' <changed-scss-files-in-target> | sort -u \
  | xargs -I{} sh -c 'grep -l "{}" <target-vars-file> > /dev/null || echo "{}"'
```

Then print to the user:

- **Commits replayed** — count, and confirmation they mirror the source 1:1
- **Adaptations introduced** — grouped by reason:
  - *Target structure differs* (e.g. "KC's TalentList handles its own modals internally, so the TalentListModals extraction from source commit 13 was skipped")
  - *Target conventions differ* (e.g. "swapped `clsx` for `classnames` to match KC's existing imports")
  - *Target brand/tokens differ* (e.g. "replaced `$violet-*` references with `$blue-*` and removed the violet scale from `_variables.scss`")
  - *Path/alias differences* (e.g. "rewrote `@/shared/...` imports to `@repo/shared/...`")
- **Trailing commits** — list the `[PATCH]`/`[REFACTOR]` commits added on top of the source replay, with their SHAs (`git log --oneline <base>..HEAD`)
- **Anything skipped or flagged for the user** — files where the target had already done the change, or where adaptation was non-trivial enough that the user should review

This summary is the most important artifact of the migration. The user uses it to judge whether the port is faithful and whether any of the adaptations deserve a closer look. Do not omit it, even when the migration was clean.

### Step 5 — Shared-package refactor suggestion (conditional)

If any adaptation in Step 4 lives under a shared-package path — `packages/*`, `packages/shared/*`, or whatever the monorepo's shared-code root is — surface this as a refactor candidate. The reasoning: when shared code needs different code in two consuming repos, the shared code is probably not actually shared, or could be made more general. A future migration of related work will be cleaner if the shared surface is reconciled now.

**Detect.** From the adaptation list, filter to entries whose file path starts with the target repo's shared-package prefix. If empty → skip Step 5 entirely.

**Surface, do not plan.** Print a short prompt to the user. One paragraph, no proposed solution. Example:

```
Note: <N> of the adaptations above are in shared-package code (<paths>).
That means the same shared module needs different code in AC vs KC, which is
usually a sign the shared API could be generalised so both consumers use the
same code. Want to discuss a refactor of <module(s)> so the change works for
both repos? (I won't propose anything until you say yes.)
```

**Wait for the answer.** If the user declines or doesn't respond, the migration is done — do not start sketching a refactor in the background. If the user says yes, *then* read the affected shared files and propose options (e.g. extend the shared API with a config parameter, split into two siblings, invert the dependency). Even at that point, propose — don't implement — until the user picks a direction.

This is the only step in Phase 4 that may extend the run past the wrap-up summary. It is opt-in by design: the migration's primary deliverable (the port) is complete by Step 4; Step 5 is a follow-on conversation, not part of the migration.

---

## Edge Cases

**Import path aliases differ between repos**
After copying, grep for the source alias pattern and replace with the target's alias. Do this as a separate commit with message `[PATCH]: fix import paths for target repo`.

**Both repos have the same constants file but with different content**
Do not overwrite. Read both, merge the new constants in, preserve what target already had.

**Changes span shared packages and app layers**
Migrate shared package changes first. App-level changes that import from shared will fail to resolve until the shared files are in place.

**Source commits are not atomic (one commit mixes unrelated concerns)**
Note this in a comment to the user. Replicate the commit as-is rather than splitting — keeping history readable is more important than cleanup on the target side.
