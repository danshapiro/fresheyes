#!/usr/bin/env bash
set -euo pipefail
skill="$(cd "$(dirname "$0")/../skills/fresheyes" && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export FRESHEYES_LOG_DIR="$work/logs" FRESHEYES_GLOBAL_LOG_DIR="$work/global"
export PATH="$work:$PATH" FRESHEYES_AGY="$work/agy"
unset FRESHEYES_MODEL FRESHEYES_GEMINI_MODEL FRESHEYES_REASONING
cat > "$work/bwrap" <<'PY'
#!/usr/bin/env python3
import os, sys
args = sys.argv[1:]
assert args[:3] == ["--ro-bind", "/", "/"]
assert "--unshare-pid" in args
assert args[args.index("--tmpfs")+1] == "/tmp"
client = args[args.index("--")+1:]
os.execv(client[0], client)
PY
cat > "$work/agy" <<'PY'
#!/usr/bin/env python3
import json, os, re, sys
if sys.argv[1:] == ["models"]:
    for effort in ("xhigh", "medium", "low"):
        print("gemini-4-neon-" + effort + "\tNeon")
    sys.exit(0)
assert "--disable-slash-commands" in sys.argv
assert not os.environ.get("FRESHEYES_HANDLE")
model = sys.argv[sys.argv.index("--model")+1]
prompt = sys.argv[sys.argv.index("--print")+1]
handle = re.search(r"FRESHEYES-RUN: (\S+)", prompt)[1]
if "wrong marker test" in prompt:
    handle = "20260729-181530-a3f9c2"
if "automated code reviewer" in prompt:
    assert model == "gemini-4-neon-medium"
    print(json.dumps({"approve_commit": True, "issues": "oops" if "invalid test" in prompt else [], "run_handle": handle}))
else:
    print("## Files Examined\n- README.md")
    print(model)
    print("INDEPENDENT CODE REVIEW PASSED")
    print("FRESHEYES-RUN:", handle)
    if "failure test" in prompt:
        sys.exit(3)
PY
chmod +x "$work/agy" "$work/bwrap"
run() { bash "$skill/fresheyes.sh" "$@" >"$work/out" 2>"$work/err"; }
expect_exit() {
  local expected=$1 status=0
  shift
  run "$@" || status=$?
  if [[ "$status" != "$expected" ]]; then
    cat "$work/err" >&2
    echo "expected $expected, got $status: $*" >&2
    exit 1
  fi
}
expect_exit 0 --gemini --foreground "Review README.md"
grep -Fxq gemini-4-neon-xhigh "$work/out"
id=$(awk '/^FRESHEYES-RUN:/ {print $2}' "$work/out")
bash "$skill/fresheyes-progress.sh" --result "$id" > "$work/result"
grep -Fxq gemini-4-neon-xhigh "$work/result"
FRESHEYES_REASONING=low expect_exit 0 --provider gemini --foreground
grep -Fxq gemini-4-neon-low "$work/out"
FRESHEYES_PROVIDER=gemini expect_exit 0 --automatic
grep -Fq 'Fresh Eyes: approved.' "$work/out"
[[ -s "$(sed -n 's/^Full log: //p' "$work/out")" ]]
expect_exit 6 --gemini --automatic "wrong marker test"
expect_exit 1 --gemini --automatic "invalid test"
expect_exit 6 --gemini --foreground "wrong marker test"
expect_exit 1 --gemini --foreground "failure test"
[[ ! -s "$work/out" ]]
FRESHEYES_GEMINI_MODEL=unlisted expect_exit 3 --gemini
[[ ! -s "$work/out" ]]
FRESHEYES_AGY="$work/missing" expect_exit 3 --gemini
FRESHEYES_DETACH=setsid FRESHEYES_REASONING=low expect_exit 0 --gemini
id=$(sed -n 's/^FRESHPID=//p' "$work/out")
[[ -n "$id" ]]
for i in {1..50}; do
  if bash "$skill/fresheyes-progress.sh" --result "$id" > "$work/result" 2>/dev/null; then
    break
  fi
  sleep 0.1
done
grep -Fxq gemini-4-neon-low "$work/result"
echo "PASS: Gemini reviewer"
