# Rationale: Why ECM Exists

**Version:** 0.1
**Date:** 2026-07-07

---

## The problem: a running session degrades silently, and nobody is watching

A long autonomous Eidolons chain — a TRANCE campaign, a sandbox loop, a nightly
canary — runs for hours without a human in the loop. Three measured forces make
its context economy a first-class correctness problem, not a cost footnote.

### Force 1 — Context rot is threshold-governed and starts at ~50% utilization

The window does not degrade gracefully all the way to full; it degrades *early*
and *silently* (survey findings, S/A-tier):

- Wang et al. (arXiv:2601.15300, 2026): open-model F1 collapses **45.5%** at
  **40–50% of max context** (Qwen2.5-7B, 0.55 → 0.30), cross-validated across
  five methods.
- EMNLP Findings 2025 (Du et al.): input length **alone** degrades performance
  **13.9–85%** across five models *even with perfect retrieval* and
  whitespace-only distractors.
- Chroma's long-context benchmark (18 frontier models): every model degrades as
  context grows; past ~50% of window, degradation correlates with
  distance-from-end (recency bias).
- Claude Code's own auto-compact default is **95%** of window, with 60–75% the
  recommended aggressive override range.

The gap between "degradation onset at ~50%" and "the host's emergency compaction
at 95%" is a 45-point band in which a chain silently gets worse and no mechanism
fires. **ECM's answer:** a zone ladder — GREEN < 50% / AMBER 50–75% / RED 75–90%
/ CRITICAL ≥ 90% — that opens an *advisory* zone at 50% and a *mechanical*
compact trigger at 75%, never waiting for the host's 95% floor.

### Force 2 — Lossy compaction drops exactly what our methodology is made of

Compaction is the application-layer analog of KV eviction, and eviction is lossy
in a way that is uniquely harmful to an instruction-and-identifier system:

- Chen et al., ACL 2026 (arXiv:2510.00231): under multi-instruction prompting,
  eviction bias causes **certain instructions to be completely ignored**, and
  demonstrably leaks system-prompt content. Negligible-loss claims from
  single-instruction benchmarks do not transfer.
- Our entire methodology is *instructions* (refusal tables, enforcement modes,
  trust-tier maps) and *identifiers* (paths, symbols, criteria SHAs, plan
  state) — the first things a lossy summarizer drops.

**ECM's answer, two mechanisms:** (a) a **pin set** — a declared, closed set of
elements that MUST survive every lossy operation verbatim, with post-op
verification and repair by re-injection; and (b) **externalize-before-compact** —
identifiers go to durable memory *before* the trigger, so the summary never has
to be trusted for exact recall.

### Force 3 — Autonomous operation has no human backstop

When a chain runs overnight, nobody is around to notice the orchestrator
contradicting its own earlier decisions and hit `/clear`. The decision to
compact, to hand off, or to wrap up **must be a hook-fired mechanical policy, not
a hope.** Memory that the model has to *remember* to call fails (Mem0's
harness-injected retrieval succeeds where Letta/MemGPT-class "agent remembers to
call memory tools" fails — the same failure our documentary cortex measured).

**ECM's answer:** the meter, the policy verdict, and the handoff recall are all
**hook-injected artifacts computed by a deterministic kernel** — never
capabilities the model must remember to request. Every trigger is a mechanical
gate over observable signals, in the same doctrine as ESL's right-sizing gate.
There is no LLM "is this getting full?" judgment anywhere.

---

## ECM's bet: add only the coordination grammar, reuse the substrate

ECM does **not** add a KV-cache compressor, a serving stack, or a second memory
system. The mechanization substrate already shipped in the harness campaign:
hooks exist on all five hosts, the deterministic kernel exists, memory pre-flight
exists. ECM is the missing *policy layer* on top. The net-new pieces are five
thin mechanisms and one table:

| Mechanism | Defends against | Survey anchor |
|---|---|---|
| **Meter + zone ladder** | silent rot in the 50–95% band | F1 |
| **Pin set** (survive-every-lossy-op) | instruction loss under compaction | F2 |
| **Externalize-before-compact** | identifier loss under compaction | F3 |
| **Handoff brief** (session succession) | cross-session persistence quality (Gap G2) | F7 |
| **Cache discipline** (prefix stability) | truncation halving cache hit rates | F4 |
| **Decision table P1–P7** | no-human-backstop autonomy; no cost model yet (Gap G1) | F6, F7, G1 |

Everything else — ECL's envelope format, CRYSTALIUM's persistence, the host's
compaction, EIIS's install layout — is reused unchanged and referenced by
version. That is the anti-scope clause (spec §1.3), and it is P0.

---

## Why a deterministic table, not a learned optimizer

Survey Gap G1 is blunt: **no formal cost model for cache/compact/reset exists**
in the literature (no S/A-tier work). ECM does not pretend to have one. Instead of
an optimizer trained on data we don't have, it ships a **deterministic table over
observable signals** — auditable, cheap to revise, and honest about its own
provenance. Every verdict is logged to `policy-log.jsonl` (signal snapshot + rule
fired + operation taken). That log is the evidence a future, better table will be
derived from — and any revision goes through ESL like any other spec change.

This is the same discipline as the zone boundaries being coarse (25-point bands):
a ±10% estimate cannot mis-zone by more than one band, so the policy tolerates the
estimation error it is honest about having.

---

## Why fail-open everywhere

An advisory system that blocks is worse than no system: a false positive on a
context signal would kill a healthy chain. ECM fails open at every layer —
telemetry failure degrades to `zone: unknown → continue`; memory failure degrades
to a file-floor manifest + a single warning; a missing host surface degrades to
the T0 documentary floor. The **only** hard stop is the budget ceiling's
*graceful* wrap-up, and even that emits artifacts (externalize → handoff brief)
rather than killing the session. This mirrors the harness campaign's
inject-by-default, never-block verdict.

---

## Provenance

| Claim | Source | Confidence |
|-------|--------|-----------|
| Context rot starts at ~40–50% utilization | Wang et al. arXiv:2601.15300; Du et al. EMNLP Findings 2025; Chroma benchmark | S/A (multi-source) |
| Lossy compaction drops instructions + leaks system prompts | Chen et al., ACL 2026, arXiv:2510.00231 | S |
| Harness-injected memory beats model-requested memory | Mem0 vs Letta/MemGPT; DOSSIER-HARNESS internal | A/B |
| Session lifecycle is a small closed operation set | survey F7 (convergent production patterns) | B (convergent) |
| Prefix truncation halves cache hit ratio | LMCache production finding, arXiv:2510.09665 | A |
| No formal cache/compact/reset cost model exists | survey Gap G1 | — (gap by absence) |
| Repeated-compaction fidelity is unstudied → depth cap = 2 | survey F8 / Gap G4 | — (gap by absence; conservative posture) |
