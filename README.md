# Fresh Eyes

Your AI coding agent is very sure it did a good job. Adorable. Maybe it's time for a second opinion?

Fresh Eyes asks a separate LLM to look at your work. The separate agent helps because ["LLM Evaluators Recognize and Favor Their Own Generations"](https://arxiv.org/abs/2404.13076). The clean slate (no prior history) helps because LLMs with history may remember the goal more clearly than the code itself.

It's pretty simple to use. `Look at this with fresheyes.`

## Install

Install the Fresh Eyes plugin in Claude Code:

```text
/plugin marketplace add danshapiro/fresheyes
/plugin install fresheyes@danshapiro-fresheyes
```

Or Codex:

```bash
git clone https://github.com/danshapiro/fresheyes.git
mkdir -p ~/.codex/skills
cp -R fresheyes/skills/fresheyes ~/.codex/skills/
```

Install and sign in to the reviewer CLIs you want to use. Having two independent options lets Fresh Eyes continue when one is unavailable.

| Reviewer | CLI | Model override |
|---|---|---|
| Gemini 4 Neon | Antigravity CLI (`agy`) and bubblewrap (`bwrap`) on Linux or WSL | `FRESHEYES_GEMINI_MODEL` |
| GPT-6.3 Astra | Codex CLI (`npm install -g @openai/codex@latest`) | `FRESHEYES_GPT_MODEL` |
| Claude Opus 5.5 | Claude Code 2.1.280 or newer (`npm install -g @anthropic-ai/claude-code@latest`) | `FRESHEYES_CLAUDE_MODEL` |

On Windows, run the Bash scripts in WSL. For Gemini, check that `agy models` lists Neon in that environment. Set `FRESHEYES_AGY` if the CLI lives outside your search path. The Gemini reviewer sees a read-only worktree.

Manual reviews default to extra high reasoning. Set `FRESHEYES_REASONING` to `low`, `medium`, `high` or `xhigh` to change it. Automatic reviews use medium reasoning. Choose a provider for the optional commit hook with `FRESHEYES_PROVIDER` (`gemini`, `gpt` or `claude`, default `gpt`).

Set `FRESHEYES_CODEX_IGNORE_USER_CONFIG=1` to run Codex without your hooks, plugins, service tier or model overrides. Leave it unset if Codex needs your configured provider. Set `FRESHEYES_VERSION_PROBE_TIMEOUT` to change the time allowed for Codex and Claude version checks (20 seconds by default).

The Claude reviewer runs read-only: it can read files and run `git diff`, `git show`, `git log` and `git status`, and it cannot edit files or run other programs. It does not load your Claude Code settings, hooks, plugins or MCP servers, so it needs a logged-in CLI; an `apiKeyHelper` or `env` block in `settings.json` is ignored.

Note that Claude reviews count against your Claude overage, not your subscription _(shakes fist at universe)_.

## How to do it:

Fresh Eyes reviews what Git can show it. So:

1. Commit the work you want reviewed.
2. Ask your agent to run Fresh Eyes.

Ask in normal language:

> Review this (plan, checkin, worktree, whatever) with fresh eyes.

Review and fix:

> Review this with fresh eyes and fix anything it finds. Repeat up to three times or until it passes.

(This is magic, and I do it all the time. Be sure to give it a limit or it could get stuck and burn all the tokens.)

For a specific folder:

> Do a security review of `src/auth/` with fresh eyes.

For a finished branch:

> Review this branch with fresh eyes, fix what comes up, and stop when it passes or after 5x turns.

For a specific reviewer:

> Review this with fresh eyes using Claude.

> Review this with fresh eyes using GPT.

> Review this with fresh eyes using Gemini.

When you leave the choice open, the skill tries Gemini, GPT and Claude in order, skipping the family that wrote the work. For GPT-authored changes, if Gemini is unavailable before launch, Claude takes over automatically. Once a reviewer starts, its findings stand. An explicit reviewer requirement stops fallback.

To use the same selection from the command line for GPT-authored work, run `python3 skills/fresheyes/fresheyes-select.py gpt -- "Review HEAD"` from this repository. The argument identifies the author. To require Gemini, use `bash skills/fresheyes/fresheyes.sh --gemini -- "Review HEAD"`.

## What Happens Next

Your agent starts the review and waits for the result. A normal review can take a few minutes. Big branches and broad requests can take an hour.

Fresh Eyes returns a review with a clear result:

- `PASSED` means there are no blocking issues.
- `FAILED` means it found something worth fixing before you move on.

If it fails, fix the issues, commit again, and run Fresh Eyes again. If it passes, stop. A reviewer can always find small cleanup ideas if you keep asking, but a pass means the blocking problems are gone.

A later round can review only what changed since the last reviewed commit (`--since <commit>`), and can carry the findings you declined with your reasons (`--rebuttals <file>`), so the reviewer does not raise them again without new evidence. `skills/fresheyes/SKILL.md` has the details.

## When It Helps

I use Fresh Eyes most often in three places.

After writing a plan, to catch issues. 

After executing a plan (or making any sort of change), to find bugs.

Before merging, it gives the branch one more independent read.

## Optional Automatic Review

You can make Fresh Eyes run before every commit. 

```bash
cd /path/to/your/repo
bash ~/.claude/plugins/fresheyes/scripts/install-automatic-hook.sh
```

To skip the automatic review for one commit:

```bash
SKIP_FRESHEYES=1 git commit
```

## License

MIT
