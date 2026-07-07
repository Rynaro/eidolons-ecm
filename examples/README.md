# Examples

Worked ECM operations over a real context surface. Each passes
`conformance/ecm-conformance.sh <example>/ --mode block` with exit 0.

| Example | Demonstrates |
|---|---|
| `handoff-roundtrip/` | a red-zone meter with the compaction depth cap reached → rule **P4** → `handoff_fresh`; a composed handoff brief + its ECL `INFORM` envelope (`ecm/handoff-brief@0.1`, SHA-256 integrity); the `session_handoff` ingest → `session_end` → successor-recall round-trip (survey Gap G2) |

## Conventions

- Every `*.envelope.json` sidecar carries `PARENT_FILLS_SHA256` /
  `PARENT_FILLS_SIZE` placeholders for the ECL SHA fields. The emitter (or the
  kernel at runtime) fills them; the ECM conformance checker does NOT verify SHAs
  — it only checks envelope well-formedness, that `performative` is in the ECL
  closed-10 set, and that a handoff-brief envelope carries the integrity FIELD —
  so the examples conform as-is.
- The handoff brief travels as the existing ECL `INFORM` performative with an ECM
  artifact type (`ecm/handoff-brief@0.1`). ECM never adds an eleventh
  performative — the set is closed at ten (ECL P0).
- `session_handoff` ingest + `session_end` are the consumer's `crystalium_*`
  calls, not ECM's. ECM only DEFINES the operation and its content schema.
