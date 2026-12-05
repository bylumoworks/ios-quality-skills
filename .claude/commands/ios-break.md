---
description: Stress-test an iOS app's UI in the Simulator to find layouts that break. Tries the longest localized strings (German, Turkish, pseudolanguages), AX5 accessibility text size, right-to-left, dark mode, Increase Contrast, empty and huge data, and offline, takes screenshots, and reports each breakage with file:line.
argument-hint: "[screen or flow to stress; defaults to the main flows]"
disable-model-invocation: true
---

Invoke the ios-quality skill and follow its SKILL.md in **stress-test mode**. Use its `references/debugging-toolbox.md` for `simctl` recipes and `references/verification.md` for evidence tiers.

Target: $ARGUMENTS
If no target is given, stress the app's main flows and say which ones you covered.

Rules:
- Use a simulator you create for this run (or one the user names). Never erase or reconfigure any other simulator, and restore every setting you change before finishing.
- Do not edit app code. Temporary launch arguments, scheme overrides on the command line and fixture data passed through the app's existing debug hooks are fine; say which you used.
- Read every screenshot as a reviewer: overlapping or clipped controls, truncated labels, words broken mid-word, unreachable buttons, wrong mirroring, low-contrast text and misleading empty states are findings, on every screen you pass through.

Conditions to run (one at a time, then the worst combination):
1. Longest localized strings: German and Turkish if the app is localized (Turkish also exposes dotted/dotless i casing bugs), otherwise the double-length and bounded-string pseudolanguages via `-AppleLanguages`.
2. Largest accessibility text size (AX5): `xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`.
3. Right-to-left: an RTL language such as Arabic or Hebrew, or the right-to-left pseudolanguage.
4. Dark mode: `xcrun simctl ui <udid> appearance dark`.
5. Increase Contrast (and Reduce Transparency where the screen uses materials).
6. Data extremes: empty state, a single item, and a huge data set (very long titles, thousands of rows, large numbers and currencies).
7. Offline or failing network (where the app exposes a way to simulate it; otherwise read the error paths and say it was not run).

Report (Markdown):
- **Setup** — simulator name and runtime, app build, how each condition was applied.
- **Breakages**, ordered by harm: condition, screen, screenshot path, what breaks for whom, `file:line` of the responsible view or string, and the concrete fix.
- **Held up** — conditions and screens that rendered correctly (with screenshot paths).
- **Not run** — conditions you could not apply and why.
