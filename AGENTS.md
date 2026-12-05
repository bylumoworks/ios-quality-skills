# Working with iOS Quality Skills

When asked to build, review, debug or design an iOS or iPadOS flow using this repository, start at [skills/ios-quality/SKILL.md](skills/ios-quality/SKILL.md) and resolve its reference paths relative to that file.

1. **Identify the task and the mode.** The screen, action or symptom, the target OS and toolchain, and whether the user wants a read-only audit, a design decision or code changes. Don't edit the user's app unless asked.
2. **Route.** Use the table in `SKILL.md` to open the matching reference. If a lab recipe covers the same failure, read it in [docs/RECIPES.md](docs/RECIPES.md), [lab/Sources/LabCore/Scenarios.swift](lab/Sources/LabCore/Scenarios.swift) and [lab/App/LumoLabApp.swift](lab/App/LumoLabApp.swift) before writing your own fix.
3. **Verify honestly.** When changing this repository, run `./Checks/verify.sh` (and `./Checks/verify.sh <sim-UDID>` for UI tests on a dedicated simulator). When changing an app, run that project's own build and tests. Report what you ran versus what still needs a device, an account or a live App Store check.
4. **Install or package the skill** with `./Checks/install-skill.sh` (see [README.md](README.md#install)).

## Commands, subagent and manifests

- **Commands** are thin, user-invoked entry points into the skill: `/ios-audit`, `/ios-fix`, `/ios-break`, `/ios-migrate`, `/ios-why-not-on-device`. The Markdown files in [.claude/commands/](.claude/commands/) are the source of truth (`disable-model-invocation: true`, a one-paragraph `description`, a body that invokes the ios-quality skill and states an output contract). The TOML twins in [commands/](commands/) are generated: after editing a command run `python3 -I Checks/sync-commands.py`. Keep rules in `SKILL.md` and its references, not in commands; a command only fixes the mode and the output shape.
- **Subagent** [agents/ios-reviewer.md](agents/ios-reviewer.md) is read-only; its `tools:` list must not include write-capable tools (validation enforces this).
- **Manifests** (`.claude-plugin/`, `.codex-plugin/`, `.cursor-plugin/`, `.agents/plugins/`, `skills.sh.json`) share one version with `metadata.version` in `SKILL.md`. Bump them together; `./Checks/install-skill.sh --check-only` fails on a mismatch. The repository is `https://github.com/bylumoworks/ios-quality-skills`.
- **Descriptions route the agent.** After changing the skill's or a command's `description`, run `python3 -I Checks/trigger-check.py`; add a prompt to [evals/triggers.json](evals/triggers.json) for any new phrasing you mean to support. After changing an eval case, run `python3 -I Checks/export-evals.py`.
- When updating `SKILL.md` for a new SDK, update `metadata.last_verified`, `metadata.os_version` and `metadata.toolchain` too.
