#!/usr/bin/env bash

# Agent-first JSON formatting, RunReport envelope, and safety guardrails for awsvm

__awsvm_json_escape() {
  local str="${1:-}"
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$str" | jq -Rs .
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))' <<<"$str"
  else
    str="${str//\\/\\\\}"
    str="${str//\"/\\\"}"
    str="${str//$'\n'/\\n}"
    str="${str//$'\r'/\\r}"
    str="${str//$'\t'/\\t}"
    printf '"%s"' "$str"
  fi
}
export -f __awsvm_json_escape

__awsvm_is_json() {
  [[ "${AWSVM_OUTPUT:-text}" == "json" || "${AWSVM_OUTPUT:-text}" == "jsonl" ]]
}
export -f __awsvm_is_json

__awsvm_is_dry_run() {
  [[ "${AWSVM_DRY_RUN:-0}" == "1" || "${AWSVM_DRY_RUN:-false}" == "true" ]]
}
export -f __awsvm_is_dry_run

__awsvm_is_read_only() {
  [[ "${AWSVM_READ_ONLY:-0}" == "1" || "${AWSVM_READ_ONLY:-false}" == "true" ]]
}
export -f __awsvm_is_read_only

# Extract field from AWSVM_INPUT_JSON
__awsvm_input_get() {
  local key="$1"
  local default_val="${2:-}"
  if [ -z "${AWSVM_INPUT_JSON:-}" ]; then
    printf '%s' "$default_val"
    return 0
  fi
  local val=""
  if command -v jq >/dev/null 2>&1; then
    val="$(printf '%s' "$AWSVM_INPUT_JSON" | jq -r "if .${key} == null then \"\" else (.${key} | tostring) end" 2>/dev/null || true)"
  elif command -v python3 >/dev/null 2>&1; then
    val="$(AWSVM_KEY="$key" python3 -c 'import json,os,sys
try:
  d = json.loads(sys.stdin.read())
  v = d.get(os.environ["AWSVM_KEY"])
  if v is not None:
    print(str(v).lower() if isinstance(v, bool) else v)
except Exception:
  pass' <<<"$AWSVM_INPUT_JSON")"
  fi
  if [ -n "$val" ]; then
    printf '%s' "$val"
  else
    printf '%s' "$default_val"
  fi
}
export -f __awsvm_input_get

# Validate --input-json payload if set
__awsvm_validate_input_json() {
  if [ -z "${AWSVM_INPUT_JSON:-}" ]; then
    return 0
  fi
  if command -v jq >/dev/null 2>&1; then
    if ! printf '%s' "$AWSVM_INPUT_JSON" | jq -e 'type == "object"' >/dev/null 2>&1; then
      __awsvm_emit_error "Invalid --input-json payload: expected a JSON object" "validation_error" 1
    fi
  elif command -v python3 >/dev/null 2>&1; then
    if ! python3 -c 'import json,sys; d=json.loads(sys.stdin.read()); assert isinstance(d, dict)' <<<"$AWSVM_INPUT_JSON" 2>/dev/null; then
      __awsvm_emit_error "Invalid --input-json payload: expected a JSON object" "validation_error" 1
    fi
  fi
}
export -f __awsvm_validate_input_json

# Emit a structured RunReport error or text error and exit
__awsvm_emit_error() {
  local message="$1"
  local category="${2:-validation_error}"
  local exit_code="${3:-1}"
  local target="${4:-${AWSVM_COMMAND:-awsvm}}"

  if __awsvm_is_json; then
    local dry_run="false"
    local read_only="false"
    __awsvm_is_dry_run && dry_run="true"
    __awsvm_is_read_only && read_only="true"
    local msg_json
    msg_json="$(__awsvm_json_escape "$message")"
    local cat_json
    cat_json="$(__awsvm_json_escape "$category")"
    local tgt_json
    tgt_json="$(__awsvm_json_escape "$target")"

    local payload
    payload=$(cat <<EOF
{"ok":false,"summary":{"total":1,"succeeded":0,"failed":1,"skipped":0,"duration_ms":0,"dry_run":${dry_run},"read_only":${read_only}},"results":[{"target":${tgt_json},"status":"failed","duration_ms":0,"error":${msg_json},"error_category":${cat_json}}]}
EOF
)
    if [ "${AWSVM_OUTPUT:-}" = "json" ] && command -v jq >/dev/null 2>&1; then
      printf '%s\n' "$payload" | jq .
    else
      printf '%s\n' "$payload"
    fi
  else
    printf "${AWSVM_COLOR_RED}%s${AWSVM_COLOR_RESET}\n" "$message" >&2
  fi
  exit "$exit_code"
}
export -f __awsvm_emit_error

# Check read-only guard before mutating state
__awsvm_check_mutating() {
  local action="${1:-mutating operation}"
  if __awsvm_is_read_only; then
    __awsvm_emit_error "Operation '${action}' blocked by --read-only policy" "policy_blocked" 3 "$action"
  fi
}
export -f __awsvm_check_mutating

# Emit a structured RunReport success envelope in JSON/JSONL mode
__awsvm_emit_success() {
  local target="$1"
  local message="$2"
  local details_json="${3:-}"
  [ -z "$details_json" ] && details_json="{}"
  local status="${4:-succeeded}"

  local dry_run="false"
  local read_only="false"
  local succeeded=1
  local skipped=0
  if __awsvm_is_dry_run; then
    dry_run="true"
  fi
  if __awsvm_is_read_only; then
    read_only="true"
  fi
  if [ "$status" = "skipped" ]; then
    succeeded=0
    skipped=1
  fi

  local tgt_json
  tgt_json="$(__awsvm_json_escape "$target")"
  local msg_json
  msg_json="$(__awsvm_json_escape "$message")"
  local st_json
  st_json="$(__awsvm_json_escape "$status")"

  local payload
  payload=$(cat <<EOF
{"ok":true,"summary":{"total":1,"succeeded":${succeeded},"failed":0,"skipped":${skipped},"duration_ms":0,"dry_run":${dry_run},"read_only":${read_only}},"results":[{"target":${tgt_json},"status":${st_json},"stdout":${msg_json},"details":${details_json},"duration_ms":0}]}
EOF
)

  if [ -n "${AWSVM_MAX_OUTPUT_BYTES:-}" ] && [ "${AWSVM_MAX_OUTPUT_BYTES:-0}" -gt 0 ] 2>/dev/null; then
    local len="${#payload}"
    if [ "$len" -gt "$AWSVM_MAX_OUTPUT_BYTES" ]; then
      payload=$(cat <<EOF
{"ok":true,"truncated":true,"max_output_bytes":${AWSVM_MAX_OUTPUT_BYTES},"summary":{"total":1,"succeeded":${succeeded},"failed":0,"skipped":${skipped},"duration_ms":0,"dry_run":${dry_run},"read_only":${read_only}},"results":[{"target":${tgt_json},"status":${st_json},"stdout":${msg_json},"truncated":true,"duration_ms":0}]}
EOF
)
    fi
  fi

  if [ "${AWSVM_OUTPUT:-}" = "json" ] && command -v jq >/dev/null 2>&1; then
    printf '%s\n' "$payload" | jq .
  else
    printf '%s\n' "$payload"
  fi
}
export -f __awsvm_emit_success
