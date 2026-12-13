"""Launch an unpinned manual review, skipping the author's model family."""

import argparse
import os
from pathlib import Path
import subprocess
import sys


PROVIDERS = ("gemini", "gpt", "claude")
UNAVAILABLE = 3


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("author", choices=(*PROVIDERS, "other"))
    parser.add_argument("--foreground", action="store_true")
    parser.add_argument("--rebuttals")
    parser.add_argument("--since")
    parser.add_argument("scope", nargs="?")
    args = parser.parse_intermixed_args()
    if args.since is not None and args.scope is not None:
        parser.error("--since generates the scope and cannot take scope text")

    options = ["--manual"]
    if args.foreground:
        options.append("--foreground")
    if args.rebuttals is not None:
        options.extend(["--rebuttals", args.rebuttals])
    if args.since is not None:
        options.extend(["--since", args.since])
    if args.scope is not None:
        options.extend(["--", args.scope])

    runner = Path(__file__).with_name("fresheyes.sh")
    # A generic model ID cannot be carried across independent providers.
    environment = os.environ.copy()
    environment.pop("FRESHEYES_MODEL", None)
    for provider in PROVIDERS:
        if provider == args.author:
            continue
        result = subprocess.run(["bash", str(runner), "--" + provider, *options], env=environment)
        if result.returncode != UNAVAILABLE:
            return result.returncode
        print(f"Fresh Eyes: {provider} unavailable for {args.author} work.", file=sys.stderr)
    print("Fresh Eyes: no independent reviewer available.", file=sys.stderr)
    return UNAVAILABLE


if __name__ == "__main__":
    sys.exit(main())
