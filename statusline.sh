#!/usr/bin/env sh
# ~/.claude/statusline.sh
# Claude Code statusLine script.
# Receives JSON on stdin from Claude Code on every prompt render.

# ---------- ANSI helpers ----------
DIM='\033[2m'
RESET='\033[0m'
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
MAGENTA='\033[0;35m'
SEP="${DIM} | ${RESET}"

# ---------- Parse stdin JSON ----------
input=$(cat)

# Parse with jq if available, else fall back to python3.
if command -v jq >/dev/null 2>&1; then
  _get() { printf '%s' "$input" | jq -r "$1 // empty"; }
else
  _get() {
    local key="$1"
    # Strip leading dot for python key lookup; handle nested keys via split.
    printf '%s' "$input" | python3 -c "
import sys, json
data = json.load(sys.stdin)
keys = '$key'.lstrip('.').split('.')
val = data
try:
    for k in keys:
        val = val[k]
    print(val if val is not None else '', end='')
except (KeyError, TypeError):
    print('', end='')
"
  }
fi

# ---------- 1. Git branch ----------
cwd=$(_get '.workspace.current_dir')
if [ -z "$cwd" ]; then
  cwd=$(_get '.cwd')
fi

git_branch=""
if [ -n "$cwd" ]; then
  git_branch=$(git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null)
fi

# ---------- 2. Model + thinking level ----------
model_name=$(_get '.model.display_name')
model_id=$(_get '.model.id')
effort_level=$(_get '.effort.level')
thinking_enabled=$(_get '.thinking.enabled')

# Derive a thinking label.
# Claude Code exposes .effort.level when the model supports reasoning effort,
# and .thinking.enabled for extended-thinking models.
if [ -n "$effort_level" ]; then
  think_label="think:${effort_level}"
elif [ "$thinking_enabled" = "true" ]; then
  think_label="think:on"
elif [ "$thinking_enabled" = "false" ]; then
  think_label="think:off"
else
  # Neither field present — cannot determine thinking level from statusLine input.
  think_label="think:n/a"
fi

model_part="${model_name} (${think_label})"

# ---------- 3. Context window usage ----------
transcript_path=$(_get '.transcript_path')
ctx_segment="ctx:n/a"

if [ -n "$transcript_path" ] && [ -f "$transcript_path" ]; then
  # Determine context window size from model id.
  # Models whose id ends in "1m" or contains "1m" get 1,000,000; others 200,000.
  if printf '%s' "$model_id" | grep -qiE '(^|[^a-z0-9])1m($|[^a-z0-9])|1m$'; then
    ctx_window=1000000
  else
    ctx_window=200000
  fi

  # Read only the last 200 lines to avoid slurping huge transcripts,
  # then reverse-scan for the most recent assistant message that has usage data.
  if command -v jq >/dev/null 2>&1; then
    raw_usage=$(tail -n 200 "$transcript_path" 2>/dev/null | awk '
      /\"usage\"/ { last = $0 }
      END         { if (last != "") print last }
    ')
    if [ -n "$raw_usage" ]; then
      ctx_used=$(printf '%s' "$raw_usage" | jq -r '
        (.message.usage // .usage // null)
        | if . == null then empty
          else
            ((.input_tokens              // 0)
           + (.cache_read_input_tokens   // 0)
           + (.cache_creation_input_tokens // 0)
           + (.output_tokens             // 0))
          end
      ' 2>/dev/null)
    fi
  else
    raw_usage=$(tail -n 200 "$transcript_path" 2>/dev/null | awk '
      /\"usage\"/ { last = $0 }
      END         { if (last != "") print last }
    ')
    if [ -n "$raw_usage" ]; then
      ctx_used=$(printf '%s' "$raw_usage" | python3 -c "
import sys, json
try:
    line = json.loads(sys.stdin.read())
    u = line.get('message', {}).get('usage') or line.get('usage') or {}
    total = (u.get('input_tokens', 0)
           + u.get('cache_read_input_tokens', 0)
           + u.get('cache_creation_input_tokens', 0)
           + u.get('output_tokens', 0))
    print(total, end='')
except Exception:
    print('', end='')
" 2>/dev/null)
    fi
  fi

  if [ -n "$ctx_used" ] && [ "$ctx_used" -eq "$ctx_used" ] 2>/dev/null; then
    used_k=$(( ctx_used / 1000 ))
    window_k=$(( ctx_window / 1000 ))
    pct=$(( ctx_used * 100 / ctx_window ))

    if [ "$pct" -ge 90 ]; then
      ctx_color='\033[0;31m'   # red
    elif [ "$pct" -ge 70 ]; then
      ctx_color='\033[0;33m'   # yellow
    else
      ctx_color="${DIM}"
    fi
    ctx_segment=$(printf "${ctx_color}ctx:%dk/%dk (%d%%)${RESET}" "$used_k" "$window_k" "$pct")
  fi
fi

# ---------- 4. Permission mode ----------
# The permission mode active at runtime is NOT exposed in the statusLine JSON.
# Best-effort: read ~/.claude/settings.json from disk.
# This reflects the configured default, not runtime --permission overrides.
settings_file="$HOME/.claude/settings.json"
perm_mode=""
if [ -f "$settings_file" ]; then
  if command -v jq >/dev/null 2>&1; then
    # Try both key locations used by Claude Code.
    perm_mode=$(jq -r '
      if .defaultPermissionMode? and .defaultPermissionMode != null then .defaultPermissionMode
      elif (.permissions.defaultMode? // null) != null then .permissions.defaultMode
      else empty
      end' "$settings_file" 2>/dev/null)
  else
    perm_mode=$(python3 -c "
import json, sys
with open('$settings_file') as f:
    d = json.load(f)
v = d.get('defaultPermissionMode') or (d.get('permissions') or {}).get('defaultMode') or ''
print(v, end='')
" 2>/dev/null)
  fi
fi
if [ -z "$perm_mode" ]; then
  perm_mode="default"
fi

# ---------- 5 & 6. Session / weekly limits remaining ----------
# NOTE: Claude Code does NOT expose session-limit-remaining or weekly-limit-remaining
# to statusLine scripts via the stdin JSON (as of the current API surface).
# The .rate_limits object provides used_percentage for claude.ai subscribers,
# but remaining counts/quotas are not included.
# We show the used% when available, labelled clearly, and "n/a" otherwise.

five_pct=$(_get '.rate_limits.five_hour.used_percentage')
week_pct=$(_get '.rate_limits.seven_day.used_percentage')

if [ -n "$five_pct" ]; then
  # Convert used% to remaining% for display.
  session_display=$(python3 -c "print(f'session:{100 - float(\"$five_pct\"):.0f}% left')" 2>/dev/null || printf "session:$(( 100 - ${five_pct%.*} ))%% left")
else
  session_display="session:n/a"
fi

if [ -n "$week_pct" ]; then
  week_display=$(python3 -c "print(f'week:{100 - float(\"$week_pct\"):.0f}% left')" 2>/dev/null || printf "week:$(( 100 - ${week_pct%.*} ))%% left")
else
  week_display="week:n/a"
fi

# ---------- Assemble single-line output ----------
parts=""

append() {
  if [ -n "$parts" ]; then
    parts="${parts}${SEP}$1"
  else
    parts="$1"
  fi
}

[ -n "$git_branch" ] && append "${GREEN}${git_branch}${RESET}"
append "${CYAN}${model_part}${RESET}"
append "$ctx_segment"
append "${YELLOW}${perm_mode}${RESET}"
append "${MAGENTA}${session_display}${RESET}"
append "${MAGENTA}${week_display}${RESET}"

printf "${parts}\n"
