---
tags: [skill-creator]
max_turns: 20
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

Two widget problems in our habit app (iOS 17+, building with Xcode 27). 1) The new Check In widget looks fine in Xcode previews but never shows up in the widget gallery on device. 2) The Streak widget always shows 0, even right after checking in inside the app. The widget files are attached, plus NOTES.txt describing our targets and entitlements. Tell me every cause you can find, fix the code, and give me exact steps to verify on a device. Write diagnosis.md and put corrected Swift files next to it with a .fixed.swift suffix.

Input files: HabitWidgetsBundle.swift, StreakWidget.swift, CheckInWidget.swift, SharedStore.swift, NOTES.txt
