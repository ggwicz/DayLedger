# DayLedger

## Style

- Keep prose terse in docs, commit messages, pull requests, and comments.
- Never cite a project document in prose, code, or message strings: no "Spec 3", "§4", "Phase 2", "Session 5", ticket or decision-record identifiers, or in-repository `.md` paths; state the reason inline. Source references (`deps.go:39`), RFC and ISO citations, external URLs, and Markdown links between repository documents stay.
- Never abbreviate in prose or identifiers: `configuration`, not `cfg`. Exceptions:
  - `config`, `env`, `repo`, `args`, `params`, `docs`, `ref`, `refs`, `auth` (authentication), and abbreviations developers who do not speak English still use (HTTP, DNS, URL, API), alone or in a compound.
  - Mathematical symbols in mathematical context (`r`, `dt`), with a descriptor when one exists (`outer_r`, not `r1`).
  - Loop indexes `i`, `j`, `k` when no better name exists.
  - Forms a language dictates (`@param`, `func`).
  - Names a dependency defines; never rename or alias them.
- Write no code comments. Exceptions: a docblock a schema requires, its description one line; one line on an arcane statement no better name could explain.
- Never name AI, an agent, or a vendor in a commit, branch, or pull request; elsewhere name one only to say what it does or how to use it, never as author.

## Project Details

- **Tech Stack:** Swift in Swift 5 language mode, SwiftUI and AppKit, macOS 14.0 deployment target, GRDB over SQLite, XCTest
- **Package Manager:** Swift Package Manager, resolved by Xcode
- **Setup Command:** `xcodebuild -resolvePackageDependencies -project Dayflow/Dayflow.xcodeproj -scheme Dayflow`
- **Test Command:** `xcodebuild test -project Dayflow/Dayflow.xcodeproj -scheme Dayflow -destination 'platform=macOS' -only-testing:DayflowTests`
- **Single Test Command:** `xcodebuild test -project Dayflow/Dayflow.xcodeproj -scheme Dayflow -destination 'platform=macOS' -only-testing:DayflowTests/<TestClass>`
- **Lint/Format:** none configured
- **Build Command:** `xcodebuild build -project Dayflow/Dayflow.xcodeproj -scheme Dayflow -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO`
- **Required Env Vars:** none for a local build. Optional build settings in `Dayflow/Config/LocalSecrets.xcconfig`: `POSTHOG_API_KEY`, `DAYFLOW_BACKEND_URL`. Release scripts read `scripts/release.env`: `SIGN_ID`, `NOTARY_PROFILE`, `POSTHOG_API_KEY`, `DAYFLOW_BACKEND_URL`, `SENTRY_DSN`, `SENTRY_AUTH_TOKEN`, `SENTRY_ORG`

## Commits

- One logical change per commit, header line only: `type(scope): description` per [Conventional Commits](https://www.conventionalcommits.org/).
- Work on the current branch; ask before creating one.
- Commits are signed with an on-disk SSH key served by the system ssh-agent. If signing fails, stop and report the error; never commit unsigned or switch to another signing program.

## Workflow

- Read neighboring code first and match its conventions.
- Keep coordination on the chosen higher-tier model. Explicitly choose a cheaper suitable model for most bounded implementation and inspection tasks. Use a higher tier for harder judgment with a brief task-specific reason; preserve explicit workflow exceptions.
- New behavior ships with tests; a bug fix ships with a regression test.
- A public API change updates its documentation in the same commit.
- Look up library and framework usage in current documentation before writing it; training data is not a source.
- Read the original tree when possible. For an isolated file copy, use only existing files and symlinks listed from the repository root by `git ls-files -z -co --exclude-standard`. Never recurse into listed directories or follow links. Respect restricted files, add only required ignored inputs by name and stop on copy errors. Supply applicable local instructions separately. Use an approved complete worktree when checks need Git or a particular checkout layout.
- Keep disposable copies, temporary worktrees and large probe output in private temporary directories outside the source repository, never in `~/.cache`, `~/.local/state`, `~/Downloads` or `.rdf/work-output`. Read-only reviewers may share an immutable input. Give writable probes separate copies and installations.
- Removing this task's own disposable scratch output is part of the task. Record fresh private paths before creation, including delegated work. Workers report their paths and delete nothing. After the last run, review and planned use, including failure, cancellation or resumption, the directing session preserves required logs, evidence and changes, then removes its disposable file copies, installations, build products and test output. Verify physical paths, ownership, contents and active use first. Never follow links, cross mounts or delete shared data, source, tracked files, unique work or Git checkouts under this rule. Keep existing worktree removal safeguards. Leave uncertain paths in place. Report deleted and retained paths, estimated sizes, retention reasons and any known unpushed commits.
- Check the destination's available space with `df -k` on its nearest existing parent before copying, creating a worktree, installing large dependencies or building. Reserve 48,828,125 available blocks (50 GB) after expected concurrent writes. Stop and ask the user if the reserve cannot be maintained or checked.

## Optional tools

- The 1Password CLI (`op`) is never required: no script, hook, skill, agent, test, configuration, or setup step may depend on it, hardcode an `op://` reference, or fail when it is absent.
- Using `op` is fine when it is installed and signed in, for example to read a secret on demand. Every such use needs a fallback that works without it: an environment variable, a prompt, or a documented manual step.

## Path-scoped rules

Rules for one directory live in `<directory>/AGENTS.md` with a sibling `CLAUDE.md -> AGENTS.md` symlink. Claude Code loads it on the first read of a file there; Codex loads it only when launched inside that directory, so a rule Codex must obey from the root stays here. This file keeps whole-project rules only.

## Layout

- `Dayflow/Dayflow.xcodeproj` — Xcode project; one shared scheme, `Dayflow`
- `Dayflow/Dayflow/` — app source: `App/`, `Core/<Feature>/`, `Views/`, `System/`, `Utilities/`, `Models/`, `Menu/`
- `Dayflow/DayflowTests/`, `Dayflow/DayflowUITests/` — XCTest unit and interface tests
- `Dayflow/Config/` — build configuration; `LocalSecrets.xcconfig` is gitignored
- `tools/dayflow-cli/` — Swift package for the `dayflow` command-line tool and MCP server; the app build embeds it
- `plugins/dayflow/` — agent plugin: MCP launcher and skills
- `scripts/` — release, notarization, and update-feed scripts
- `docs/` — README images and the update feed; `docs/specs/`, `docs/plans/` — specifications and plans
- Generated, never hand-edited: `Dayflow/Dayflow/Resources/DailyBriefIntro.html`; regenerate with `python3 scripts/daily_brief_intro/build.py`

## Never

1. Add features, refactors, or cleanup beyond the request; report an adjacent defect instead of fixing it.
2. Commit with failing tests, or bypass a hook with `--no-verify`.
3. Write around a blocked path with Bash; a hook block ends the edit.
4. Amend or force-push unless asked.
5. Create, publish, or republish a Claude artifact (a page hosted on claude.ai); deliver work as repository files or chat text.

## Gotchas

- `Dayflow/Dayflow/` is a file-system-synchronized group that copies resources flat into the bundle; two resources with the same file name collide.
- The two test files in the top-level `DayflowTests/` belong to no target and never run; add tests under `Dayflow/DayflowTests/`.
- Unit tests are hosted in the app, so a test run launches it.
- The project's development team is the original author's; a build without `CODE_SIGNING_ALLOWED=NO` fails signing on any other machine.
- Git in this checkout refuses the original project's address; the manual steps are in the [upstream remote note](docs/upstream-remote.md).
- `Info.plist` points the Sparkle update feed at `https://dayflow.so/appcast.xml` with automatic installs on.
