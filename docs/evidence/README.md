# Evidence from real apps

The [evals](../EVALS.md) use small synthetic tasks with assertions we wrote. These cases test the skill on real, production-size apps, with tasks and grading kept away from anyone who saw the skill. App names and code are withheld; the method, scores, costs and limits are reported in full, including where the skill lost.

| Case | Setup | Result |
| --- | --- | --- |
| [Fitness-tracking app](fitness-app.md) | 2 tasks × 3 agents (Claude Code, Codex CLI, Antigravity) × with/without skills; answer key and hidden test written before any attempt; blind grading | Skills ahead in all 6 comparisons: audit-and-fix +2.5 (Claude), +1.0 (Antigravity), +0.5 (Codex); bug fix +0.5 each. A critical contrast defect was caught only with skills. |
| [Reading-tracker app](reading-app.md) | 1 audit-and-fix task, Claude Code, with/without skill; blind pairwise review | Skill 47 vs 45 out of 60: better fix choice, accessibility and report; no-skill arm verified more cleanly. |

**Cost.** Measuring these runs exposed that version 0.9.0 made simple bug fixes up to ~3× more expensive with no gain. Version 0.10.0 adds a fast lane for single, well-specified bugs and trims what agents read; the overhead on that task fell to about +7%. Details in the fitness-app case.

**How to read this.** Each comparison is one run per arm. Differences of half a point are within run-to-run variation; the larger audit-and-fix gaps are the meaningful signal. Graders are language models working from code, reports, screenshots and logs; nothing was checked on a physical device or with VoiceOver speech.
