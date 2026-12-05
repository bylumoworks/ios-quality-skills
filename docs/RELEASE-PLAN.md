# First public release plan

The success criterion is not a large index. A developer who has never seen the repository can use a procedure on a real project, find the relevant runnable example, reproduce a failure and tell whether the repair held.

## Current deliverables

- A source navigation index of 105 headings from five books; not a claim of complete chapter implementation.
- Original native labs for representative issues. Book files, sample code and book assets stay at the official download site.
- Each recipe records behavior, broken and repaired paths, reproducibility and evidence limits.
- A neutral, independent review in two models, against a frozen snapshot before the newer cases were added. Findings are useful targets, not proof of behavior.

## Publication gates

1. Provide task-oriented modules across accessibility, design, UX, iOS framework integrations and developer tools. A module includes API choices with minimum OS, common failure, a reproducible recipe, and how to verify the result. Give unmapped and non-implemented topics explicit status.
2. Pass package tests and iPhone UI tests from a clean checkout. Confirm iPad split navigation and verify actual VoiceOver speech on hardware. Do not pass these based on a build.
3. For at least one extension, check embed, gallery/install, and the controlled user action against the host in cold and warm state. Use a separate simulator or test device; do not use production data.
4. Test installing and invoking the skill from two eligible developer clients, not just opening the README. Compare outputs against a held-out synthetic app with rubrics and keep the raw evidence.
5. Verify shareable screenshots/demos, a contribution from an unfamiliar checkout, CI, authorship/licenses of every payload class, and clear source credit. Do not publish third-party originals as part of release packaging.

## Subsequent high-value additions

Rotor ordering and alternative input; real app version migration with interruption; localization and plural rules beyond the existing card; Share and Action extension input lifetimes; App Clip invocation; widget intent and shared-storage races; CloudKit conflict and offline retry. Name entitlements or hardware constraints before declaring a recipe ready. Include a repeatable terminal handoff for each scenario where possible.
