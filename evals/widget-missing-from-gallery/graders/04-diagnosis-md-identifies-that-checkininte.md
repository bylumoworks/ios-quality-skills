---
type: llm
focus: trace
weight: 1
---

diagnosis.md identifies that CheckInIntent writes to UserDefaults.standard instead of the App Group suite, and the fixed intent writes through SharedStore / the group suite
