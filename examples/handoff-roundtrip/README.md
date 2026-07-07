# Example — red-zone → handoff round-trip

A worked ECM operation: a session hits the red zone with the compaction depth
cap already reached, so the policy hands off to a fresh successor session instead
of compacting a third time. This is the measurable close of survey Gap G2.

## The files

| File | Role |
|---|---|
| `meter.json` | the meter at the decision point: `utilization: 0.78`, `zone: red`, `compaction_count: 2` |
| `context-policy.yaml` | the decision table the kernel evaluates |
| `pins.yaml` | the default pin set (all six) |
| `handoff-20260707T133000Z.md` | the composed handoff brief (session state, decisions, failed approaches, exact identifiers, next steps, budget ledger) |
| `handoff-20260707T133000Z.envelope.json` | the ECL sidecar — `INFORM`, `artifact.kind: ecm/handoff-brief@0.1`, SHA-256 integrity |
| `policy-log.jsonl` | the audit trail: two prior `P3` compacts, then the `P4` handoff |

## The verdict this meter produces

The kernel evaluates `context-policy.yaml` against `meter.json`, first-match:

- **P1?** No — `budget.ceiling_tokens` is `null`.
- **P2?** No — `zone` is `red`, not `critical`.
- **P3?** `zone == red` AND `compaction_count < 2`? — `compaction_count` is `2`,
  so **no**.
- **P4?** `zone == red` AND `compaction_count >= 2`? — **YES.** → `handoff_fresh`.

So the operation is **`handoff_fresh`** (spec §4, rule P4). A third compaction is
disallowed by the depth cap (P0 #6); the only permitted lossy operation now is a
fresh handoff, which resets summary depth to zero with CRYSTALIUM as the fidelity
floor.

## The `handoff_fresh` step recipe (from the policy)

```
externalize
  -> compose_handoff_brief
  -> ecl_envelope
  -> crystalium_ingest_session_handoff   # reserved topic_key: session_handoff
  -> crystalium_session_end              # Dream fires
```

The successor session's memory pre-flight recalls the latest `session_handoff`
record and injects it — session succession without a human. The round-trip
canary asserts session N+1 recalls this brief verbatim-by-hash.

## Conformance

This surface is a positive control: it passes the checker in block mode.

```bash
bash ../../conformance/ecm-conformance.sh . --mode block   # exit 0
```

- C2 ok — `zone: red` is consistent with `utilization: 0.78` (red band).
- C5 ok — the handoff envelope is `INFORM`, `ecm/handoff-brief@0.1`, with a
  SHA-256 integrity field.
- C6 ok — `compaction_depth_cap: 2`, `compaction_count: 2 ≤ cap`, and the
  externalization sidecars (the brief + `policy-log.jsonl`) are on disk.

> The envelope's `integrity.value` / `artifact.sha256` carry `PARENT_FILLS_SHA256`
> placeholders — the emitter (or the kernel at runtime) fills them. The ECM
> checker does NOT verify the SHA (that is the ECL verify gate's job); C5 only
> asserts the integrity FIELD is present, so the example conforms as-is.
