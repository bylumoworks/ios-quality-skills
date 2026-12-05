# Eval results

How much does the skill change an agent's output? Each case in [`evals/`](../evals/) was run by a fresh agent **with** the skill and **without** it, and both outputs were graded against the case's assertions by a separate grader agent. Assertions check concrete, verifiable properties of the result (code, report, verification steps) — not style.

## Latest run — December 2026, Xcode 27.2 / iOS 27.2 SDK

| Case | What it asks | With skill | Without skill |
| --- | --- | --- | --- |
| `xcode27-migration-audit` | Audit an app-delegate-era app moving to the iOS 27 SDK (iOS 17 deployment target) and correct its files | 12/12 | 10/12 |
| `widget-missing-from-gallery` | Find every cause of a widget missing from the gallery and another showing stale data; fix and give device steps | 9/9 | 8/9 |
| `review-legacy-swiftui-view` | Prioritized accessibility/native review of a legacy SwiftUI screen, plus a corrected file | 11/11 | 10/11 |
| `build-recipes-list-screen` | Build a searchable list with delete and favorites | 10/10 | 8/10 |
| `custom-rating-control-a11y` | Make a custom star rating work with VoiceOver, Voice Control, Switch Control, Dynamic Type and Reduce Motion | 10/10 | 9/10 |
| **Total** |  | **52/52 (100%)** | **45/52 (87%)** |

Cost: with the skill, runs used roughly 35–40% more tokens and about 20–40 seconds more, mostly from reading references.

What the runs without the skill missed:
- the iOS 27 SDK launch-screen requirement, and an `@State` value assigned in `init` being discarded (and stated `PreviewProvider` was not deprecated);
- testing an interactive widget's action with the app not running; Swift 6 concurrency errors in shared storage;
- a corrected file that did not compile in Swift 5 language mode;
- titles truncated at accessibility text sizes; delete without undo or confirmation;
- 44×44 pt targets for a custom control.

## Limits of this evidence

- One run per case and configuration; agent output varies between runs.
- Assertions were written by the skill's authors; some check facts the skill teaches. Treat the totals as a signal, not a benchmark.
- For three cases the no-skill result comes from the previous iteration (identical prompts and assertions; the no-skill run does not depend on the skill).
- Generated code was typechecked against the iOS SDK; none of it was run on a device or with VoiceOver.
