# Contributing to ECM

ECM (Eidolons Context Management) is a small standards repo. Contributions fall
into four categories; the bar and process differ for each.

## 1. Spec changes (`spec/ecm-X.Y.md`)

These are normative. They affect every session that follows the context
lifecycle.

- **Open an issue first** describing the intent and the SemVer impact.
- An additive change (a new OPTIONAL field, a new SHOULD) goes in the next minor.
  Create a new file `spec/ecm-0.x+1.md` rather than editing the previous one.
- A change that removes a field or tightens a SHOULD into a MUST is a **major**.
- **Anti-scope is P0.** A spec change MUST NOT re-declare a CRYSTALIUM memory
  layer/tier, extend ECL's ten performatives, or re-implement host compaction.
  Name and reference them by version. The only ECM-owned vocabulary is the meter
  format, the zone ladder, the closed operation set + decision table, the
  default pin set, the handoff-brief content schema, and the budget rule.
- Keep `spec/ecm-X.Y.md` ≤ ~420 lines and hand-written. A contract that preaches
  the context economy must not itself ship bloated.

## 2. Schema changes (`schema/policy.v1.json`, `schema/meter.v1.json`)

- JSON Schema **2020-12**. Run `jq empty schema/policy.v1.json` and
  `jq empty schema/meter.v1.json` locally.
- Adding an OPTIONAL field is additive (next minor). Removing or tightening a
  field is a major.
- The "consumers may extend, never shrink the default pin set" rule is NOT in
  the schema (JSON Schema cannot express a set-superset constraint against an
  external default) — it is a conformance-checker rule (C4). Do not try to
  encode it in the schema.

## 3. Conformance changes (`conformance/`)

- **Bash 3.2 only** — no `declare -A`, no `${var,,}`/`${var^^}`, no
  `readarray`/`mapfile`, no `&>>`. macOS ships bash 3.2 as the system shell.
- Run `shellcheck -S error conformance/ecm-conformance.sh`.
- Keep it deterministic and offline — no `curl`/`wget`/`nc`; identical input
  yields byte-identical `--json` stdout. Hard deps are `jq` + POSIX coreutils
  only (no `yq`: the policy YAML is parsed with a tiny grep/awk subset reader,
  because the policy format is ECM-owned and flat by construction).
- Add a fixture under `conformance/tests/` for every new failure mode. Prove it
  RED before the fix (a same-input re-run that passes vacuously is not a test).
- Exit codes are normative — see §8 of the spec (`0`/`1`/`3`; `2` reserved).
- Every trigger stays **mechanical** — a function of observable signals only.
  Never add an LLM-discretionary or network-dependent check.

## 4. Templates / examples (`templates/`, `examples/`)

- Copying `templates/policy.yaml` MUST produce a policy that passes
  `conformance/ecm-conformance.sh --mode block` when paired with a valid meter +
  the default pin set.
- The starter policy MUST keep all seven decision rules (P1–P7) and all six
  default pins. Examples must keep the handoff envelope's `performative` in the
  ECL closed-10 set and its `artifact.kind` at `ecm/handoff-brief@*`.

## Pull requests

- One concept per PR. Title: `<area>: <imperative description>`.
- Link the issue; CI MUST be green before review.

## Releasing

- `ECM_VERSION` (full SemVer, e.g. `0.1.0`) MUST agree with the `MAJOR.MINOR` of
  the newest `spec/ecm-X.Y.md` and the in-artifact `ecm_version` stamp
  (`MAJOR.MINOR`, e.g. `0.1`).
- Update `CHANGELOG.md` `[Unreleased]` → `[X.Y.Z] — YYYY-MM-DD` before tagging.

## License

By contributing you agree your contribution is licensed under MIT.
