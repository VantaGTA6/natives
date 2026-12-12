@AGENTS.md

# Claude Code specifics

Everything in `AGENTS.md` applies. This section only adds what is specific to Claude Code.

## Sessions, worktrees and subagents

- Long-lived areas run as separate sessions, each in its own git worktree and branch. In a linked
  worktree, read `management/STATUS.md` and `TASKS.md` from the main worktree (first entry of
  `git worktree list`), never from your own checkout, and do not edit them (`AGENTS.md` §5).
- `tools/runtime_check.py` finds the private `tools/runtime.local.json` of the main worktree by
  itself; never copy it into a worktree or commit it.
- Only the session that holds the runtime-owner role may write to `<LarpRoot>`. Other sessions read
  the install at most, through `tools/runtime_check.py`.
- Project subagents live in `.claude/agents/` and are read-only:
  - `native-evidence` — builds an evidence card for one native before anyone calls it.
  - `luau-reviewer` — reviews a mod diff against `docs/MOD-CONTRACT.md`.
- Use subagents for bounded reads (catalog lookups, log summaries, upstream docs), not to multiply
  sessions.

## Model and effort

Easy (lookup, rename, format, single file): a small model at low effort. Standard (bounded feature
or fix): a mid model at medium effort. Hard (new natives in game, crash analysis, architecture,
migrations): the strongest model at high effort.

## Shell

- PowerShell: the repository path contains `[Projetos]`; always pass `-LiteralPath`.
- Writing Luau from PowerShell: `New-Object System.Text.UTF8Encoding($false)` (no BOM).
- Follow `vise.log` in a terminal tab: `Get-Content -LiteralPath '<LarpRoot>\bin\vise.log' -Wait -Tail 40`.

## Memory

Do not rely on Claude's memory for project state. If it matters to the next agent, it belongs in
`management/` or the ledger.
