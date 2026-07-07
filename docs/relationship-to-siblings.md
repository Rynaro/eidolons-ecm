# Relationship to EIIS / ECL / ESL / CRYSTALIUM

**Version:** 0.1
**Date:** 2026-07-07

---

## The four sibling contracts composed

ECM (Eidolons Context Management) is the fourth **contract repo** — a peer of
**EIIS** (Eidolons Install Interface Specification), **ECL** (Eidolons
Communication Layer), and **ESL** (Eidolons Spec Lifecycle). All four define
agreements, not implementations. They compose by reference; they do not overlap.

```
EIIS  (Rynaro/eidolons-eiis)  — the install contract.
ECL   (Rynaro/eidolons-ecl)   — the wire-format contract.
ESL   (Rynaro/eidolons-esl)   — the spec-lifecycle contract.
ECM   (Rynaro/eidolons-ecm)   — the context-lifecycle contract.
```

CRYSTALIUM is **not** a sibling contract — it is the memory *implementation* ECM
defers persistence to, named and referenced by version, never re-declared.

---

## Layer separation

| Layer | What it specifies | Audience |
|---|---|---|
| **EIIS** | Install: repo layout, `install.sh` flag contract, manifest schema, host wiring | Eidolon authors; nexus CLI |
| **ECL** | Runtime hand-off: envelope structure, closed 10-performative set, SHA-256 verify gate, trace lineage | Host LLM; inter-Eidolon dispatch |
| **ESL** | Spec lifecycle: status vocabulary + transitions, right-sizing gate, maker/checker rule, drift-check | Spec authors; change-workflow teams |
| **ECM** | Context lifecycle: meter + zone ladder, decision table, pin set, externalize-before-compact, handoff brief, budget ceiling | Session-runtime infrastructure; harness authors |

**EIIS knows nothing about the context economy. ECL knows nothing about
zones. ESL knows nothing about compaction triggers.** ECM knows nothing about
memory layers, wire integrity, install layout, or how the host compacts — it only
references them. The boundary is intentional: each contract evolves at its own
cadence without forcing changes through all four review audiences.

---

## OWNS / DEFERS — the anti-scope contract (load-bearing)

This is the clause that keeps ECM thin. It is P0 (spec §1.3).

> A conforming ECM artifact MAY **name** context signals and **reference** a
> deferred schema, performative, or memory layer **by version**. It MUST NEVER
> **re-declare** a memory layer/tier, **extend** ECL's ten performatives, or
> **re-implement** host compaction. Re-declaration is a contract bug.

| ECM OWNS | ECM DEFERS (referenced by version, never re-declared) |
|---|---|
| Meter format + zone ladder + thresholds (`meter.json`, `schema/meter.v1.json`) | **Transport → ECL v1.0** envelopes + SHA-256 verify gate |
| Closed operation set + decision table P1–P7 (`context-policy.yaml`, `schema/policy.v1.json`) | **Persistence → CRYSTALIUM** layers/tiers/gates/consolidation |
| Default pin set + post-op verification | **Change lifecycle for ECM itself → ESL** |
| Handoff-brief content schema (the *what*) | **Compaction execution → the host** (PreCompact / `/compact` / API compaction) |
| Externalize-before-compact obligation (the *when*) | **Install layout → EIIS** |
| Budget ceiling + graceful wrap-up trigger | **Hook dialects + tier degradation → the harness kernel** |

The ONLY ECM-owned vocabulary is the six items in the left column. Everything
else is borrowed by reference. Three concrete anti-scope fences:

1. **CRYSTALIUM.** ECM names *when* to externalize (before any lossy op) and
   *what* the identifier manifest carries. It NEVER names a memory layer's
   internal shape, a tier's promotion gate, or a consolidation policy — those are
   CRYSTALIUM's. ECM calls `plan_checkpoint` / `commit` / `ingest` / `session_end`
   by name and defers their semantics.
2. **ECL.** The handoff brief travels as the existing `INFORM` performative with
   an ECM artifact type (`ecm/handoff-brief@0.1`). ECM NEVER adds an eleventh
   performative — the set is closed at ten (ECL P0). The conformance checker
   vendors the closed-10 set as a read-only REFERENCE constant.
3. **The host.** ECM *triggers and brackets* the host's own compaction; it NEVER
   generates a summary itself. Compaction execution stays behind the host's
   surface (PreCompact / `/compact` / API compaction).

---

## How the four compose at runtime

1. **A session opens.** ECM's meter (`meter.json`) is refreshed by the kernel at
   hook firings; the decision table (`context-policy.yaml`) is evaluated on the
   meter's observable signals; a `continue` verdict is the common case.
2. **Utilization crosses a zone boundary.** The table fires an operation from the
   closed set. At `red` (P3), ECM externalizes to CRYSTALIUM and then triggers
   the host's compaction; the pin set is re-injected post-op and verified.
3. **Externalization rides CRYSTALIUM.** `plan_checkpoint` for execution state,
   an identifier `commit`, and `ingest` of the current ECL envelope — all
   CRYSTALIUM primitives, referenced not re-declared. `contains_tool_origin`
   provenance travels so a mixed-trust summary is never laundered (Gap G3).
4. **A handoff-fresh (P2/P4) composes a brief.** The brief (`handoff-*.md`) is
   wrapped in an **ECL `INFORM` envelope** (`ecm/handoff-brief@0.1`, SHA-256
   integrity), ingested under a reserved `topic_key: session_handoff`, and
   `session_end` fires. The successor session's memory pre-flight recalls and
   injects it — session succession without a human.
5. **The table itself is a change.** Any revision to the decision table (§4) or
   the thresholds is an **ESL** change — right-sized, verified maker≠checker,
   drift-checked, archived — justified by the `policy-log.jsonl` audit trail.

---

## Versioning & compatibility

Each contract versions independently via SemVer. A breaking change in one does
NOT require a bump in the others.

| EIIS | ECL | ESL | ECM | Status |
|---|---|---|---|---|
| 1.x | 1.0+ | 1.x | 0.1 | ECM P1 kernel shipped in the nexus; opt-in. Projects without a `context:` block are unchanged. |

**Reversal conditions** (a sibling change may force an ECM re-version):

- If **ECL** changes the envelope structure or the performative set, ECM's
  handoff-brief envelope mapping (§3.4) and the checker's vendored constant may
  need a version bump.
- If **CRYSTALIUM** changes the shape of the execution/episodic/semantic
  surfaces ECM calls (`plan_checkpoint` / `commit` / `ingest` / `session_end`),
  ECM's externalize contract (§3.3) references need a deliberate re-version.
- If a **host** documents a new pre-compaction surface, the enforcement ladder
  (§5) is revised through ESL.

Silent implicit follow is forbidden: ECM MUST re-version its references
deliberately (spec §11.2).

---

## atomos — the compose/verify executor MCP (committed P3)

`atomos` is a **committed P3 build track**: a dedicated context-lifecycle MCP
(tonberry-analog) and the ecosystem's **fifth sibling MCP**, alongside the
existing MCP surfaces. It is a GO.

Its scope is fenced — this is a design constraint on `atomos`, carried from the
design record, not a condition on whether it ships:

- **atomos OWNS (as an MCP surface): compose/verify execution only.** It
  *composes* the handoff brief and *verifies* pin sets / ECL envelopes — the
  mechanical compose-and-check work, exposed as MCP tools.
- **atomos does NOT own meter / policy / trigger.** The meter, the decision
  table, and the operation triggers stay in the deterministic kernel; `atomos`
  is an executor of compose/verify steps, never the policy brain.
- **atomos does NOT do context injection.** Injection is host-side: an MCP
  cannot manufacture a host injection channel a host does not expose. The
  kernel-verb + host-hook path therefore remains **canonical** for injection,
  with `atomos` a compose/verify executor beside it — not a replacement for it.

In sibling terms: ECM (the contract) still OWNS meter/zones/decision-table/pins/
handoff-content-schema/budget; `atomos` is an *implementation* surface for the
compose/verify slices of that contract, exactly as CRYSTALIUM is the
implementation surface for persistence. ECM references `atomos` by name; it does
not re-declare the kernel's policy inside it.

---

## Why a fourth contract, not a nexus subsystem

ECM is a **sibling contract repo**, not a roster Eidolon or a nexus subsystem,
because:

- It defines a **contract** (how a session's context economy is measured and
  operated), not a runtime tool. The host LLM is the runtime; the deterministic
  kernel is the executor.
- Its concern is **orthogonal** to the other three: EIIS = "where files go";
  ECL = "how agents talk"; ESL = "how specs flow through states"; ECM = "how a
  session stays small, cheap, and coherent over time."
- Its audience is **session-runtime infrastructure** — harness and hook authors,
  not Eidolon authors (EIIS) or dispatch tooling (ECL) or spec-workflow teams
  (ESL).
- Like its siblings, it is made "aware" via **CLAUDE.md prose + EIDOLONS.md
  cortex pointer + a root `ECM_VERSION` stamp**, not via roster installation. It
  triggers no EIIS conformance check.

---

## Provenance

| Claim | Source | Confidence |
|-------|--------|-----------|
| EIIS/ECL/ESL sibling-repo shape + composition works | live nexus codebase + the three sibling repos | H (direct) |
| ECM P1 kernel shipped in the nexus (`context-policy.yaml` + `pins.yaml`) | nexus v2.2.0 roster | H (direct) |
| Handoff brief rides ECL `INFORM` (closed 10, no extension) | ECL v1.0 §2 + ECM spec §3.4 | H (spec reference) |
| Externalization rides CRYSTALIUM primitives by reference | CRYSTALIUM surface + ECM spec §3.3 | H (spec + code) |
| Independent evolution of four contracts is feasible | the three-sibling precedent (ESL `docs/relationship-to-ecl-eiis.md`) | M (design analysis) |
