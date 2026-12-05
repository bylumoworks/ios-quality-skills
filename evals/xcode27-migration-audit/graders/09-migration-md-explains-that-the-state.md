---
type: llm
focus: trace
weight: 1
---

migration.md explains that the @State init assignment (_name = State(initialValue:)) is discarded because the declaration also has an initial value, and the fix removes the declaration's initial value
