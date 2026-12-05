# iOS Quality Skills

[![Verify](https://github.com/bylumoworks/ios-quality-skills/actions/workflows/verify.yml/badge.svg)](https://github.com/bylumoworks/ios-quality-skills/actions/workflows/verify.yml) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

> **Public beta.** Measured on a small set of tasks and two real apps so far — see [what has and hasn't been verified](#what-has-been-verified). Reports of cases where it got something wrong are the most useful contribution.

**Reproduce the iOS bug, fix it, and show in the PR which behavior came back and under which conditions it was tested.**

An Agent Skill and five commands for building, reviewing and verifying native iOS and iPadOS apps in SwiftUI and UIKit — plus a runnable lab that shows each important failure next to its repair, and the test cases used to measure whether the skill actually helps.

![Before and after from the lab's adaptive recipe at the largest accessibility text size: the broken row truncates to "Meeti…" and "Det…"; the repaired row wraps the title and moves the Details button below it.](docs/images/large-text-before-after.png)

*From the lab's `adaptive` recipe at the largest accessibility text size. Each recipe pairs a broken and a repaired implementation with tests that tell them apart — see [docs/RECIPES.md](docs/RECIPES.md).*

The guidance is checked against **Xcode 27.2 / iOS 27.2 SDK / Swift 6.4** (December 2026). When your SDK is newer, the skill tells the agent to trust the installed SDK over itself.

## Start from the symptom

| You're seeing… | Run | What you get |
| --- | --- | --- |
| "Is this screen accessible? Does it feel native?" — and you don't want code touched yet | `/ios-audit checkout flow` | Read-only findings grouped by severity (blocks the task → feels non-native → modernize), each with file:line, who is affected, repro steps and fix, plus self-contained fix plans another agent can execute |
| A bug or audit finding you want gone, properly | `/ios-fix sheet loses the draft on swipe-down` | Reproduction first, every place sharing the same defect fixed (uncertain ones listed), the replaced component's behavior carried over, the same steps passing afterwards, and each claim tied to the check that tested it |
| "It looked fine in English on my phone" | `/ios-break settings` | Simulator runs with the longest German/Turkish strings, AX5 text, right-to-left, dark mode, Increase Contrast, empty and huge data and offline; screenshots and every breakage with file:line |
| A new Xcode, a new SDK or a deployment-target raise | `/ios-migrate Xcode 27, keep iOS 17` | Toolchain and deployment target kept apart, the iOS 27 changes that hit your project, a legacy-API scan, and a prioritized plan: build breakers → behavior changes → deprecations → optional adoptions |
| Works in Xcode or previews, not from the Home Screen, on device or in TestFlight | `/ios-why-not-on-device widget missing from gallery` | Every cause across schemes, launch arguments, target membership, embedded extensions, entitlements and the built product's Info.plist, plus exact device verification steps |
| Anything else iOS — "build this screen", "make it feel native" | just ask | The `ios-quality` skill loads on its own for iOS/iPadOS SwiftUI and UIKit work |

Commands are user-invoked only (`disable-model-invocation: true`); the agent never runs them on its own. Installed as a Claude Code plugin they are namespaced, e.g. `/ios-quality:ios-audit`. A read-only subagent, [`ios-reviewer`](agents/ios-reviewer.md), gives an independent review before merge.

**Works alongside Apple's Xcode 27 agent skills.** Xcode 27 can export its own skills (`xcrun agent skills export`), including `swiftui-specialist`, `swiftui-whats-new-27`, `app-intents-specialist`, `app-intents-whats-new-27`, `app-resizability`, `xctrace`, `modernize-tests` and `device-interaction`. Where those are authoritative — SwiftUI idioms, App Intents, window resizing, Instruments, test migration — this skill points to them instead of repeating them. It focuses on what a person using the app notices and what Apple's skills don't cover: accessibility, UX states and lost work, UIKit, framework and target-boundary failures, App Store readiness — and on stating exactly what was verified. Keep both installed.

### If you're not an iOS specialist

You don't need the commands. Describe what you see — "on iPad, when I make the window narrow, the Save button text gets cut off" — and the agent picks the checks. Before a release, ask for an audit ("check my app before I submit it"). Reports start in plain language:

> **What changed for the user:** in a narrow iPad window the Save button wraps to two lines and stays tappable.
> **How it was checked:** the same UI test failed before the fix at large text and passes after it, at the same window width.
> **Still open:** VoiceOver reading order hasn't been tried on a real device.

What it can't do for you: test on your physical device, guarantee App Review approval, or vouch for screens it didn't check. One passing check is not a verdict on the whole app. Verification takes extra time and tokens; for small, non-visual changes it stays light, and you can always ask for a quicker or a stricter pass.

## What's in the repository

| Part | What it is | Where |
| --- | --- | --- |
| **Skill** | `ios-quality`: how to work (task → code path → versions → fix → evidence), core rules, and focused references — accessibility, UX patterns, native design, Apple frameworks, Xcode verification, what changed in iOS 27, legacy → modern API map | [`skills/ios-quality/`](skills/ios-quality/) |
| **Commands** | `/ios-audit`, `/ios-fix`, `/ios-break`, `/ios-migrate`, `/ios-why-not-on-device` — Markdown for Claude Code, TOML twins for Gemini CLI and other TOML clients | [`.claude/commands/`](.claude/commands/) · [`commands/`](commands/) |
| **Subagent** | `ios-reviewer`: read-only reviewer (Read, Grep, Glob) | [`agents/`](agents/) |
| **Scanner** | Flags legacy and deprecated API usage in Swift sources, with the modern replacement for each hit | [`skills/ios-quality/scripts/legacy-api-scan.sh`](skills/ios-quality/scripts/legacy-api-scan.sh) |
| **Lab** | A small iOS app with broken and repaired implementations of the same flows, plus unit and UI tests that tell them apart | [`lab/`](lab/) · [recipes](docs/RECIPES.md) |
| **Evals** | Realistic tasks with gradable assertions, runnable with and without the skill, and routing prompts for the descriptions | [`evals/`](evals/) |
| **Checks** | One command that validates the skill, commands and manifests, runs the tests and inspects the built app | [`Checks/`](Checks/) |
| **Manifests** | Claude Code, Codex, Cursor and skills.sh plugin/marketplace files, and [`llms.txt`](llms.txt) | `.claude-plugin/` · `.codex-plugin/` · `.cursor-plugin/` · `.agents/plugins/` · `skills.sh.json` |

## Install

> **Pick one route per agent.** Installing the skill twice (say, as a Claude Code plugin *and* with `npx skills` or the install script) loads two copies with the same name; the agent may read either or both. Remove one before switching routes.

<details>
<summary><b>Any agent — <code>npx skills add</code></b></summary>

Installs the skill into every agent the skills CLI detects (Claude Code, Codex, Cursor, Gemini CLI, Copilot and others). Skill only — no commands or subagent.

```sh
npx skills add https://github.com/bylumoworks/ios-quality-skills --skill ios-quality
```

</details>

<details>
<summary><b>Claude Code — plugin marketplace</b> (skill + commands + subagent)</summary>

```
/plugin marketplace add bylumoworks/ios-quality-skills
/plugin install ios-quality@ios-quality-skills
```

Commands appear as `/ios-quality:ios-audit` and so on; the subagent as `ios-reviewer`.

</details>

<details>
<summary><b>Codex</b></summary>

```sh
codex plugin marketplace add bylumoworks/ios-quality-skills
codex plugin add ios-quality@ios-quality-skills
```

Codex reads the skill through [`.codex-plugin/plugin.json`](.codex-plugin/plugin.json). Start a new session afterwards. To install the skill only, use `./Checks/install-skill.sh --target agents` from a clone.

</details>

<details>
<summary><b>Cursor</b></summary>

Clone the repository into `~/.cursor/plugins/local/`, or install from the Cursor marketplace once listed; Cursor reads [`.cursor-plugin/plugin.json`](.cursor-plugin/plugin.json). The skill is included; the commands are Claude Code / Gemini formats.

</details>

<details>
<summary><b>Gemini CLI</b></summary>

```sh
gemini skills install https://github.com/bylumoworks/ios-quality-skills --path skills/ios-quality

# commands, from a clone:
mkdir -p ~/.gemini/commands && cp commands/*.toml ~/.gemini/commands/
```

</details>

<details>
<summary><b>Manual / from a clone</b> (Claude Code, Codex, Gemini CLI, GitHub Copilot CLI, Claude.ai)</summary>

```sh
git clone https://github.com/bylumoworks/ios-quality-skills
cd ios-quality-skills

./Checks/install-skill.sh --check-only                 # validate the bundle, commands and manifests
./Checks/install-skill.sh --target claude              # Claude Code: ~/.claude/skills/ios-quality
./Checks/install-skill.sh --target claude --with-commands          # … plus /ios-* commands and the ios-reviewer subagent
./Checks/install-skill.sh --target claude --project /path/to/app   # or per project
./Checks/install-skill.sh --target agents              # Codex, Gemini CLI, GitHub Copilot CLI: ~/.agents/skills/ios-quality
./Checks/install-skill.sh --zip /tmp/ios-quality.zip   # Claude.ai: Customize → Skills → Upload
```

Or copy `skills/ios-quality/` into your client's skills folder. Copy the whole folder — the references are loaded on demand by relative path.

</details>

## First tasks to try

Name a real screen or symptom; the skill works best on a concrete user task.

- `Review our checkout form for VoiceOver: after a failed Save, does focus land on the error every time, and clear after the fix? Read-only.`
- `Our progress sheet loses the page the user typed when they swipe it down. Fix it everywhere we have editors.`
- `We're moving to Xcode 27 with an iOS 17 deployment target. What breaks or changes, and what's deprecated?`
- `The new widget shows in previews but not in the widget gallery, and the other one always shows 0. Find every cause.`
- `Build a saved-recipes screen with search, delete and favorites (iOS 17+).`

For reviews the agent groups findings by severity (blocks the task or loses work → feels non-native → modernize), gives file:line, who is affected and how to reproduce, and states which checks it actually ran.

## The lab

Open `lab/LumoLab.xcodeproj`, run the `LumoLab` scheme on an iOS 17+ simulator, pick a recipe and flip between **Broken** and **Repaired**. Synthetic data only, no network.

| User-visible problem | Recipe | Automated proof |
| --- | --- | --- |
| A late search result replaces newer results | `search` | Out-of-order responses, unit + UI test |
| Undo restores to the wrong place after the list changed | `undo` | Duplicate labels, neighbor IDs and Redo, unit + UI test |
| A weekly event drifts across a DST change | `time` | Explicit time zone, unit test |
| An upgrade drops records that share a label | `archive` | Versioned in-memory fixture, unit + UI test (not an on-device upgrade) |
| One screenshot slot is stale | `listing` | Per-slot audit on synthetic data, unit + UI test |
| A form error drops VoiceOver focus or ignores retries | `focus` | Deferred focus and retry counter, unit + UI test + accessibility audit (speech needs hardware) |
| An action is clipped at large text sizes | `adaptive` | `ViewThatFits` reflow at `.accessibility3`, UI test |
| A UIKit control hides its on/off state | `toggle` | Stable label, changing value, UI test (speech needs hardware) |
| Wrong language, currency or layout direction | `localization` | Compiled String Catalog (`en`/`ar`), RTL mirroring, UI test |
| Closing an edit sheet drops the split-view selection | `navigation` | `NavigationSplitView` sheet cancel, UI test |
| A widget or link route stacks duplicates | `widget` | Embedded extension and URL scheme checks, route unit tests, launch UI test |

Each recipe in [docs/RECIPES.md](docs/RECIPES.md) states exactly what its tests prove and what still needs a device.

## Verify locally

```sh
./Checks/verify.sh               # skill, command and manifest validation, install/zip smoke test,
                                 # trigger routing check, evals.json sync, eval structure, scanner,
                                 # Swift tests, simulator build, built-product inspection
./Checks/verify.sh <sim-UDID>    # also runs the UI tests on a dedicated simulator
./Checks/capture.sh <sim-UDID>   # Broken/Repaired screenshots (light/dark × default/AX XXXL) + manifest.json
```

Use a simulator you created for testing; the checks never erase or modify any other simulator. The latest verified run and its limits are recorded in [docs/STATUS.md](docs/STATUS.md).

The skill-only checks run without Xcode:

```sh
./Checks/install-skill.sh --check-only     # SKILL.md, links, commands and their TOML twins, subagent, manifests
python3 -I Checks/trigger-check.py         # each routing prompt in evals/triggers.json reaches the right entry point
python3 -I Checks/export-evals.py --check  # evals/evals.json matches the case folders
```

## Evals

Each folder in [`evals/`](evals/) holds a task prompt, any input files, a description of a good result and one gradable assertion per file. Run each prompt with your agent once with the skill installed and once without, then grade both outputs against the assertions. Results of our own runs are summarized in [docs/EVALS.md](docs/EVALS.md).

- [`evals/evals.json`](evals/evals.json) exports every case in skill-creator format (`skill_name`, `evals[]` with `id`, `prompt`, `expected_output`, `files`, `assertions`). It is generated — edit the case folders and run `python3 -I Checks/export-evals.py`.
- [`evals/triggers.json`](evals/triggers.json) holds positive and negative routing prompts for the skill and each command, including neighbors an agent may also have: Apple's Xcode 27 skills and a generic React/web skill. [`Checks/trigger-check.py`](Checks/trigger-check.py) ranks descriptions by TF-IDF and fails on a misroute or when two commands' descriptions collide. It is a cheap lint for description wording, not a model of how any agent routes.

## What has been verified

| Area | Status |
| --- | --- |
| Skill content vs Xcode 27.2 / iOS 27.2 SDK | API names and availability checked against the installed SDK; unverifiable facts marked "verify" |
| Lab | 12 unit + 14 UI tests, three consecutive clean runs on an iOS 27.2 simulator ([STATUS](docs/STATUS.md)) |
| CI (GitHub Actions) | [Verify](https://github.com/bylumoworks/ios-quality-skills/actions/workflows/verify.yml) runs on every push: skill, command, manifest and eval checks, lab unit tests and the lab build pass on the hosted macOS runner. Hosted images don't have Xcode 27 yet, so CI currently runs on the newest Xcode they offer (26.6) and the lab UI tests run locally only |
| Evals | 5 tasks, one run each, assertions written by us — a signal, not a benchmark ([EVALS](docs/EVALS.md)) |
| Real apps | Two production apps, names withheld, blind grading against answer keys written before any attempt ([evidence](docs/evidence/README.md)): skills ahead in all 6 comparisons on a fitness app across Claude Code, Codex CLI and Antigravity (largest gain +2.5/10 on an audit-and-fix task); 47 vs 45 of 60 on a reading-tracker app. One run per arm |
| Claude Code | Skill used by agents throughout development; plugin install from a published repo not yet tested |
| Codex CLI, Antigravity | Skill discovered from `.agents/skills/` and used in the real-app runs above; Codex `plugin marketplace add` + `plugin add` from the public repo installs 0.10.0 |
| Cursor, Gemini CLI | Manifests/command files present; **not yet tested** in those clients |
| UIKit-heavy and iPad-first apps | Covered by the guidance; **no end-to-end case yet** |
| Physical devices (VoiceOver speech, haptics, performance) | **Not tested** |
| Cost | 0.9.0 made a simple bug fix up to ~3× more expensive with no gain; 0.10.0's fast lane brought that to about +7% with the same result. Audit-and-fix tasks still cost more with the skill (Claude: 305k vs 216k tokens, but 8 vs 22 minutes) — see [evidence](docs/evidence/fitness-app.md#cost-and-what-changed-because-of-it) |

## Contributing

The most useful contribution is a small iOS example where an agent said "done" but the app is still broken for the user. New recipes, corrections, framework updates and command improvements are welcome too — see [CONTRIBUTING.md](CONTRIBUTING.md). A recipe needs a reproducible failure, a repair under the same inputs, a test that tells them apart, and honest limits. Synthetic data only.

## Source and license

Inspired by Jordan Morgan's *A Best-in-Class iOS App* (58th edition). The book series and its companion Xcode project are available free from the author at [bestinclassiosapp.com](https://bestinclassiosapp.com/). All guidance, lab code, fixtures and scripts in this repository are written independently; no text, code, images or assets from the book are included. This project is not affiliated with or endorsed by the author.

Released under the [MIT License](LICENSE).
