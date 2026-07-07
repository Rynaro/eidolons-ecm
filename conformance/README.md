# ECM conformance checker

Standalone bash 3.2 conformance checker for ECM v0.1. Deterministic — no LLM, no
network. No runtime dependency on the nexus or any Eidolon repo.

## Hard requirements

- `bash` 3.2+ (the macOS system shell)
- `jq` (any reasonably modern version)
- POSIX coreutils (`find`, `sort`, `sed`, `grep`, `awk`, `basename`)

No `yq`: the `context-policy.yaml` is parsed with a tiny grep/awk subset reader,
because the policy format is ECM-owned and flat by construction.

## Usage

```bash
# Validate a context surface (warn mode — report, exit 0):
bash conformance/ecm-conformance.sh path/to/.context/

# Block mode — exit 3 on any hard (MUST) violation (use in CI / gates):
bash conformance/ecm-conformance.sh path/to/.context/ --mode block

# Machine-readable summary on stdout (findings still go to stderr):
bash conformance/ecm-conformance.sh path/to/.context/ --mode block --json
```

The target is the on-disk **context surface** — the directory holding
`meter.json`, `context-policy.yaml` (or `policy.yaml`), `pins.yaml` (or a
`pins:` block inside the policy), and — when a session succession has happened —
`handoff-*.md` + its `*.envelope.json`, plus `policy-log.jsonl`. In a live
consumer project this is conventionally `.eidolons/.context/`.

## Exit codes (ECM v0.1 §8.3)

| Code | Meaning |
|---|---|
| 0 | Conformant, or warnings-only under `--mode warn` (the default). |
| 1 | Usage error — bad args, missing/non-directory surface, missing `jq`. |
| 3 | A hard (MUST) violation under `--mode block`. |

`2` is RESERVED.

## The mechanical checks (six MUST + one SHOULD advisory)

| ID | Level | Asserts |
|---|---|---|
| C1 | MUST | `meter.json` present, valid JSON, and carrying the required fields (`ecm_version`, `utilization`, `zone`, `estimate_source`, `compaction_count`, `budget{ceiling_tokens,spent_tokens_est}`, `updated_at`) |
| C2 | MUST | `zone` is a legal enum value (`green`/`amber`/`red`/`critical`/`unknown`) AND consistent with `utilization` vs the thresholds, ±1 band tolerance. `zone:unknown` is always consistent (fail-open). |
| C3 | MUST | the policy declares `zones` with `amber < red < critical` AND all seven decision rules `P1`..`P7` are present (the first-match table) |
| C4 | MUST | the pin set (from `pins.yaml` and/or the policy `pins:` block) includes every one of the six default pins — never shrunk below the default set |
| C5 | MUST | a handoff brief (`handoff-*.md`, when present) has a sibling `*.envelope.json` whose `performative` is in the ECL closed-10 set and, for an `artifact.kind` of `ecm/handoff-brief@*`, carries a SHA-256 `integrity` field. No handoff and no envelope → **no C5 record** (skip). |
| C6 | MUST | `limits.compaction_depth_cap` present and `≤ 2`, `compaction_count ≤ cap`, AND — when `compaction_count > 0` — at least one externalization sidecar exists **on disk** (`handoff-*.md`, `externalized-*.json`, or `policy-log.jsonl`): the sidecar-on-disk P0 |
| C7 | SHOULD | **(advisory, never blocks)** when a non-`continue` operation was recorded (`compaction_count > 0` or a `handoff-*.md` exists), `policy-log.jsonl` SHOULD be present (the audit trail) |

**C7 is advisory.** A C7-only failure does NOT change the exit code — it stays
`0` even under `--mode block` (only the MUST checks C1–C6 block).

The ECL performative set is REFERENCED from a vendored constant in the script,
pointing at `schemas/performative.v1.json` in `Rynaro/eidolons-ecl`. ECM does not
re-enumerate it as ECM-owned. The checker does NOT verify ECL SHA-256 integrity —
that is the ECL verify gate's job (`eidolons run --verify`); C5 only asserts the
integrity FIELD is present.

## Fixtures (exit-code contract)

Under `tests/` — one all-pass fixture plus one genuinely-violating fixture per
MUST check (each proven RED, not a vacuous same-input re-run):

| Fixture | Check | `--mode block` exit | Proves |
|---|---|---|---|
| `all-pass/` | — | 0 | valid meter + policy + pins + handoff + envelope + policy-log → every check ok |
| `bad-zone/` | C2 | 3 | `zone:green` declared while `utilization:0.82` (red band) → inconsistent beyond ±1 |
| `shrunk-pins/` | C4 | 3 | pin set missing `esl_enforcement_mode` → shrunk below the default six |
| `depth-cap-exceeded/` | C6 | 3 | `compaction_depth_cap:3` → exceeds the hard cap of 2 |
| `bad-envelope-performative/` | C5 | 3 | handoff envelope `performative:"HANDOFF"` → not in the ECL closed-10 set |
| `missing-sidecar/` | C6 | 3 | `compaction_count:1` (a lossy op happened) but NO externalization sidecar on disk → sidecar-on-disk P0 violated (meter itself is valid, so C1 passes) |

The `all-pass/` fixture exits 0 in block mode (positive control). See
`tests/README.md` for the per-fixture detail.
