# Case 2: a reading-tracker app, skill vs no skill, blind pairwise review

December 2026, Xcode 27.2 / iOS 27.2 SDK, skill version 0.10.0, Claude Code (Claude Opus 5.5).

## The app

A production SwiftUI + SwiftData app for tracking personal reading (iOS 26 deployment target, Swift 6 strict concurrency, Turkish and English String Catalogs, widgets, StoreKit), with its own repository rules in `AGENTS.md`/`CLAUDE.md`. Its name and code are not published; the owner gave permission to report the results.

## Method

- **One task, two arms**, each on its own copy of the same commit and its own simulator, run at the same time:
  > Do a best-in-class pass over the core reading flow (Today → book detail → update reading progress → finish a book) and the library/search flow. Find the problems that most hurt real users — accessibility, native iOS behavior on the iOS 27 SDK, responsiveness, correctness and lost work — then fix the 5 most important ones. Keep the architecture and the repo rules. Verify: build, unit tests, edited UI tests, screenshots at the default and largest accessibility size.
- *Skill arm:* told to read this skill and follow the output contract of `/ios-fix`. *No-skill arm:* the same task with no skill (and told not to load any).
- **Blind pairwise review.** A separate reviewer received both attempts as "X" and "Y" (reports, diffs, screenshots, logs; identifiers redacted), read both diffs in full, checked claims against the logs and scored six criteria from 1 to 10.

## Result

| Criterion | No skill | Skill |
| --- | --- | --- |
| Choice of fixes (harm × reach) | 7 | **8** |
| Correctness and code quality | 8 | 8 |
| Repo rules and platform conventions | 8 | 8 |
| Accessibility quality | 7 | **8** |
| Verification honesty and thoroughness | **8** | 7 |
| Report usefulness | 7 | **8** |
| **Total** | 45 | **47** |

Reviewer's verdict, condensed: both are good, conservative passes and share the three biggest fixes, almost line for line (no more silently lost progress or quotes when a sheet is swiped away; confirmation before a menu action that ends a reading; the system search field). A real user would be *modestly* better served by the skill arm: it fixed the book-detail screen at the largest text sizes, where the no-skill arm documented broken words in its own screenshot but left them, and it made search usable with VoiceOver (announced results, a book-specific label on each add button). The no-skill arm found and fixed a real word-breaking problem in the library rows that the skill arm missed, added library search, and verified more cleanly (one final run of every touched UI test class plus a regression run showing two failures were pre-existing).

## What we changed because of it

- Verification: after editing tests, rerun every touched test class in one final run and report that run, not a sum of partial runs; when a failure looks unrelated, prove it on the original build.
- Screenshots of screens you only pass through count: the skill arm walked past the broken library rows.

## Limits

- One run per arm, one agent. A 2-point gap out of 60 is small; read it as "no worse, somewhat better for accessibility", not a decisive win.
- Both agents once sent two taps to the other arm's simulator before it had finished booting (each disclosed it). Neither attempt depended on that simulator's state.
- No VoiceOver speech, device or Instruments check by either arm; both said so.
