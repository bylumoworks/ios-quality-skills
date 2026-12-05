# Contribute an iOS case

Open a case report with a named user action, starting state, expected and actual results, and OS/device conditions. If you have a fix, show the original failure and the repaired behavior under the same inputs. Synthetic data only. Do not upload proprietary projects or third-party materials without redistribution rights.

A pull request should include:

1. A small deterministic fixture in `lab/Sources/LabCore/` (where applicable) and a test in `lab/Tests/LabCoreTests/` that distinguishes broken from repaired behavior.
2. A runnable Broken-vs-Repaired demo in `lab/App/` (and UI test in `lab/UITests/` when observable in Simulator).
3. A recipe entry in `docs/RECIPES.md` with honest verification limits.
4. A clean run of `./Checks/verify.sh` (plus `./Checks/verify.sh <simulator-UDID>` when adding UI tests). For skill-, command- or eval-only changes, `./Checks/install-skill.sh --check-only`, `python3 -I Checks/trigger-check.py` and `python3 -I Checks/export-evals.py --check` are enough.

### Changing commands, the subagent or descriptions

- Edit commands only in `.claude/commands/*.md`, then regenerate the TOML twins with `python3 -I Checks/sync-commands.py`. Every command keeps `disable-model-invocation: true`, invokes the ios-quality skill, and states its output contract. Put new guidance in the skill's references, not in a command.
- `agents/ios-reviewer.md` stays read-only (no write-capable tools).
- If you change a `description`, run `python3 -I Checks/trigger-check.py` and add positive or negative prompts to `evals/triggers.json` for the case you're addressing. A change that makes two commands collide, or lets the skill outrank Apple's Xcode 27 skills or a web skill on their own prompts, will fail the check.
- If you add or change an eval case in `evals/<case>/`, regenerate `evals/evals.json` with `python3 -I Checks/export-evals.py`.
- Version bumps touch `metadata.version` in `SKILL.md` and every manifest together; `./Checks/install-skill.sh --check-only` verifies they agree.

Platform cases that require physical hardware or entitlements are welcome as long as their setup and remaining checks are explicit. Contributions are licensed under the repository [MIT License](LICENSE).
