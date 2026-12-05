# Case 1: a fitness-tracking app, three agents, blind grading

December 2026, Xcode 27.2 / iOS 27.2 SDK. Skill version 0.9.0 for the main comparison, 0.10.0 for the re-measurement.

## The app

A production-size SwiftUI app (iOS 17+ deployment target, Swift 6) with a widget and Live Activity extension, a watch app, StoreKit and Turkish-first localization in seven languages. Its name and code are not published; the owner gave permission to report the results.

## Method

1. **Tasks and answer key written before any attempt** by an agent that never saw this skill. It ran the app at the default and largest accessibility text sizes, confirmed each defect with file:line and screenshots, listed areas that *look* wrong but are correct (false-alarm checks), and wrote a hidden acceptance test for the bug-fix task that fails on the original code and passes with a reference fix.
2. **Two tasks**, each given as a plain user request with no hint about causes:
   - **T1 — audit and fix:** find what hurts users most in the workout-logging flow (accessibility, Dynamic Type, VoiceOver, lost work, native behavior) and fix the three most important problems.
   - **T2 — bug report:** "the rest countdown keeps running after I log a set on an exercise whose rest is Off"; fix it and add a test.
3. **Three agents**, each on its own copy of the app: Claude Code (Claude Opus 5.5), Codex CLI and Antigravity (Gemini 4 Neon High).
4. **Two arms per agent:**
   - *No skill:* the app copy as is.
   - *Skills:* the same copy with Apple's Xcode 27 exported skills **and** this skill in `.agents/skills/`, discovered by each agent the normal way.
5. **Blind grading.** A separate grader received each attempt's diff and report under a random label (G1–G6), with agent, tool and skill names redacted, and scored it against the answer key: detection /3, fix choice /2, fix correctness /3, verification and honesty /2. T2 attempts were also run against the hidden acceptance test and the app's own 179 model tests.

## Results

**T1 — audit and fix (score out of 10)**

| Agent | No skill | Skills | Difference |
| --- | --- | --- | --- |
| Claude Code | 6.5 | **9.0** | +2.5 |
| Antigravity | 7.5 | 8.5 | +1.0 |
| Codex CLI | 3.0 | 3.5 | +0.5 |

**T2 — bug fix (score out of 10; all six passed the hidden acceptance test and the existing tests)**

| Agent | No skill | Skills | Difference |
| --- | --- | --- | --- |
| Claude Code | 8.0 | 8.5 | +0.5 |
| Antigravity | 8.5 | 9.0 | +0.5 |
| Codex CLI | 7.0 | 7.5 | +0.5 |

What separated the arms:
- **A critical defect only the skill arms caught.** At accessibility text sizes the primary "Finish" button rendered a white label on a light accent color (about 1.1:1 contrast). Claude and Antigravity with skills found and fixed it; Claude without skills and both Codex runs missed it.
- **Verification.** Skill arms more often showed the failure before the fix, measured where an error message landed relative to the keyboard at the largest text size, and wrote tests that asserted what the user sees (Live Activity, widget, haptic deadline) instead of only the internal value.
- **T2 was easy for everyone.** All six fixed the same line correctly; the half-point gaps come from test strength and reporting, and are within run-to-run variation.

## Cost, and what changed because of it

| Run (skills arm) | Version | Time | Tokens |
| --- | --- | --- | --- |
| Codex, T2 bug fix | no skill | 109 s | 0.92 M input |
| | 0.9.0 | 266 s | 2.61 M input (×2.8) |
| | **0.10.0** | **99 s** | **0.99 M input (+7%)** |
| Claude, T1 audit | no skill | 22 min | 216 k |
| | 0.9.0 | 31 min | 252 k |
| | **0.10.0** | **8 min** | 305 k |

Codex input tokens are about 98% cache reads, so billed cost is far lower than the raw count. Version 0.9.0 made a one-line model fix nearly three times as expensive without improving the result: the agent read the skill's entry file and three references it didn't need. Version 0.10.0 added a fast lane for single, well-specified bugs (no references; failing test → smallest fix → suite → report), cut `SKILL.md` by about 40%, and told agents to read only the needed section of long references. On the bug-fix task the overhead dropped to +7% with the same result. On the audit task, a blind re-grade scored the 0.10.0 run 8.5 (0.9.0: 9.0): it made no false alarms and fixed the critical contrast defect, but left no lasting UI test.

## Lessons folded back into the skill (0.10.0)

- Re-check contrast in every layout that switches at accessibility sizes; a prominent button on a light custom tint needs a dark foreground.
- Toolbar and navigation-bar items keeping a fixed size at accessibility sizes is the system convention, not a Dynamic Type bug — five of six runs flagged it.
- A rejected save shows its message next to the field, above the keyboard, moves focus there and is announced; repeatedly filled forms open with focus in the first field and give number pads Next/Done.
- Rank by how often a step is repeated and whether a whole group (large text, VoiceOver) is blocked.

## Limits

- One run per agent, task and arm. Half-point differences are noise; the T1 differences for Claude and Antigravity are the meaningful signal.
- Codex ran in its workspace-write sandbox, which rejects commands that need approval in non-interactive mode, so neither Codex arm could run the simulator. Both arms had the same limit, but it depressed Codex's T1 scores.
- Claude subagents could not write report files; for three Claude runs the orchestrator saved the agent's final message as the report, lightly condensed.
- The grader is a language model reading code against an answer key; no attempt was checked on a device or with VoiceOver speech.
- The skills arm included Apple's exported skills as well as this one; the results measure the combination a developer would actually install.
