# Changelog

All notable changes to ECM (Eidolons Context Management) are documented in this
file. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versioning: [SemVer 2.0](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] — 2026-07-07

Initial externalization of ECM into a standalone sibling-contract repo, promoted
from the nexus draft (`docs/specs/ecm/spec.md` + `docs/specs/ecm/policy.yaml`)
after the P1 kernel shipped in the [`Rynaro/eidolons`](https://github.com/Rynaro/eidolons)
nexus (nexus v2.2.0: `roster/context-policy.yaml` + `roster/pins.yaml`).

This is a **pre-1.0** release. It captures the P0/P1 design and the mechanical
conformance surface; broader host coverage (P2) and `atomos` — a committed
dedicated context-lifecycle MCP (P3) — remain to be built. See `docs/roadmap.md`
for the honest status.

### Added

- **`spec/ecm-0.1.md` — the normative ECM spec.** The five mechanisms (meter,
  pin set, externalize-before-compact, handoff brief, cache discipline), the
  seven-rule deterministic decision table (P1–P7, first-match), the host
  enforcement ladder, the ten P0 non-negotiables, the OWNS/DEFERS anti-scope
  table, and the resolved open-question verdicts (D1–D6). Standalone-ified from
  the nexus draft: nexus-internal path prefixes are dropped where they don't
  make sense outside the nexus, but every substantive clause is carried forward.
- **`schema/policy.v1.json` (JSON Schema 2020-12)** — the vendorable
  `context-policy.yaml` shape: `ecm_version`, `zones{amber,red,critical}`,
  `limits{compaction_depth_cap,...}`, `rules[]` (id `P1`..`P7`, `when`,
  `operation`), `operations{}`, `pins[]`, `audit{}`, `subagents{}`. The
  zone/operation/pin vocabulary is the only ECM-owned schema; everything else is
  referenced by version.
- **`schema/meter.v1.json` (JSON Schema 2020-12)** — the `meter.json` sidecar
  shape: `ecm_version`, `utilization` (0..1), `zone`
  (`green|amber|red|critical|unknown`), `estimate_source`, `compaction_count`,
  `budget{ceiling_tokens,spent_tokens_est}`, `updated_at`, plus optional fields.
- **`conformance/ecm-conformance.sh` — the standalone bash 3.2 checker.** Six
  MUST checks (C1–C6) + one advisory SHOULD check (C7), warn/block modes, stderr
  discipline, deterministic `--json` on stdout. No LLM, no network; hard deps
  `jq` + POSIX coreutils. The ECL closed-10 performative set is vendored as a
  read-only constant (a REFERENCE to ECL, not an ECM-owned enumeration).
- **`conformance/tests/` fixtures** — one all-pass fixture plus one
  deliberately-failing fixture per MUST check (`bad-zone` → C2, `shrunk-pins` →
  C4, `depth-cap-exceeded` → C6, `bad-envelope-performative` → C5,
  `missing-sidecar` → C6 sidecar-on-disk).
- **`templates/policy.yaml`** — a clean starter `context-policy.yaml` a consumer
  can copy, plus `templates/README.md`.
- **`examples/handoff-roundtrip/`** — a worked example: a red-zone `meter.json`,
  the policy verdict it produces (P3 → externalize → compact), a composed
  handoff brief, and its ECL envelope.
- **`docs/relationship-to-siblings.md`, `docs/rationale.md`, `docs/roadmap.md`,
  `.github/workflows/conformance.yml`, `README.md`, `CONTRIBUTING.md`,
  `LICENSE`, `ECM_VERSION`, `.gitignore`.**

### Drift register

ECM v0.1 ships with zero drifts. Entries (`D-1`, `D-2`, ...) will accumulate
under `[Unreleased]` as real consumer projects adopt and surface cases where the
spec is stricter or looser than live behavior.
