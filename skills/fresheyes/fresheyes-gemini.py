"""Run Antigravity CLI with a read-only workspace and private temporary files."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys


def sandbox(repo=None, log_dir=None):
    home = Path.home()
    config = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    snap = Path("/snap/antigravity-cli/current/bin/agy")
    profile = home / "snap/antigravity-cli/common"
    agy = os.environ.get("FRESHEYES_AGY")
    if not agy and snap.is_file() and (profile / ".gemini").is_dir():
        agy, home, config = str(snap), profile, profile / ".config"
    client = shutil.which(agy or "agy")
    if not client or not shutil.which("bwrap"):
        raise RuntimeError("Gemini requires Antigravity CLI (agy) and bubblewrap (bwrap).")
    client = Path(client).absolute()
    args = [
        "bwrap", "--ro-bind", "/", "/", "--unshare-pid", "--dev", "/dev",
        "--proc", "/proc", "--tmpfs", "/tmp", "--setenv", "TMPDIR", "/tmp",
        "--setenv", "HOME", home, "--setenv", "XDG_CONFIG_HOME", config,
    ]
    # Only authentication and runtime storage need to survive the sandbox.
    for path in (home / ".gemini/antigravity-cli", home / ".gemini/config", config / "antigravity"):
        if path.is_dir():
            args.extend(["--bind", path, path])
    if repo:
        if log_dir == repo or log_dir == Path("/"):
            raise RuntimeError("Gemini requires a dedicated review log directory.")
        if log_dir in repo.parents:
            args.extend(["--tmpfs", log_dir])
        args.extend(["--ro-bind", repo, repo])
        if log_dir not in repo.parents:
            args.extend(["--tmpfs", log_dir])
        args.extend(["--remount-ro", log_dir])
    if Path("/tmp") in client.parents:
        args.extend(["--ro-bind", client, client])
    return [*args, "--chdir", repo or "/tmp", "--", client]


def preflight(model):
    result = subprocess.run(
        [*sandbox(), "models"], capture_output=True, stdin=subprocess.DEVNULL, timeout=20,
    )
    if result.returncode:
        detail = result.stderr.decode(errors="replace").strip().splitlines()
        hint = f" {detail[-1]}" if detail else ""
        raise RuntimeError(f"Antigravity could not list available models.{hint}")
    if model.encode() not in {line.split(b"\t", 1)[0] for line in result.stdout.splitlines()}:
        raise RuntimeError(f"Antigravity does not list {model} for this account.")


def validate_automatic(text):
    # agy has no --output-schema. Reject malformed approvals before delivery.
    data = json.loads(text)
    if not (isinstance(data, dict) and set(data) == {"approve_commit", "issues", "run_handle"}
            and isinstance(data["approve_commit"], bool) and isinstance(data["issues"], list)
            and isinstance(data["run_handle"], str)):
        raise ValueError("invalid approval")
    for issue in data["issues"]:
        if not (isinstance(issue, dict) and set(issue) == {"file", "line", "severity", "description"}
                and issue["severity"] in ("critical", "major", "minor", "nit")
                and isinstance(issue["file"], str) and isinstance(issue["description"], str)
                and (issue["line"] is None or type(issue["line"]) is int)):
            raise ValueError("invalid issue")


def review(model, log_dir, schema):
    prompt = sys.stdin.read()
    if schema:
        prompt += "\nSchema:\n" + Path(schema).read_text(encoding="utf-8")
    result = subprocess.run(
        [*sandbox(Path.cwd(), Path(log_dir).resolve()), "--print", prompt,
         "--model", model, "--disable-slash-commands", "--output-format", "text",
         "--log-file", "/dev/null"],
        stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, check=True, timeout=1800,
    )
    if schema:
        validate_automatic(result.stdout)
    if not result.stdout.strip():
        raise ValueError("empty review")
    sys.stdout.buffer.write(result.stdout)


if __name__ == "__main__":
    action, model, *args = sys.argv[1:]
    try:
        if action == "preflight":
            preflight(model)
        else:
            review(model, *args)
    except subprocess.SubprocessError as exc:
        # The command line includes the entire prompt, so never echo it.
        print(f"Gemini {action} failed ({type(exc).__name__}).", file=sys.stderr)
        sys.exit(3 if action == "preflight" else 1)
    except (ValueError, RuntimeError, OSError) as exc:
        print(f"Gemini {action} failed: {exc}", file=sys.stderr)
        sys.exit(3 if action == "preflight" else 1)
