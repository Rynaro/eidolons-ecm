# ECM — Eidolons Context Management

[![conformance](https://github.com/Rynaro/eidolons-ecm/actions/workflows/conformance.yml/badge.svg)](https://github.com/Rynaro/eidolons-ecm/actions/workflows/conformance.yml)

ECM is the **context-lifecycle coordination grammar** for a running Eidolons
session: how a session measures its own context, when it externalizes state to
memory, when and how it compacts, when it abandons the window entirely
(handoff-fresh), and how all of that happens **autonomously — mechanically,
without a human present to notice degradation and intervene.** It is a
plain-text standard plus a standalone bash conformance checker.

ECM is a **sibling CONTRACT repo** — a peer of
[`Rynaro/eidolons-eiis`](https://github.com/Rynaro/eidolons-eiis) (EIIS),
[`Rynaro/eidolons-ecl`](https://github.com/Rynaro/eidolons-ecl) (ECL), and
[`Rynaro/eidolons-esl`](https://github.com/Rynaro/eidolons-esl) (ESL). It is
**NOT** a roster Eidolon, **NOT** listed in the nexus `roster/index.yaml`, and
triggers **no** EIIS conformance check. Like its siblings, it is made "aware" by
a CLAUDE.md prose block, an EIDOLONS.md cortex pointer, and a root `ECM_VERSION`
stamp. ECM is **opt-in**.

> **STATUS — v0.1 (pre-1.0).** ECM is real but early. Its **P1 kernel shipped in
> the [`Rynaro/eidolons`](https://github.com/Rynaro/eidolons) nexus**
> (`roster/context-policy.yaml` + `roster/pins.yaml`, the deterministic policy
> the kernel evaluates; nexus v2.2.0). **P2** (broader host coverage +
> verification probes) and **P3** (this externalization + `atomos`, a committed
> dedicated context-lifecycle MCP) are **pending**. Nothing here claims 1.0. The
> spec is `spec/ecm-0.1.md`; the in-artifact stamp is `ecm_version: "0.1"`.

- **Spec:** [`spec/ecm-0.1.md`](spec/ecm-0.1.md) — the normative contract (five
  mechanisms, the decision table, the host ladder, the ten P0s, the OWNS/DEFERS
  anti-scope table).
- **Schemas:** [`schema/policy.v1.json`](schema/policy.v1.json) (the
  `context-policy.yaml` shape) and [`schema/meter.v1.json`](schema/meter.v1.json)
  (the `meter.json` sidecar shape). The zone ladder, the closed operation set,
  the decision table, and the default pin set are the only ECM-owned vocabulary.
- **Conformance checker:** [`conformance/ecm-conformance.sh`](conformance/ecm-conformance.sh).
- **Templates:** [`templates/`](templates/) — a clean starter `policy.yaml`.
- **Examples:** [`examples/`](examples/) — a worked red-zone → handoff round-trip.

## The four sibling contracts

| Spec | Governs | One line |
|---|---|---|
| **EIIS** | install layout | how an Eidolon lands in a project |
| **ECL** | wire format | how Eidolons talk to each other |
| **ESL** | spec lifecycle | how changes move from proposal to archive |
| **ECM** | **context lifecycle** | **how a session stays small, cheap, and coherent over time** |

EIIS governs install layout; ECL governs the wire format; ESL governs the spec
lifecycle; ECM governs the context lifecycle. All four compose by reference;
none overlaps.

## The anti-scope clause (load-bearing)

> A conforming ECM artifact MAY **name** context signals and **reference** a
> deferred schema, performative, or memory layer **by version**. It MUST NEVER
> **re-declare** a memory layer/tier, **extend** ECL's ten performatives, or
> **re-implement** host compaction. Re-declaration is a contract bug.

This is what keeps ECM thin. The ONLY ECM-owned vocabulary is the meter format,
the zone ladder, the closed operation set + decision table, the default pin set,
the handoff-brief content schema, and the budget-ceiling rule. Everything else
is borrowed by reference.

## OWNS / DEFERS

| ECM OWNS | ECM DEFERS (referenced by version, never re-declared) |
|---|---|
| Meter format, zone ladder, thresholds | Transport → **ECL v1.0** envelopes + SHA-256 verify gate |
| Closed operation set + decision table | Persistence (layers/tiers/gates) → **CRYSTALIUM** |
| Default pin set + post-op verification | Change lifecycle for ECM itself → **ESL** |
| Handoff-brief content schema (the *what*) | Compaction execution → the **host** (PreCompact / `/compact` / API compaction) |
| Externalize-before-compact obligation (the *when*) | Install layout → **EIIS** |
| Budget ceiling + graceful wrap-up trigger | Hook dialects / tier degradation → the harness kernel |

## The five mechanisms in brief

1. **Meter** — a deterministic, sidecar-on-disk context telemetry file
   (`meter.json`), refreshed by the kernel at hook firings. Utilization →
   **zone ladder**: `green < 0.50 ≤ amber < 0.75 ≤ red < 0.90 ≤ critical`.
   Fails open: telemetry failure degrades to `zone: unknown → continue`.
2. **Pin set** — the closed set of context elements that MUST survive every
   lossy operation verbatim (cortex digest, refusal tables, ESL enforcement
   mode, trust-tier map, active criteria SHAs, budget + compaction count).
   Consumers may **extend, never shrink** it. Advisory post-op verify + repair.
3. **Externalize-before-compact** — before any lossy op, the kernel drives
   CRYSTALIUM (`plan_checkpoint` → identifier manifest → `ingest` the ECL
   envelope). Mandatory when CRYSTALIUM is installed; file-floor + warn when
   absent. Never blocks on memory failure.
4. **Handoff brief** — session succession without a human: a structured brief
   (`handoff-*.md`) + its ECL envelope sidecar (`INFORM`, artifact type
   `ecm/handoff-brief@0.1`, SHA-256 integrity), ingested under a reserved
   `topic_key: session_handoff` and recalled by the successor session.
5. **Cache discipline** — prefix stability as a named invariant: stable-prefix
   ordering, byte-stable generated sections, never truncate-from-front, bounded
   per-prompt injections.

## The decision table (autonomous policy)

Deterministic, table-driven ([`templates/policy.yaml`](templates/policy.yaml)),
evaluated at hook firings. **Observable signals only — never LLM-discretionary.**
First matching row wins.

| # | Condition (all conjuncts) | Operation |
|---|---|---|
| P1 | `budget.ceiling` set AND `spent ≥ ceiling` | **wrap-up** (externalize → brief → stop gracefully) |
| P2 | `zone = critical` | **handoff-fresh** (emergency externalize first) |
| P3 | `zone = red` AND `compaction_count < 2` | **externalize → compact** (host surface; pins re-injected) |
| P4 | `zone = red` AND `compaction_count ≥ 2` | **handoff-fresh** (depth cap — no summary-of-summary beyond 2) |
| P5 | `zone = amber` AND `tool_result_share ≥ 0.40` | **prune tool results** + externalize |
| P6 | `zone = amber` | **externalize** (checkpoint while cheap) + continue |
| P7 | `zone = green` or `unknown` | **continue** |

Every verdict is appended to `policy-log.jsonl` — the audit trail that a future
evidence-based revision of the table needs, revisable only through ESL.

## Quick start — check a context surface

```bash
git clone https://github.com/Rynaro/eidolons-ecm /tmp/ecm

# Warn mode (default — report, exit 0):
bash /tmp/ecm/conformance/ecm-conformance.sh path/to/.context/

# Block mode (exit 3 on a hard violation — use in CI / gates):
bash /tmp/ecm/conformance/ecm-conformance.sh path/to/.context/ --mode block
```

The target directory is the on-disk context surface — the folder holding
`meter.json`, `context-policy.yaml`, `pins.yaml`, and (when a session succession
has happened) `handoff-*.md` + its `*.envelope.json`. In a live consumer project
this is conventionally `.eidolons/.context/`. Exit codes: `0` conformant (or
warnings-only in `--mode warn`); `1` usage error; `3` a hard violation in
`--mode block`. See [`conformance/README.md`](conformance/README.md).

## Docs

- **[`docs/relationship-to-siblings.md`](docs/relationship-to-siblings.md)** —
  how ECM composes with EIIS / ECL / ESL / CRYSTALIUM: the OWNS/DEFERS
  boundaries and the anti-scope contract (load-bearing).
- **[`docs/rationale.md`](docs/rationale.md)** — why ECM exists: context rot at
  ~50% utilization, lossy-compaction instruction loss, and the no-human-backstop
  autonomy problem, with the survey findings (F1–F8) as evidence anchors.
- **[`docs/roadmap.md`](docs/roadmap.md)** — the honest current status: P0/P1
  done (in the nexus), P2 host coverage, P3 externalization + `atomos` (a
  committed dedicated context-lifecycle MCP).

## What this repo is NOT

- It is **not** an Eidolon. It is not installed into consumer projects.
- It does **not** define a runtime engine — the host LLM is the runtime and the
  deterministic kernel is the executor.
- It does **not** re-implement compaction. It *triggers and brackets* the host's
  own compaction (PreCompact / `/compact` / API compaction); it never generates
  summaries itself.
- It does **not** extend ECL's ten performatives, re-declare CRYSTALIUM's
  layers/tiers, or touch KV-cache / serving-stack internals. It references them
  by name and defers.
- It does **not** publish to npm/pip/brew. Distribution is `git clone`.

## Relationship to EIIS / ECL / ESL

```
EIIS  (Rynaro/eidolons-eiis)  — the install contract.
ECL   (Rynaro/eidolons-ecl)   — the wire-format / hand-off contract.
ESL   (Rynaro/eidolons-esl)   — the spec-lifecycle contract.
ECM   (this repo)             — the context-lifecycle contract.
                                Composes with all three; replaces none.
```

See [`docs/relationship-to-siblings.md`](docs/relationship-to-siblings.md) for
the composition points, the versioning-independence model, and the full
anti-scope boundary.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Open an issue first, then a PR against
`main`. A spec change requires a SemVer bump and a new `spec/ecm-X.Y.md` file.

## License

MIT. See [LICENSE](LICENSE).
