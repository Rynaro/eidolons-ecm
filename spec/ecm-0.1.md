# ECM — Eidolons Context Management, v0.1

**Status:** pre-1.0 (P1 kernel shipped in the nexus; P2/P3 pending) · **Stamp:**
`ECM_VERSION` = `0.1.0`, in-artifact `ecm_version` = `0.1` · **Sibling of:**
EIIS, ECL, ESL

The key words MUST, MUST NOT, REQUIRED, SHALL, SHOULD, SHOULD NOT, MAY are to be
interpreted as described in RFC 2119 / RFC 8174 (BCP 14).

ECM is a thin **coordination grammar** over the existing Eidolons. It is a
specification plus a standalone bash conformance checker — NOT a runtime, NOT a
roster Eidolon, NOT an install standard. The host LLM remains the runtime; a
deterministic kernel remains the executor; ECL remains the transport; CRYSTALIUM
remains the memory; the host remains the compactor.

ECM governs the **context economy of a running session**: how the session
measures its context, when it externalizes state to memory, when and how it
compacts, when it abandons the window entirely (handoff-fresh), and how all of
that happens **autonomously — mechanically, without a human present to notice
degradation and intervene.** It adds **no LLM-discretionary behavior**: every
trigger is a mechanical gate over observable signals, in the same doctrine as
ESL's right-sizing gate.

---

## §1 Scope & anti-scope

1.1 ECM **OWNS** exactly six things: (a) the **meter format + zone ladder +
thresholds** (§3.1); (b) the **closed operation set + decision table** (§4); (c)
the **default pin set + post-op verification** (§3.2); (d) the **handoff-brief
content schema** (§3.4); (e) the **externalize-before-compact obligation** — the
*when* only (§3.3); (f) the **budget ceiling + graceful wrap-up trigger** (§4,
rule P1).

1.2 ECM **DEFERS** everything else, each named BY VERSION and never re-declared:
transport → **ECL v1.0** envelopes + SHA-256 verify gate; persistence (layers,
tiers, gates, consolidation) → **CRYSTALIUM**; change lifecycle for ECM itself →
**ESL**; compaction execution → the **host** (PreCompact / `/compact` / API
compaction); install layout → **EIIS**; hook dialects + tier degradation → the
**harness kernel**.

1.3 **Anti-scope clause (P0).** A conforming ECM artifact MAY **name** context
signals and **reference** a deferred schema, performative, or memory layer BY
VERSION. It MUST NOT **re-declare** a CRYSTALIUM memory layer/tier, **extend**
ECL's ten performatives, or **re-implement** host compaction. It MUST NOT touch
serving-layer concerns (KV-cache compression, PagedAttention-class machinery,
provider internals) — ECM observes that literature only for its failure modes
(the pin set) and its caching contract (prefix stability). Re-declaration is a
contract bug. The ONLY ECM-owned vocabulary is the six items in §1.1.

1.4 ECM is **opt-in** for v0.1. A consumer with no ECM awareness remains
conformant to EIIS/ECL/ESL unchanged.

## §2 The context surface

2.1 ECM operates over an on-disk **context surface**: a directory holding the
sidecar artifacts a session produces. In a live consumer project this is
conventionally `.eidolons/.context/`. The surface holds:

| Artifact | Role | Owner schema |
|---|---|---|
| `meter.json` | deterministic context telemetry (§3.1) | ECM (`schema/meter.v1.json`) |
| `context-policy.yaml` | the decision table + limits + pins (§4) | ECM (`schema/policy.v1.json`) |
| `pins.yaml` | the default pin set + why (§3.2) — MAY be inlined in the policy's `pins:` block | ECM |
| `handoff-*.md` | a session-succession brief (§3.4) | ECM (content schema) |
| `*.envelope.json` | ECL sidecars for handoff briefs | ECL (referenced) |
| `policy-log.jsonl` | append-only audit of every verdict (§4) | ECM |
| `budget-ledger.jsonl` | shared append-only budget accounting (§4, D3) | ECM |
| `externalized-*.json` | file-floor identifier manifest when CRYSTALIUM absent (§3.3) | ECM |

2.2 Every ECM artifact is a **sidecar on disk, never in-context-only** (ECL
doctrine; P0 #3). A summary that survives compaction is worthless if the exact
identifiers it references live only in the window that just compacted.

## §3 The five mechanisms

### 3.1 Meter — deterministic context telemetry

3.1.1 A sidecar artifact `meter.json` (shape: `schema/meter.v1.json`) is
refreshed by the kernel at hook firings:

```json
{
  "ecm_version": "0.1",
  "session_id": "<host session id or kernel-derived>",
  "window_tokens": 200000,
  "used_tokens_est": 91400,
  "utilization": 0.457,
  "estimate_source": "host",
  "zone": "green",
  "tool_result_share_est": 0.31,
  "compaction_count": 0,
  "externalize_age_turns": 4,
  "budget": { "ceiling_tokens": null, "spent_tokens_est": 91400 },
  "updated_at": "2026-07-07T12:00:00Z"
}
```

3.1.2 **Estimation ladder (D1 verdict — three rungs, no fourth):** host-provided
counts where a host exposes them (statusline / hook payloads); a `bytes/4`
transcript heuristic otherwise; `unknown` when neither is available. A tokenizer
container is NEVER a rung. `estimate_source` MUST be one of `host`,
`transcript_heuristic`, `unknown`. Zone boundaries are coarse (25-point bands)
precisely so a ±10% estimate cannot mis-zone by more than one band.

3.1.3 **Zone ladder** (survey F1): `green < 0.50 ≤ amber < 0.75 ≤ red < 0.90 ≤
critical`. `zone` MUST be one of `green`, `amber`, `red`, `critical`, `unknown`.

3.1.4 Meter computation MUST be pure bash + jq, ≤ 300 ms, and MUST NOT block.
Failure degrades to `zone: unknown`, which the policy maps to `continue`
(advisory systems fail open; P0 #9).

### 3.2 Pin set — what must survive every lossy operation

3.2.1 The **default pin set** (six members) is what MUST survive every lossy
operation (compaction, handoff, clear) verbatim. Consumer projects MAY **append**
(via a `pins_extra` list), they MUST NEVER **shrink** below the default set.

| Default pin | Why |
|---|---|
| `cortex_routing_digest` | Routing dies silently without it. |
| `active_eidolon_refusal_table` | Lossy ops drop instructions first (ACL 2026 pitfall class). |
| `esl_enforcement_mode` | Advisory-vs-block posture must not flip mid-session. |
| `crystalium_trust_tier_map` | Tier confusion after compaction = quarantine bypass. |
| `active_plan_step_and_criteria_sha256` | A criteria freeze is meaningless if the SHA doesn't survive. |
| `session_budget_and_compaction_count` | The policy's own inputs must survive the operations they trigger. |

3.2.2 Mechanics: pins are re-injected via the post-compaction hook surface; a
post-op **verification probe** greps the injected artifact for pin markers and
repairs by re-injection on miss. Advisory, never blocking. Pins MUST NOT include
tool-origin (trust-tier T3) content (Gap G3 posture).

### 3.3 Externalize-before-compact — the CRYSTALIUM contract (the *when*)

3.3.1 Before any lossy operation (compact, handoff, clear), the kernel MUST
drive externalization. ECM OWNS the *when*; CRYSTALIUM OWNS the *where/how*
(layers, tiers, gates) and is REFERENCED, never re-declared:

1. `plan_checkpoint` — current plan state under the chain's `plan_id`
   (execution layer; idempotent per `(plan_id, step)`).
2. `commit` an **identifier manifest** — `path:line` anchors, symbol names,
   decision IDs, failed-approach log, open variables.
3. `ingest` the ECL envelope when a hand-off envelope exists for the current
   chain step (the canonical persist path; provenance preserved — see D5).

3.3.2 Provenance MUST carry `contains_tool_origin: true` whenever tool-origin
(T3) content was in session scope — the summary that survives compaction was
generated *from* mixed trust and must not launder it (Gap G3). The memory's own
corroboration gate guards promotion; ECM adds only the flag.

3.3.3 **Degradation:** CRYSTALIUM absent → warn once, write the identifier
manifest to `externalized-<ts>.json` as the file-only floor, continue. Memory
failures are NEVER fatal (timeout → skip; P0 #5, #9).

### 3.4 Handoff brief — session succession without a human

3.4.1 The fresh-start operation for autonomous chains produces an artifact pair:

- `handoff-<ts>.md` — a structured brief: task state; decisions made (+ rationale
  one-liners); failed approaches (so the successor doesn't repeat them); open
  variables; exact identifiers (`path:line`); next steps; budget ledger.
- `handoff-<ts>.envelope.json` — an ECL sidecar: performative `INFORM`, artifact
  type `ecm/handoff-brief@0.1`, SHA-256 integrity, `thread_id` continuity.

3.4.2 The handoff brief MUST travel as an existing ECL performative (`INFORM`)
carrying an ECM artifact type — NEVER a new performative (ECL P0: the set is
closed at ten).

3.4.3 Flow: externalize (§3.3) → compose brief → `ingest` under a reserved
`topic_key: session_handoff` → `session_end` → the successor session's memory
pre-flight recalls the latest `session_handoff` record and injects it.

3.4.4 **Composition target (D4):** `handoff_brief_target_tokens` (default 1500)
is an **advisory** composition target — the composer MUST NOT truncate (survey
F2: truncation drops exactly what a brief exists to preserve). The *hard* bound
(`handoff_digest_max_tokens`, default 200) applies only to the one-time
SessionStart-injected **digest**; the full brief is recalled on demand, not
injected. This resolves the C-4 tension into two injection classes: the
per-prompt volatile tail (≤ 200 tokens) versus the one-time handoff digest.

### 3.5 Cache discipline — prefix stability as a named invariant

Provider caches key on exact prefix match; truncation-from-front halves hit rates
(survey F4). ECM NAMES the obligations — most already hold in a well-formed nexus
project and become *conformance points* rather than new work:

- **C-1** Stable-prefix ordering: cortex digest, agent files, tool definitions
  precede volatile content; per-prompt injections (meter digest, routing
  artifact) append at the end of the prompt-local region, never mutate the prefix.
- **C-2** Byte-stable generated sections: sync idempotency + marker-bounded
  blocks are load-bearing for cache hits — a regenerated file with shuffled bytes
  is a full cache invalidation across every session in the project.
- **C-3** Never truncate-from-front. Reduction is host tool-result pruning,
  compaction, or handoff — all of which preserve the prefix.
- **C-4** Per-prompt injected artifacts ≤ ~200 tokens (bound the cache-miss cost
  of the volatile tail).

## §4 The decision table (autonomous policy)

4.1 The policy is deterministic and table-driven (`context-policy.yaml`, shape
`schema/policy.v1.json`), evaluated at hook firings. Its inputs are the meter's
observable signals only — the classification MUST NOT be an LLM "is this getting
full?" judgment. **First matching row wins.**

| # | Condition (all conjuncts) | Operation |
|---|---|---|
| P1 | `budget.ceiling` set AND `spent ≥ ceiling` | **wrap_up**: externalize → handoff brief → stop gracefully |
| P2 | `zone = critical` | **handoff_fresh** (emergency externalize first; minimal manifest allowed) |
| P3 | `zone = red` AND `compaction_count < 2` | **compact**: externalize → host compact → pins re-injected post-op |
| P4 | `zone = red` AND `compaction_count ≥ 2` | **handoff_fresh** (depth cap — survey F8/G4: no summary-of-summary beyond 2) |
| P5 | `zone = amber` AND `tool_result_share ≥ 0.40` | **prune_tool_results** (host clearing) + externalize |
| P6 | `zone = amber` | **externalize** (checkpoint now, while cheap) + continue |
| P7 | `zone = green` or `unknown` | **continue** |

4.2 The **closed operation set** is exactly `{continue, externalize,
prune_tool_results, compact, handoff_fresh, wrap_up}` (survey F7). There is no
open-ended "context strategy." Compaction execution is the host's; ECM only
triggers and brackets it.

4.3 **Compaction depth cap = 2** per session (P0 #6). Beyond two compactions, the
only permitted lossy operation is `handoff_fresh`, which resets summary depth to
zero with CRYSTALIUM as the fidelity floor.

4.4 Lateral signals are evaluated by the orchestrator, not the kernel (they
require chain context): repeat-failure ≥ 3 on one step → the failed-attempt
recovery chain with a *fresh* context, not a compacted one; an independent
subtask → subagent isolation. ECM meters subagent economics but routing already
owns the dispatch.

4.5 Every verdict MUST be appended to `policy-log.jsonl` (signal snapshot + rule
fired + operation taken) — the audit trail a future evidence-based revision of
the table needs, and the honest answer to survey Gap G1: the optimal policy
cannot be derived yet, so the current one is deterministic, auditable, and cheap
to revise through ESL.

## §5 Host enforcement ladder

5.1 INJECT is the default posture; BLOCK never. A host's effective tier is
recorded in the consumer lock file (additive field) and reported by a deep
doctor probe.

| Host | Tier | Surfaces (illustrative) | Notes |
|---|---|---|---|
| Claude Code | **T3** | SessionStart `compact` matcher → pin re-inject + handoff recall; UserPromptSubmit `additionalContext` → meter digest + policy verdict; PostToolUse → sidecar meter refresh; statusline JSON → exact telemetry | Externalization is amber-zone-eager (P5/P6) where no documented pre-compact hook exists. |
| Codex CLI | **T3** | UserPromptSubmit dual-mode inject; SessionStart inject | Policy fires at prompt boundary. |
| Copilot | **T2** | hooks (exit-0-hardened) + instructions injection | Injection posture from the harness campaign. |
| Cursor | **T2** | rules dual-write + tool-boundary hooks | No prompt-block ever. |
| OpenCode | **T1** | documentary thresholds + plugin-shim meter | — |
| any | **T0 floor** | Cortex §Context-protocol prose | Status quo, never worse. |

5.2 Host surface names in this table are illustrative and versioned to the
harness kernel, not ECM-owned. ECM references the host's compaction and hook
surfaces; it never re-declares them. When a host documents a new pre-compaction
surface, the ladder is revised through ESL.

## §6 P0 — non-negotiable for v0.1

1. **Opt-in.** Projects without ECM remain conformant unchanged (family rule).
2. **Mechanical gates only.** Every trigger is a deterministic function of
   observable signals; no LLM-discretionary context decisions.
3. **Sidecar-on-disk** for meter, policy log, handoff brief — never in-context
   only.
4. **Pin set survives every lossy operation**; post-op verify + repair; advisory.
5. **Externalize-before-compact is mandatory when CRYSTALIUM is installed**;
   file-floor + warn when absent. Never block on memory failure.
6. **Compaction depth cap = 2** per session; beyond it, handoff-fresh only.
7. **Anti-scope:** ECM never re-declares CRYSTALIUM layers/tiers, never extends
   ECL's ten performatives, never re-implements host compaction, never touches
   serving-layer concerns.
8. **Bash 3.2-compatible** kernel verbs + conformance checker; stderr discipline;
   prompt-path ≤ 300 ms.
9. **Fail-open.** Telemetry or policy failure degrades to `continue` + warning;
   the only stop is the budget ceiling's *graceful* wrap-up.
10. **Every verdict is audited** (policy log with signal snapshot) — the table is
    revisable only through ESL with that evidence.

## §7 Consumer-project surface (additive)

7.1 A consumer manifest MAY gain an optional `context:` block (schema additive;
absent = ECM off):

```yaml
context:
  enabled: true
  thresholds: { amber: 0.50, red: 0.75, critical: 0.90 }   # override down, never up past host limits
  compaction_depth_cap: 2
  budget_tokens: null            # session ceiling; null = no ceiling
  pins_extra: []                 # project pins appended to the default set, never a shrink
```

7.2 The consumer lock file records: the ECM version, the effective host tier, and
the resolved thresholds.

## §8 Conformance

8.1 `conformance/ecm-conformance.sh` is the normative checker: bash 3.2
compatible, deterministic (no LLM, no network), warn/block modes. Its input is a
**context-surface directory** (§2). Hard deps are `jq` + POSIX coreutils; the
policy YAML is parsed with a small grep/awk subset reader (no `yq`), which is
sufficient because the policy format is ECM-owned and flat by construction.

8.2 It runs six **MUST** checks plus one **SHOULD** advisory check:

1. **C1** — `meter.json` is present, valid JSON, and carries the required fields
   (`ecm_version`, `utilization`, `zone`, `estimate_source`, `compaction_count`,
   `budget`, `updated_at`).
2. **C2** — `zone` is a legal enum value AND is consistent with `utilization`
   against the thresholds, with a ±1-band tolerance (a `unknown` zone is always
   consistent — fail-open; §3.1.4).
3. **C3** — the policy declares `zones` with `amber < red < critical` AND all
   seven decision rules `P1`..`P7` are present (the first-match table).
4. **C4** — the pin set (from `pins.yaml` and/or the policy's `pins:` block)
   includes every one of the six default pins — the set is never shrunk below
   the default (§3.2.1).
5. **C5** — for a handoff brief (`handoff-*.md`, when present), a sibling ECL
   envelope MUST exist whose `performative` is in the ECL closed-ten set, whose
   `artifact.kind` is `ecm/handoff-brief@*`, and which carries a SHA-256
   `integrity` field. No handoff and no envelope → C5 produces no record (skip).
6. **C6** — `limits.compaction_depth_cap` is present and `≤ 2`, `compaction_count
   ≤ compaction_depth_cap`, AND — when a lossy op has occurred
   (`compaction_count > 0`) — at least one externalization sidecar exists **on
   disk** (`handoff-*.md`, `externalized-*.json`, or `policy-log.jsonl`): the
   sidecar-on-disk P0 (#3, #6).
7. **C7 (SHOULD — advisory, never blocks)** — when any non-`continue` operation
   has been recorded (`compaction_count > 0` or a `handoff-*.md` exists),
   `policy-log.jsonl` SHOULD be present (the audit trail; §4.5). A C7-only
   failure MUST NOT change the exit code — only the MUST checks C1–C6 block.

8.3 **Exit codes:** `0` conformant (or warnings only in `--mode warn`); `1` usage
error (bad args, missing surface directory, missing `jq`); `3` a hard violation
in `--mode block`. `2` is RESERVED. All human-readable findings go to stderr; the
`--json` machine summary goes to stdout only and is deterministic.

8.4 The ECL performative set is REFERENCED from a vendored constant in the checker
(pointing at `schemas/performative.v1.json` in `Rynaro/eidolons-ecl`). ECM does
not re-enumerate it as ECM-owned. The checker does NOT verify ECL SHA-256
integrity — that is the ECL verify gate's job (`eidolons run --verify`); C5 only
asserts the integrity FIELD is present.

## §9 Roadmap

ECM ships in phases; the nexus P1 kernel is live, and the externalization
(this repo) is P3-in-progress.

- **P0** — research ingest + this spec + `context-policy.yaml` + `pins.yaml` +
  the cortex documentary floor. **Done.**
- **P1 (kernel + Claude Code)** — `context status|policy|externalize|handoff`
  verbs; `meter.json` + `policy-log.jsonl`; Claude Code hook recipes; the
  CRYSTALIUM `topic_key: session_handoff` convention; the handoff round-trip
  canary. **Shipped in the nexus (v2.2.0).**
- **P2 (verification + more hosts)** — pin-set verification probe; deep-doctor
  context probes; the Codex adapter; OpenCode / Copilot / Cursor coverage; lock
  + schema additions; bats suites.
- **P3 (externalization + atomos)** — this externalized spec + the bash
  conformance checker (ESL-style; the repo you are reading); the T2/T1 host
  shipped blocks + the cortex §ECM prose; and **`atomos`, a committed dedicated
  context-lifecycle MCP** — a tonberry-analog and the ecosystem's fifth sibling
  MCP. `atomos` is fenced to **compose/verify execution only**: it composes the
  handoff brief and verifies pin sets / ECL envelopes as an MCP surface. It
  **never** owns meter/policy/trigger and **never** performs context injection
  (an MCP cannot manufacture a host injection channel, so the kernel-verb +
  host-hook path remains canonical for injection). That fence is a design
  constraint on `atomos`, not a condition on whether it is built.

## §10 Resolved verdicts (design record)

The two P0-era open decisions and four gap decisions were resolved by FORGE
deliberation (D1–D4 at N=3 blind traces, 3/3 structural agreement; D5–D6 standard
depth). They are recorded here as the durable rationale for §3–§5.

| ID | Verdict | Conf. |
|---|---|---|
| D1 (estimation) | **3-rung estimation ladder**: host telemetry → transcript `bytes/4` → `unknown`→`continue`. No tokenizer container, ever. `bytes/4` underestimates on code — it errs *late*, so the RED boundary compensates. | 86% |
| D2 (executor) | **Kernel + hooks is the canonical injection path** (an MCP cannot manufacture a host injection channel), **and `atomos` is a committed P3 build track**: a dedicated context-lifecycle MCP (tonberry-analog; the fifth sibling MCP) scoped to **compose/verify execution only** — it composes the handoff brief and verifies pin sets / ECL envelopes as an MCP surface, and never owns meter/policy/trigger or performs context injection. The scope fence is a design constraint on `atomos`, not a kill switch. | 90% |
| D3 (subagents) | **Own meter per subagent session; one shared append-only `budget-ledger.jsonl`**; the ceiling is evaluated orchestrator-only. Subagent `handoff_fresh`/`wrap_up` verdicts remap to finish-and-return (subagents cannot spawn successors). | 85% |
| D4 (brief size) | **1,500 tokens is an advisory composition target — the composer never truncates.** The hard bound applies only to the injected digest (≤ 200); the full brief is recalled on demand, not injected. | 86% |
| D5 (persist path) | **`ingest` of the ECL envelope is the canonical persist path** (no separate `commit` branch; the file floor is the only fallback). `contains_tool_origin` survives both paths but only `ingest` *enforces* it. The P1 canary MUST cover the quarantine-vs-recall interaction. | 81% |
| D6 (host threshold) | **The harness writes the host auto-compact threshold to the RED boundary** via a don't-clobber jq-merge, recorded in the lock file. Any host env-var override stays user-side, never written by ECM. | 80% |

## §11 Versioning

11.1 ECM versions at the document level (SemVer). The `ECM_VERSION` stamp
declares the full patch version; the in-artifact `ecm_version` field declares
`MAJOR.MINOR`. A consumer reads the stamp to decide whether ECM grammar is
active, mirroring `EIIS_VERSION` / `ECL_VERSION` / `ESL_VERSION`.

11.2 A version bump of a **referenced** schema (an ECL envelope, a CRYSTALIUM
layer shape, a host compaction surface) is a `[REVERSAL-CONDITION]`, not a silent
follow: ECM MUST re-version its references deliberately rather than track an
upstream change implicitly.

11.3 The decision table (§4) is revisable only through ESL, with the
`policy-log.jsonl` evidence trail (§4.5) as the justification. A table revision
is a normative change and takes a new `spec/ecm-X.Y.md` file.
