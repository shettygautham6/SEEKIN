# Install 3D Web Experience – Build Immersive 3D Websites (Cross-Agent Guide)

Copy the `3d-web-experience/` folder into your coding agent's skills directory.

## 1. Google Antigravity

- **Project-scoped (recommended)**: place `3d-web-experience/` at `.agents/skills/3d-web-experience/` in your repository root (verified against Antigravity CLI 1.5.21 and built-in `agy-customizations/SKILL.md`).
- **Global (machine-wide)**: place `3d-web-experience/` at `~/.gemini/config/skills/3d-web-experience/` (documented in built-in `agy-customizations/SKILL.md`; machine-global reload not live-tested in this build).

## 2. Claude Code

- **Project-scoped**: place `3d-web-experience/` at `.claude/skills/3d-web-experience/` (docs: https://code.claude.com/docs/en/skills).
- **Global**: place `3d-web-experience/` at `~/.claude/skills/3d-web-experience/` (docs: https://code.claude.com/docs/en/skills).

## 3. OpenAI Codex / Cursor (Not Locally Live-Tested)

- **OpenAI Codex**: place `3d-web-experience/` at `.agents/skills/3d-web-experience/` (docs: https://developers.openai.com/codex/skills; not locally live-tested by this package).
- **Cursor**: reference `3d-web-experience/SKILL.md` from `.cursor/rules/` or `AGENTS.md` (not locally live-tested; confirm discovery path in Cursor docs: https://docs.cursor.com/context/rules).

## 4. Verify Installation (Read-Only)

Run `scripts/verify.sh` using the directory where you installed `3d-web-experience`:

```bash
# Antigravity / Codex project install:
bash .agents/skills/3d-web-experience/scripts/verify.sh

# Antigravity global install:
bash ~/.gemini/config/skills/3d-web-experience/scripts/verify.sh

# Claude Code project install:
bash .claude/skills/3d-web-experience/scripts/verify.sh

# Claude Code global install:
bash ~/.claude/skills/3d-web-experience/scripts/verify.sh
```
