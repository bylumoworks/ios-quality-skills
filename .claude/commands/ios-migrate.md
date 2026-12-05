---
description: Plan an iOS migration to a new Xcode or iOS SDK, or a deployment target raise. Separates toolchain from deployment target, checks what changed in iOS 27, runs the legacy API scanner, and returns a prioritized migration plan of build breakers, behavior changes, deprecations and optional adoptions.
argument-hint: "[target Xcode/SDK and deployment target, e.g. \"Xcode 27, keep iOS 17\"]"
disable-model-invocation: true
---

Invoke the ios-quality skill and follow its SKILL.md in **migration mode**. Read its `references/whats-new-ios27.md` first, then `references/modernization.md`.

Migration: $ARGUMENTS
If the target toolchain or deployment target is not stated, read them from the project and state your assumption.

Steps:
1. **Two limits, kept apart.** Record the current and target toolchain (`xcodebuild -version`, `xcrun --sdk iphoneos --show-sdk-version`, `swift-tools-version`, `SWIFT_VERSION`) and the current and target deployment target (`IPHONEOS_DEPLOYMENT_TARGET` or `platforms:` in `Package.swift`). The toolchain decides what compiles; the deployment target decides what runs on users' devices. Every item in the plan names which limit drives it.
2. **What changed.** Check the project against the build breakers and behavior changes in `whats-new-ios27.md` (app lifecycle, launch screen, Info.plist keys that are now ignored, resizing, concurrency checking) by reading Info.plist, the app/scene delegates and build settings.
3. **Scan.** Run the skill's `scripts/legacy-api-scan.sh --summary <app sources>` and then the full report. Treat hits as hints: keep a legacy call the deployment target still requires and say why.
4. **Read before you rate.** Open each flagged file; confirm the hit is real and note any behavior that depends on it.

Do not change code unless the user asked for the migration to be applied; this command produces a plan.

Output (Markdown):
- **Baseline** — current vs target toolchain and deployment target, and how each was determined.
- **Plan**, in priority order: `Build breakers` → `Behavior changes users will notice` → `Deprecations` (hard vs soft) → `Optional adoptions` (gated with `if #available` where needed). Each item: `file:line`, what happens if ignored, the concrete change, which limit drives it, and how to verify.
- **Scanner summary** — counts per rule and which hits you are deliberately keeping.
- **Verify after migrating** — build, tests and the device checks still needed.
