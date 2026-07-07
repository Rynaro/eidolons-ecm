# Templates

A clean starter for the ECM context surface.

| File | Copy to | Purpose |
|---|---|---|
| `policy.yaml` | `.eidolons/.context/context-policy.yaml` | the decision table + zones + limits + default pin set the kernel evaluates |

## How to use

1. Copy `policy.yaml` into your context surface (conventionally
   `.eidolons/.context/context-policy.yaml`).
2. Adjust `zones` / `limits` if you must — but override **down**, never up past
   host limits, and keep `compaction_depth_cap ≤ 2`.
3. Keep **all seven rules** `P1`..`P7` (the table is a first-match closed set)
   and **all six default pins** (a consumer may append via a `context.pins_extra`
   list, never shrink the set).
4. The kernel writes `meter.json`, `policy-log.jsonl`, and — on a session
   succession — `handoff-*.md` + its `*.envelope.json` alongside it. You do not
   hand-author those; they are kernel output.
5. Validate the surface: `bash conformance/ecm-conformance.sh .eidolons/.context/
   --mode block` should exit 0 once a valid `meter.json` and the default pins are
   in place.

The starter policy is byte-for-byte the shape the conformance checker's
`all-pass/` fixture uses (minus the fixture-relative audit paths), so a copy that
you do not otherwise edit passes C3/C4/C6 by construction.
