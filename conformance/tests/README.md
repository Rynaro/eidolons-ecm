# Conformance fixtures

One all-pass positive control plus one genuinely-violating context surface per
MUST check. Each violating fixture is a real violation (proven RED), not a
vacuous same-input re-run. Every fixture is the minimal set of files the checker
reads.

| Fixture | Check | `--mode block` exit | Why |
|---|---|---|---|
| `all-pass/` | — | 0 | valid `meter.json` (green, `compaction_count:1`) + full `context-policy.yaml` + six-pin `pins.yaml` + `handoff-*.md` + a conformant `ecm/handoff-brief@0.1` envelope + `policy-log.jsonl` → every MUST ok, C7 ok |
| `bad-zone/` | C2 | 3 | `zone:"green"` declared while `utilization:0.82` sits in the red band — a two-band mismatch, beyond the ±1 tolerance |
| `shrunk-pins/` | C4 | 3 | the pin set drops `esl_enforcement_mode` (present in neither `pins.yaml` nor the policy) — shrunk below the mandatory default six |
| `depth-cap-exceeded/` | C6 | 3 | `limits.compaction_depth_cap:3` — exceeds the hard cap of 2 (spec §4.3, P0 #6) |
| `bad-envelope-performative/` | C5 | 3 | the handoff envelope's `performative:"HANDOFF"` is not one of ECL's closed ten — a handoff brief must ride `INFORM` |
| `missing-sidecar/` | C6 | 3 | `compaction_count:1` (a lossy op happened) but NO externalization sidecar on disk (`handoff-*.md` / `externalized-*.json` / `policy-log.jsonl`) — the sidecar-on-disk P0. The `meter.json` itself is valid, so C1 passes: the failure isolates C6. |

`bad-zone`, `depth-cap-exceeded`, `shrunk-pins`, and `missing-sidecar` each carry
a valid version of every OTHER input so the block is attributable to exactly one
MUST check. `missing-sidecar` (having a `compaction_count>0` but no
`policy-log.jsonl`) additionally reports an advisory C7 `fail`; C7 is SHOULD-level
and never changes the exit code, so the block is still driven solely by C6.
