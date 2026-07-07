#!/usr/bin/env bash
# ECM conformance checker.
#
# Usage:
#   bash ecm-conformance.sh <context-surface-dir> [options]
#
# <context-surface-dir> is a directory holding the ECM sidecar artifacts a
# session produces: meter.json, context-policy.yaml (or policy.yaml), pins.yaml
# (or a pins: block in the policy), and — when a session succession has happened
# — handoff-*.md + its *.envelope.json, plus policy-log.jsonl. In a live
# consumer project this is conventionally .eidolons/.context/.
#
# Options:
#   --mode warn     Report findings; exit 0 even on violations (default).
#   --mode block    Exit 3 on any hard (MUST) violation.
#   --json          Emit a machine-readable JSON summary on stdout.
#   -h, --help      Print this help and exit 0.
#   --version       Print the checker version and exit 0.
#
# Exit codes (ECM v0.1 §8.3):
#   0  Conformant, or warnings-only under --mode warn.
#   1  Usage error (bad args, missing surface dir, missing jq).
#   3  Hard (MUST) violation under --mode block.
#   (2 is RESERVED.)
#
# All human-readable findings go to stderr. The --json summary is the ONLY thing
# written to stdout, and is deterministic (sorted, no timestamps).
#
# Bash 3.2 compatible. No LLM, no network. Hard deps: jq, POSIX coreutils
# (find, sort, sed, grep, awk, basename). The policy YAML is parsed with a small
# grep/awk subset reader — no yq — because the policy format is ECM-owned and
# flat by construction.

set -u
# We deliberately do not `set -e`; we collect every finding before deciding.

ECM_CHECKER_VERSION="0.1.0"

# The closed ECL v1.0 ten-performative set, vendored as a constant. This is a
# REFERENCE to ECL, NOT an ECM-owned enumeration: see schemas/performative.v1.json
# in Rynaro/eidolons-ecl (ECL v1.0 §2). ECM does not extend or redefine it.
ECM_ECL_PERFORMATIVES="REQUEST INFORM PROPOSE CRITIQUE DECIDE DELEGATE ACKNOWLEDGE ESCALATE RESUME REFUSE"

# The six default pins (ECM spec §3.2.1). Consumers may APPEND, never shrink.
ECM_DEFAULT_PINS="cortex_routing_digest active_eidolon_refusal_table esl_enforcement_mode crystalium_trust_tier_map active_plan_step_and_criteria_sha256 session_budget_and_compaction_count"

# -- option parsing --------------------------------------------------------- #

TARGET=""
MODE="warn"
OUTPUT="human"

print_help() {
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
}

usage_err() {
  # usage_err <message>
  echo "$1" >&2
  echo "Usage: bash $(basename "$0") <context-surface-dir> [--mode warn|block] [--json]" >&2
  exit 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --mode)        [ $# -ge 2 ] || usage_err "Missing value for --mode"; MODE="$2"; shift 2 ;;
    --mode=*)      MODE="${1#--mode=}"; shift ;;
    --json)        OUTPUT="json"; shift ;;
    -h|--help)     print_help; exit 0 ;;
    --version)     echo "$ECM_CHECKER_VERSION"; exit 0 ;;
    --)            shift; break ;;
    -*)            usage_err "Unknown option: $1" ;;
    *)
      if [ -z "$TARGET" ]; then
        TARGET="$1"
      else
        usage_err "Unexpected extra argument: $1"
      fi
      shift
      ;;
  esac
done

case "$MODE" in
  warn|block) : ;;
  *)          usage_err "Invalid --mode: $MODE (expected warn or block)" ;;
esac

if [ -z "$TARGET" ]; then
  usage_err "Missing <context-surface-dir>."
fi

if [ ! -d "$TARGET" ]; then
  usage_err "Context-surface directory not found: $TARGET"
fi

if ! command -v jq >/dev/null 2>&1; then
  usage_err "Required dependency not found: jq"
fi

# Normalise to an absolute path.
TARGET_ABS="$(cd "$TARGET" && pwd)"
METER_JSON="$TARGET_ABS/meter.json"

# Policy file: prefer context-policy.yaml, fall back to policy.yaml.
POLICY_FILE=""
if [ -f "$TARGET_ABS/context-policy.yaml" ]; then
  POLICY_FILE="$TARGET_ABS/context-policy.yaml"
elif [ -f "$TARGET_ABS/policy.yaml" ]; then
  POLICY_FILE="$TARGET_ABS/policy.yaml"
fi
PINS_FILE="$TARGET_ABS/pins.yaml"

# -- result accumulator ----------------------------------------------------- #

# Parallel arrays (bash 3.2 has no associative arrays); append-only.
N_RESULTS=0
RIDS=()
RLEVELS=()   # MUST | SHOULD
RSTATUSES=() # ok | fail
RNAMES=()
RREASONS=()

ecm_record() {
  # ecm_record <id> <level> <status> <name> <reason?>
  RIDS[$N_RESULTS]="$1"
  RLEVELS[$N_RESULTS]="$2"
  RSTATUSES[$N_RESULTS]="$3"
  RNAMES[$N_RESULTS]="$4"
  RREASONS[$N_RESULTS]="${5:-}"
  N_RESULTS=$((N_RESULTS + 1))
}

# -- helpers ---------------------------------------------------------------- #

jget() {
  # jget <jq-filter> <file>  -> raw value or empty string
  jq -r "$1 // empty" "$2" 2>/dev/null
}

# yaml_scalar <key> <file> -> the scalar value of the FIRST `<indent>key: value`
# line, trimmed. Matches a leading-whitespace + key + colon so that a value
# reference like `zone: amber` (key `zone`, not `amber`) does NOT match a probe
# for `amber:`. Returns empty string if absent.
yaml_scalar() {
  key="$1"; file="$2"
  [ -f "$file" ] || { printf ''; return 0; }
  grep -E "^[[:space:]]*${key}:[[:space:]]*[^[:space:]]" "$file" 2>/dev/null \
    | head -1 \
    | sed -E "s/^[[:space:]]*${key}:[[:space:]]*//; s/[[:space:]]*(#.*)?$//"
}

# rule_present <n> <file> -> 0 if a rule id `P<n>` is declared, else 1. Anchors on
# `id: P<n>` with a non-digit boundary so P1 does not match P10.
rule_present() {
  n="$1"; file="$2"
  [ -f "$file" ] || return 1
  grep -Eq "id:[[:space:]]*P${n}([^0-9]|$)" "$file" 2>/dev/null
}

# pin_present <id> -> 0 if the pin id token appears (on a NON-comment line) in
# pins.yaml or the policy file (either the `pins:` block or elsewhere), else 1.
# Comment lines (optional-whitespace then `#`) are stripped first so a pin id
# merely NAMED in a comment does not satisfy the check.
pin_present() {
  id="$1"
  if [ -f "$PINS_FILE" ] && grep -v '^[[:space:]]*#' "$PINS_FILE" 2>/dev/null | grep -Fq "$id"; then
    return 0
  fi
  if [ -n "$POLICY_FILE" ] && grep -v '^[[:space:]]*#' "$POLICY_FILE" 2>/dev/null | grep -Fq "$id"; then
    return 0
  fi
  return 1
}

# zone_band <zone-string> -> 0=green 1=amber 2=red 3=critical -1=unknown/other
zone_band() {
  case "$1" in
    green)    echo 0 ;;
    amber)    echo 1 ;;
    red)      echo 2 ;;
    critical) echo 3 ;;
    *)        echo -1 ;;
  esac
}

# -- Check 1: meter.json valid JSON + required fields present ---------------- #

METER_OK=0
M_UTIL=""
M_ZONE=""
M_CCOUNT=""

if [ ! -f "$METER_JSON" ]; then
  ecm_record "C1" "MUST" "fail" "meter_present" "no meter.json in the context surface"
elif ! jq empty "$METER_JSON" >/dev/null 2>&1; then
  ecm_record "C1" "MUST" "fail" "meter_valid_json" "jq parse failed"
else
  # Required fields per spec §3.1 / schema/meter.v1.json.
  MISSING=""
  for fld in ecm_version utilization zone estimate_source compaction_count updated_at; do
    v="$(jq -r "if has(\"$fld\") then \"present\" else \"\" end" "$METER_JSON" 2>/dev/null)"
    [ "$v" = "present" ] || MISSING="${MISSING}${fld} "
  done
  # budget must be an object carrying ceiling_tokens + spent_tokens_est.
  BUDGET_OK="$(jq -r 'if (.budget | type) == "object" and (.budget | has("ceiling_tokens")) and (.budget | has("spent_tokens_est")) then "1" else "0" end' "$METER_JSON" 2>/dev/null)"
  [ "$BUDGET_OK" = "1" ] || MISSING="${MISSING}budget "
  if [ -n "$MISSING" ]; then
    ecm_record "C1" "MUST" "fail" "meter_required_fields" "missing/invalid: ${MISSING% }"
  else
    ecm_record "C1" "MUST" "ok" "meter_required_fields" ""
    METER_OK=1
    M_UTIL="$(jget '.utilization' "$METER_JSON")"
    M_ZONE="$(jget '.zone' "$METER_JSON")"
    M_CCOUNT="$(jq -r 'if (.compaction_count | type) == "number" then .compaction_count else "" end' "$METER_JSON" 2>/dev/null)"
  fi
fi
[ -n "$M_CCOUNT" ] || M_CCOUNT=0

# -- Check 2: zone enum legal AND consistent with utilization (±1 band) ------ #

if [ "$METER_OK" -eq 1 ]; then
  # Legal enum?
  case "$M_ZONE" in
    green|amber|red|critical|unknown) ZONE_LEGAL=1 ;;
    *)                                ZONE_LEGAL=0 ;;
  esac
  if [ "$ZONE_LEGAL" -eq 0 ]; then
    ecm_record "C2" "MUST" "fail" "zone_enum_and_consistency" "illegal zone: '${M_ZONE}'"
  elif [ "$M_ZONE" = "unknown" ]; then
    # unknown maps to continue (fail-open); no consistency requirement.
    ecm_record "C2" "MUST" "ok" "zone_enum_and_consistency" "zone=unknown (fail-open)"
  else
    # Thresholds: read from policy zones if present, else defaults 0.50/0.75/0.90.
    THR_A="$(yaml_scalar amber "$POLICY_FILE")"; [ -n "$THR_A" ] || THR_A="0.50"
    THR_R="$(yaml_scalar red "$POLICY_FILE")";   [ -n "$THR_R" ] || THR_R="0.75"
    THR_C="$(yaml_scalar critical "$POLICY_FILE")"; [ -n "$THR_C" ] || THR_C="0.90"
    DECLARED_BAND="$(zone_band "$M_ZONE")"
    # Expected band from utilization; -9 signals a non-numeric utilization.
    EXPECTED_BAND="$(awk -v u="$M_UTIL" -v a="$THR_A" -v r="$THR_R" -v c="$THR_C" 'BEGIN{
      if (u+0 != u && u != 0) { print -9; exit }
      if (u == "")            { print -9; exit }
      if (u < a)      print 0;
      else if (u < r) print 1;
      else if (u < c) print 2;
      else            print 3;
    }' 2>/dev/null)"
    if [ "$EXPECTED_BAND" = "-9" ] || [ -z "$EXPECTED_BAND" ]; then
      ecm_record "C2" "MUST" "fail" "zone_enum_and_consistency" "utilization '${M_UTIL}' is not numeric"
    else
      DIFF=$((DECLARED_BAND - EXPECTED_BAND))
      [ "$DIFF" -lt 0 ] && DIFF=$((-DIFF))
      if [ "$DIFF" -le 1 ]; then
        ecm_record "C2" "MUST" "ok" "zone_enum_and_consistency" ""
      else
        ecm_record "C2" "MUST" "fail" "zone_enum_and_consistency" \
          "zone='${M_ZONE}' (band $DECLARED_BAND) inconsistent with utilization ${M_UTIL} (expected band $EXPECTED_BAND) beyond ±1"
      fi
    fi
  fi
fi

# -- Check 3: policy zones amber<red<critical AND rules P1..P7 present ------- #

if [ -z "$POLICY_FILE" ]; then
  ecm_record "C3" "MUST" "fail" "policy_zones_and_rules" "no context-policy.yaml / policy.yaml in the surface"
else
  P_A="$(yaml_scalar amber "$POLICY_FILE")"
  P_R="$(yaml_scalar red "$POLICY_FILE")"
  P_C="$(yaml_scalar critical "$POLICY_FILE")"
  ZONES_OK=0
  if [ -n "$P_A" ] && [ -n "$P_R" ] && [ -n "$P_C" ]; then
    ZONES_OK="$(awk -v a="$P_A" -v r="$P_R" -v c="$P_C" 'BEGIN{ if (a+0<r+0 && r+0<c+0) print 1; else print 0 }' 2>/dev/null)"
  fi
  MISSING_RULES=""
  n=1
  while [ "$n" -le 7 ]; do
    rule_present "$n" "$POLICY_FILE" || MISSING_RULES="${MISSING_RULES}P${n} "
    n=$((n + 1))
  done
  if [ "$ZONES_OK" != "1" ]; then
    ecm_record "C3" "MUST" "fail" "policy_zones_and_rules" "zones must satisfy amber<red<critical (got amber='${P_A}' red='${P_R}' critical='${P_C}')"
  elif [ -n "$MISSING_RULES" ]; then
    ecm_record "C3" "MUST" "fail" "policy_zones_and_rules" "decision rules missing: ${MISSING_RULES% }"
  else
    ecm_record "C3" "MUST" "ok" "policy_zones_and_rules" ""
  fi
fi

# -- Check 4: default pin set present (never shrunk) ------------------------- #

if [ ! -f "$PINS_FILE" ] && [ -z "$POLICY_FILE" ]; then
  ecm_record "C4" "MUST" "fail" "default_pins_present" "no pins.yaml and no policy file to read pins from"
else
  MISSING_PINS=""
  for pin in $ECM_DEFAULT_PINS; do
    pin_present "$pin" || MISSING_PINS="${MISSING_PINS}${pin} "
  done
  if [ -n "$MISSING_PINS" ]; then
    ecm_record "C4" "MUST" "fail" "default_pins_present" "default pin set shrunk; missing: ${MISSING_PINS% }"
  else
    ecm_record "C4" "MUST" "ok" "default_pins_present" ""
  fi
fi

# -- Collect handoff briefs + envelope sidecars ----------------------------- #

HANDOFFS=()
while IFS= read -r f; do
  [ -n "$f" ] && HANDOFFS[${#HANDOFFS[@]}]="$f"
done < <(find "$TARGET_ABS" -maxdepth 1 -type f -name 'handoff-*.md' | LC_ALL=C sort)

ENVELOPES=()
while IFS= read -r f; do
  [ -n "$f" ] && ENVELOPES[${#ENVELOPES[@]}]="$f"
done < <(find "$TARGET_ABS" -maxdepth 1 -type f -name '*.envelope.json' | LC_ALL=C sort)

# -- Check 5: handoff brief carries a conformant ECL envelope --------------- #
#
# Only records when a handoff-*.md OR an *.envelope.json is present. A handoff
# brief with NO envelope sidecar at all is a C5 fail. Each envelope must be
# well-formed, its performative in the closed-10 set; a handoff-brief envelope
# (artifact.kind == ecm/handoff-brief@*) must also carry a SHA-256 integrity
# field. No handoff and no envelope -> no C5 record (skip).

if [ "${#HANDOFFS[@]}" -gt 0 ] && [ "${#ENVELOPES[@]}" -eq 0 ]; then
  ecm_record "C5" "MUST" "fail" "handoff_envelope" "handoff brief present but no *.envelope.json sidecar"
fi

ei=0
while [ "$ei" -lt "${#ENVELOPES[@]}" ]; do
  envf="${ENVELOPES[$ei]}"
  base="$(basename "$envf")"
  if ! jq empty "$envf" >/dev/null 2>&1; then
    ecm_record "C5" "MUST" "fail" "handoff_envelope" "$base: jq parse failed"
  else
    perf="$(jget '.performative' "$envf")"
    kind="$(jget '.artifact.kind' "$envf")"
    found=0
    for p in $ECM_ECL_PERFORMATIVES; do
      if [ "$perf" = "$p" ]; then found=1; break; fi
    done
    if [ "$found" -ne 1 ]; then
      ecm_record "C5" "MUST" "fail" "handoff_envelope" "$base: performative '$perf' not in ECL closed-10 set"
    else
      case "$kind" in
        ecm/handoff-brief@*)
          # A handoff-brief envelope must carry a SHA-256 integrity field.
          imethod="$(jget '.integrity.method' "$envf")"
          ivalue="$(jget '.integrity.value' "$envf")"
          if [ "$imethod" != "sha256" ]; then
            ecm_record "C5" "MUST" "fail" "handoff_envelope" "$base: integrity.method must be sha256 (got '${imethod:-unset}')"
          elif [ -z "$ivalue" ]; then
            ecm_record "C5" "MUST" "fail" "handoff_envelope" "$base: integrity.value absent"
          else
            ecm_record "C5" "MUST" "ok" "handoff_envelope" "$base (ecm/handoff-brief)"
          fi ;;
        *)
          # A non-handoff envelope in the surface: performative-in-set is enough.
          ecm_record "C5" "MUST" "ok" "handoff_envelope" "$base"
          ;;
      esac
    fi
  fi
  ei=$((ei + 1))
done

# -- Check 6: depth cap <= 2, within-cap, and sidecar-on-disk --------------- #

C6_ISSUES=""
if [ -z "$POLICY_FILE" ]; then
  C6_ISSUES="no policy file to read compaction_depth_cap "
else
  CAP="$(yaml_scalar compaction_depth_cap "$POLICY_FILE")"
  if [ -z "$CAP" ]; then
    C6_ISSUES="${C6_ISSUES}compaction_depth_cap absent "
  elif ! printf '%s' "$CAP" | grep -Eq '^[0-9]+$'; then
    C6_ISSUES="${C6_ISSUES}compaction_depth_cap '${CAP}' not an integer "
  elif [ "$CAP" -gt 2 ]; then
    C6_ISSUES="${C6_ISSUES}compaction_depth_cap ${CAP} > 2 "
  else
    # Runtime depth must not exceed the cap.
    if printf '%s' "$M_CCOUNT" | grep -Eq '^[0-9]+$' && [ "$M_CCOUNT" -gt "$CAP" ]; then
      C6_ISSUES="${C6_ISSUES}compaction_count ${M_CCOUNT} exceeds cap ${CAP} "
    fi
  fi
fi

# Sidecar-on-disk: if a lossy op has occurred (compaction_count > 0), at least
# one externalization sidecar must exist on disk.
if printf '%s' "$M_CCOUNT" | grep -Eq '^[0-9]+$' && [ "$M_CCOUNT" -gt 0 ]; then
  SIDECAR_FOUND=0
  if [ "${#HANDOFFS[@]}" -gt 0 ]; then SIDECAR_FOUND=1; fi
  if [ "$SIDECAR_FOUND" -eq 0 ] && [ -f "$TARGET_ABS/policy-log.jsonl" ]; then SIDECAR_FOUND=1; fi
  if [ "$SIDECAR_FOUND" -eq 0 ]; then
    if find "$TARGET_ABS" -maxdepth 1 -type f -name 'externalized-*.json' | grep -q .; then SIDECAR_FOUND=1; fi
  fi
  if [ "$SIDECAR_FOUND" -eq 0 ]; then
    C6_ISSUES="${C6_ISSUES}compaction_count>0 but no externalization sidecar on disk (handoff-*.md / externalized-*.json / policy-log.jsonl) "
  fi
fi

if [ -n "$C6_ISSUES" ]; then
  ecm_record "C6" "MUST" "fail" "depth_cap_and_sidecar" "${C6_ISSUES% }"
else
  ecm_record "C6" "MUST" "ok" "depth_cap_and_sidecar" ""
fi

# -- Check 7: policy-log present when a non-continue op was recorded (SHOULD) - #
#
# Advisory. If a lossy/non-continue operation has demonstrably happened
# (compaction_count > 0 OR a handoff brief exists), policy-log.jsonl SHOULD be
# present as the audit trail (§4.5). A C7-only fail NEVER changes the exit code.

NONCONTINUE=0
if printf '%s' "$M_CCOUNT" | grep -Eq '^[0-9]+$' && [ "$M_CCOUNT" -gt 0 ]; then NONCONTINUE=1; fi
if [ "${#HANDOFFS[@]}" -gt 0 ]; then NONCONTINUE=1; fi
if [ "$NONCONTINUE" -eq 1 ]; then
  if [ -f "$TARGET_ABS/policy-log.jsonl" ]; then
    ecm_record "C7" "SHOULD" "ok" "policy_log_present" ""
  else
    ecm_record "C7" "SHOULD" "fail" "policy_log_present" \
      "a non-continue operation was recorded but policy-log.jsonl is absent (advisory)"
  fi
fi

# -- summarise -------------------------------------------------------------- #

# HAS_FAIL reflects any fail (used only for the human "warnings present" line).
# BLOCKING_FAIL is the exit-code lever: ONLY MUST-level fails can block. A
# SHOULD-level fail (C7 — advisory) never changes the exit code.
HAS_FAIL=0
BLOCKING_FAIL=0
ri=0
while [ "$ri" -lt "$N_RESULTS" ]; do
  if [ "${RSTATUSES[$ri]}" = "fail" ]; then
    HAS_FAIL=1
    if [ "${RLEVELS[$ri]}" = "MUST" ]; then BLOCKING_FAIL=1; fi
  fi
  ri=$((ri + 1))
done

EXIT_CODE=0
if [ "$BLOCKING_FAIL" -eq 1 ] && [ "$MODE" = "block" ]; then
  EXIT_CODE=3
fi

# -- emit ------------------------------------------------------------------- #

# Human findings -> stderr (deterministic order: the order checks were run).
{
  echo "ECM conformance check"
  echo "Target: $TARGET_ABS"
  echo "Mode:   $MODE"
  echo "----"
  ri=0
  while [ "$ri" -lt "$N_RESULTS" ]; do
    st="${RSTATUSES[$ri]}"
    case "$st" in
      ok)   tag="[OK]  " ;;
      fail) tag="[FAIL]" ;;
      *)    tag="[?]   " ;;
    esac
    line="${tag} ${RIDS[$ri]} ${RLEVELS[$ri]} ${RNAMES[$ri]}"
    if [ -n "${RREASONS[$ri]}" ]; then line="${line} (${RREASONS[$ri]})"; fi
    echo "$line"
    ri=$((ri + 1))
  done
  echo "----"
  case "$EXIT_CODE" in
    0) if [ "$HAS_FAIL" -eq 1 ]; then
         echo "Result: WARN — violations present, exit 0 (--mode warn)"
       else
         echo "Result: OK (exit 0)"
       fi ;;
    3) echo "Result: BLOCK — hard violation (exit 3)" ;;
  esac
} >&2

# Minimal deterministic JSON escaper.
json_escape() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/	/\\t/g'
}

if [ "$OUTPUT" = "json" ]; then
  printf '{'
  printf '"target_basename":"%s",' "$(json_escape "$(basename "$TARGET_ABS")")"
  printf '"mode":"%s",' "$(json_escape "$MODE")"
  printf '"results":['
  ri=0
  first=1
  while [ "$ri" -lt "$N_RESULTS" ]; do
    if [ "$first" -eq 0 ]; then printf ','; fi
    first=0
    printf '{"id":"%s","level":"%s","status":"%s","name":"%s"' \
      "$(json_escape "${RIDS[$ri]}")" "$(json_escape "${RLEVELS[$ri]}")" \
      "$(json_escape "${RSTATUSES[$ri]}")" "$(json_escape "${RNAMES[$ri]}")"
    if [ -n "${RREASONS[$ri]}" ]; then
      printf ',"reason":"%s"' "$(json_escape "${RREASONS[$ri]}")"
    fi
    printf '}'
    ri=$((ri + 1))
  done
  printf '],"exit_code":%d}\n' "$EXIT_CODE"
fi

exit "$EXIT_CODE"
