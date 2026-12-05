---
tags: [skill-creator]
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

We're switching our Stickerbook app to build with Xcode 27 (iOS 27 SDK) next sprint. Deployment target stays iOS 17. The project currently builds clean with no warnings. Here are the app delegate, our main view and the Info.plist. What will break or behave differently once we build with the iOS 27 SDK, what's deprecated, and what should we change? Prioritize, and give a corrected version of each file (AppDelegate.fixed.swift etc.; add new files if the fix needs them). Write the plan to migration.md.

Input files: AppDelegate.swift, ProfileView.swift, Info.plist
