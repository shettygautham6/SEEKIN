# AGENTS.md — SEEKIN Workspace Entry Point

Every coding agent working in `c:\ecommerce` MUST read these files before inspecting code or making changes:

1. [`.ai/DEVELOPMENT_RULES.md`](.ai/DEVELOPMENT_RULES.md) — workflow, coding, security, design, testing, and memory maintenance rules.
2. [`.ai/CURRENT_STATE.md`](.ai/CURRENT_STATE.md) — live handoff state, current phase/task, blockers, last verified commands, and exact next action.
3. [`.ai/PROJECT_CONTEXT.md`](.ai/PROJECT_CONTEXT.md) — verified reference inventory (`ref/`), confirmed vs. demo-default scope, design baseline, and open gaps.
4. [`.ai/TASKS.md`](.ai/TASKS.md) — stable task IDs (`P1-T1`..`P6-T4`), dependencies, acceptance criteria, and statuses.

## Mandatory Operating Rules
- Do **not** assume tools automatically load `AGENTS.md`; explicitly read the `.ai/` files above at session start and reconcile them against actual repository files, migrations, and command outputs.
- Keep `ref/` strictly read-only. Never overwrite `ref/DESIGN.md` or `ref/PROJECT_OVERVIEW.md`.
- Maintain **one active task** (`IN_PROGRESS`) unless parallel work is explicitly approved.
- Execute only the currently authorized phase and stop at phase gates for owner approval.
- Never commit secrets, credentials, real customer PII, or fabricated test/deployment evidence.
