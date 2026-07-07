# Roadmap: honest status

**Version:** 0.1 (P1 kernel shipped in the nexus; P2/P3 in progress)
**Date:** 2026-07-07

> ECM is **pre-1.0**. This document is the honest status: what has shipped, what
> is building, and what is committed but not yet started. Nothing here claims
> 1.0. Ceremony must earn its keep — every candidate solves a measured problem
> (see `docs/rationale.md`) or it is not on the roadmap.

---

## Phase status at a glance

| Phase | Scope | Status |
|---|---|---|
| **P0** | Research ingest + the spec + `context-policy.yaml` + `pins.yaml` + the cortex documentary floor | **DONE** |
| **P1** | Kernel verbs + meter + policy log + Claude Code hook recipes + the CRYSTALIUM handoff convention + the round-trip canary | **SHIPPED** in the nexus (v2.2.0) |
| **P2** | Verification probes + more hosts (Codex / OpenCode / Copilot / Cursor) + lock + schema + bats | **IN PROGRESS** |
| **P3** | This externalized spec + bash checker + T2/T1 shipped blocks + cortex §ECM prose + **`atomos` MCP** | **IN PROGRESS** (this repo is the spec/checker slice; `atomos` is committed, not yet built) |

---

## P0 — DONE

The research survey (`context-lifecycle-survey-2026-07`), this spec, the
machine-readable `context-policy.yaml` + `pins.yaml`, and the always-loaded
cortex §Context-protocol documentary floor. The two P0-era open decisions and
four gap decisions were resolved by FORGE deliberation (D1–D6; see spec §10).

## P1 — SHIPPED (in the nexus, v2.2.0)

- Kernel verbs `context status | policy | externalize | handoff` — pure bash 3.2
  + jq, non-LLM, table-driven from the policy.
- `meter.json` + `policy-log.jsonl` sidecars.
- Claude Code hook recipes in the harness installer: SessionStart `compact`
  matcher → pin re-inject + handoff recall; UserPromptSubmit → meter digest +
  policy verdict; PostToolUse → meter refresh.
- The CRYSTALIUM `topic_key: session_handoff` convention + `contains_tool_origin`
  provenance flag.
- The handoff round-trip canary (a brief written in session N is recalled
  verbatim-by-hash in session N+1) — the measurable close of survey Gap G2.

## P2 — IN PROGRESS (verification + more hosts)

- Pin-set verification probe (post-op grep + repair by re-injection).
- Deep-doctor context probes reporting the effective host tier.
- The **Codex** adapter (T3: UserPromptSubmit dual-mode + SessionStart inject).
- **OpenCode** (T1 documentary + plugin-shim meter), **Copilot** / **Cursor**
  (T2) coverage.
- Consumer lock + schema additions (`context:` block; effective-tier field).
- bats suites for the kernel verbs and the policy evaluator.

## P3 — IN PROGRESS (externalization + atomos)

### This repo — the externalized spec + checker (delivered)

- `spec/ecm-0.1.md` + `schema/*.v1.json` + the standalone bash-3.2 conformance
  checker (ESL-style), templates, examples, CI. The sibling-contract shape,
  mirroring `eidolons-eiis` / `eidolons-ecl` / `eidolons-esl`.
- The T2/T1 host shipped blocks and the cortex §ECM prose land alongside.

### atomos — a COMMITTED dedicated context-lifecycle MCP

`atomos` is a **GO** — a committed P3 build track, not a conditional or a
maybe. It is a dedicated context-lifecycle MCP (a tonberry-analog) and the
ecosystem's **fifth sibling MCP**.

**What atomos is:** the **compose/verify executor** as an MCP surface. It
*composes* the handoff brief and *verifies* pin sets / ECL envelopes — the
mechanical compose-and-check slices of the ECM contract, exposed as MCP tools a
host can call.

**Its scope fence (a design constraint on atomos, carried from the design
record — NOT a condition on whether it ships):**

- `atomos` **owns** compose/verify execution only.
- `atomos` does **not** own meter / policy / trigger — those stay in the
  deterministic kernel. `atomos` is an executor, never the policy brain.
- `atomos` does **not** perform context injection — injection is host-side (an
  MCP cannot manufacture a host injection channel a host does not expose). The
  kernel-verb + host-hook path stays **canonical** for injection; `atomos` sits
  beside it, not in place of it.

This is the same division of labour ECM already uses with CRYSTALIUM
(persistence) and ECL (transport): ECM the contract owns the policy vocabulary;
`atomos` is an *implementation surface* for the compose/verify slices of it.

---

## Carried gaps (ownership clarification, not roadmap items)

| Gap | What it is | How ECM addresses it |
|---|---|---|
| **G1** | No formal cache/compact/reset cost model exists in the literature | Deterministic table + `policy-log.jsonl` audit trail; a better table is derived later through ESL, from that evidence |
| **G2** | Cross-session persistence quality is unstudied | The handoff brief + the round-trip canary (a measurable close) |
| **G3** | Compaction-boundary information leakage | `contains_tool_origin` provenance; pins never carry T3 content; the memory's corroboration gate guards promotion |
| **G4** | Repeated-compaction fidelity is unstudied | Conservative depth cap = 2, then handoff-fresh |

---

## Explicitly out of scope (permanently)

- **KV-cache compression, serving-stack work, provider internals.** Eidolons is
  host-mediated; PagedAttention / KVzip / LMCache-class machinery belongs to
  providers and serving stacks. ECM observes that literature only for its failure
  modes (the pin set) and its caching contract (prefix stability).
- **Re-implementing compaction.** ECM triggers and brackets the host's own
  compaction; it never generates summaries itself.
- **Extending ECL's ten performatives** or **re-declaring CRYSTALIUM's layers.**
  Anti-scope is P0 (spec §1.3).
- **A learned/optimizing policy.** The deterministic table is the deliberate
  answer to Gap G1; revisions go through ESL with the audit-log evidence.
