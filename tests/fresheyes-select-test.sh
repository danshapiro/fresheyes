#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp "$root/skills/fresheyes/fresheyes-select.py" "$tmp/"
cat > "$tmp/fresheyes.sh" <<'RUNNER'
echo "$@" >> "$TRACE"
[[ -z "${FRESHEYES_MODEL:-}" ]] || exit 99
case "$1" in
  --gemini) exit "${GEMINI_STATUS:-3}" ;;
  --gpt) exit "${GPT_STATUS:-3}" ;;
  --claude) exit "${CLAUDE_STATUS:-0}" ;;
  *) exit 99 ;;
esac
RUNNER
export TRACE="$tmp/trace"
check() {
  local status=0 expected=$1 calls=$2
  shift 2
  : > "$TRACE"
  python3 "$tmp/fresheyes-select.py" "$@" || status=$?
  if [[ "$status" != "$expected" || "$(cat "$TRACE")" != "$calls" ]]; then
    echo "unexpected status $status or calls:" >&2
    cat "$TRACE" >&2
    exit 1
  fi
}
FRESHEYES_MODEL=gpt-legacy check 0 $'--gemini --manual -- Review HEAD\n--claude --manual -- Review HEAD' gpt 'Review HEAD'
check 3 $'--gemini --manual --since abc\n--gpt --manual --since abc' claude --since abc
check 0 $'--gpt --manual -- --gemini\n--claude --manual -- --gemini' gemini -- --gemini
GEMINI_STATUS=1 check 1 '--gemini --manual -- review' gpt review
GEMINI_STATUS=0 check 0 '--gemini --manual -- review' gpt review
GEMINI_STATUS=7 check 7 '--gemini --manual --foreground -- review' gpt --foreground review
check 2 '' unknown review
check 2 '' gpt --provider gpt review
