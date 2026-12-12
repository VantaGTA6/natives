# Handoff protocol

How work and roles move between agents (Claude, ChatGPT, DeepSeek, a human) without depending on
any conversation or AI memory. Coordination rules are in `AGENTS.md` §5 and §5b.

## 1. Task handoff (every time you stop working on a task)

Finished, blocked, out of quota or switching agent: write the handoff before you stop.

- File: `management/handoffs/<TASK-ID>.md`, created or updated **on the task branch**, committed with
  the work if commits are authorized, otherwise left in the worktree and named in your last message.
- The Manager reads it from the branch, updates the live `TASKS.md`, and keeps the file when merging
  (it is the record of how the work was done).
- Report failures and regressions as plainly as successes.

Template:

```markdown
# <TASK-ID> handoff — <from: model/tool> → <to: Manager | any | role> — <date>
- **Branch / commit:** <branch> @ <short hash or "uncommitted">
- **Done:** what changed (files) and why
- **Verified:** which checks ran, with result (command output or ledger rows)
- **Not verified / failed:** what is still unknown, what broke, exact error text
- **Reproduce:** steps to reproduce the last test (VISE version, keys, save type, log lines)
- **Runtime state left behind:** deployed files, persisted `.data` settings, `tools/runtime_check.py` result
- **Next step:** the single next action, and any decision needed from the owner
```

## 2. Role takeover (task, runtime owner or acting Manager)

Only the project owner assigns a role to another model, typically when Claude is unavailable
(usage limit) or for an independent review. The assignment is written in the live `STATUS.md`
roles table (holder, date, until when) by the current Manager, or by the owner directly if no
Manager is available.

Checklist for the incoming agent:

1. Confirm the assignment is in the live `STATUS.md` of the main worktree (first entry of
   `git worktree list`). No entry, no takeover: ask the owner.
2. Read `AGENTS.md`, then the live `STATUS.md`, `TASKS.md`, the handoffs of the tasks in progress
   (`management/handoffs/` on their branches) and `DECISIONS.md`.
3. Inspect, do not assume: `git status`, `git worktree list`, `git branch -a`, `git log --oneline -10`
   in the main worktree and in every worktree you will touch. Uncommitted changes belong to
   whoever was working there: leave them alone unless the owner says otherwise.
4. Run `python -I tools/validate.py` and `python -I tools/runtime_check.py` and keep the output.
5. Runtime owner only: check that nobody else holds the role, record the install state from
   `runtime_check.py`, and do not deploy before the backup in `AGENTS.md` §7.
6. Acting Manager only: you may edit the live coordination files, review branches and prepare
   merges. Merges into `main`, commits and pushes still need the owner's authorization; do not
   rewrite `AGENTS.md` or past decisions (append a new decision if the owner approves one).
7. Name the model and tool in your commit messages (for example `Agent: ChatGPT via Remote Desktop
   Commander`) so authorship survives in git.

Models without direct file access: the owner gives them the files above; their proposals are
applied by an agent that has access, which records the proposing model in the commit message.

## 3. Role handback

1. Finish or park every task you hold, with a task handoff each (§1).
2. Write a short role handoff in `management/handoffs/ROLE-<role>-<date>.md`: what you changed
   (commit range or list of uncommitted files and where), decisions taken with the owner, open
   risks, runtime state.
3. Set the role back in the live `STATUS.md` (or ask the owner to), with the date.
4. The returning agent repeats the takeover checklist (§2) before acting; it does not rely on what
   it remembers.
