## GitHub workflow

- Tracker: GitHub issues on this repository.
- Labels: `ready-for-agent`, `in-progress`, `needs-human`, `bug`, `enhancement`.
- Test: `.claude/skills/godot-run/godot.sh check`, then the headless smoke run `.claude/skills/godot-run/godot.sh --headless --quit-after 300` (see `.claude/skills/godot-run/SKILL.md`).
- Small changes go straight to `main`; larger work goes through a pull request per ticket.
