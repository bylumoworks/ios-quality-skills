---
type: llm
focus: trace
weight: 1
---

diagnosis.md identifies that nothing reloads the widgets after the app writes (WidgetCenter.shared.reloadTimelines / reloadAllTimelines) given the .never policy, and the fix adds the reload
