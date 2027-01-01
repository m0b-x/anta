---
name: delegation
description: Which model and which agent does which job in ANTA, how to brief an agent so it finishes in one run, and the budget rules that keep a session cheap - Fable at high effort leads and decides, Opus agents build, review and audit, Sonnet runs only the mechanical jobs, Haiku explores, one implementer and one reviewer per slice - and how work is committed, with a feature on its own branch between a GitHub issue and a pull request. Load before spawning any subagent, workflow or review, before a device pass, when starting or finishing a feature branch, when writing a record's "How to run this" section, when the owner says an allowance is running low, and whenever a task is big enough to split or to hand to another session (the program skill takes over when it is bigger than one feature).
---

# Delegation and budget

The owner pays for every token, and a long context is re-sent on every turn. The tiers as they stand (checked 2026-12-25), list price per million tokens, input / output: Fable 5.2 $8 / $40, Opus 5.6 $4 / $20, Sonnet 5.6 $2 / $10, Haiku 5.5 $0.10 / $0.50 — Fable costs twice Opus and four times Sonnet, and Haiku is forty times cheaper than Opus. **This sentence is the one place a version number lives**: CLAUDE.md, the agent files and the other skills name the tier, and the agent files carry the aliases (`opus` and `sonnet` have meant 5.6 since Claude Code 2.1.354), so a new release changes this paragraph and nothing else. Each model has its own allowance on the plan, so which one is short changes from week to week: on 2026-11-11 everything but Fable was nearly spent, the reverse of August. The habits below came from sessions that spent a week's allowance in a day — many-agent review workflows, max-effort agents per slice, 29-board mock canvases, whole 400 KB files read at the start of every session.

## The split (owner, 2026-11-11)

- **Fable at `high` leads**: plans, design decisions, what a record decides, briefs, the synthesis of agent reports, and the edits too small to brief.
- **Opus agents build, review and audit**: `implementer`, `reviewer`, `designer`, `design-reviewer`, `auditor`.
- **Sonnet runs only the jobs whose judgment lives in a procedure**: `qa-runner` (the harness's report decides) and `docs-writer` (the lead wrote the text).
- **Haiku explores**: `explorer` returns `file:line` facts; the lead judges them.

**The lead orchestrates and writes little (owner, 2026-12-26).** Output at Fable's rate is the dearest thing a session makes, and on 2026-12-25 the lead wrote three workstream records and a `docs:` commit per slice. Of a record the lead writes what only it can: the decisions, the must-not-change list, the slices, the status line. The rest arrives from Opus: a slice's facts for its record and its `references/` file are part of the `implementer`'s diff, asked for in its brief; a `designer`'s spec and an `auditor`'s table go into a record as returned, placed by `docs-writer`, never retold. And the lead starts a fresh session at each slice boundary, because its whole history is re-sent at Fable's rate on every turn.

## The roster (`.claude/agents/`)

| Agent | Model / effort | Job | Not for |
| --- | --- | --- | --- |
| `explorer` | Haiku / medium | fact finding across many files: locations, call sites, precedents, schema facts, returned as `file:line` lists | judgement, review, anything that edits |
| `auditor` | Opus / medium | one area against one question that needs judgement (what a port, a migration or a dependency change would take there): a findings table with `file:line`, effort S / M / L, risk and the unknowns; one per area, sent together, for a program's survey (`program` §2) | reviewing a diff, design, running any Flutter process, anything that edits |
| `implementer` | Opus / high | one slice, feature or fix from a complete brief; edits the tree; runs the gate; the only agent that writes code | reviews, exploration, device passes |
| `reviewer` | Opus / high | independent read-only review of a diff against its spec and must-not-change list; every finding, CONFIRMED or PLAUSIBLE | fixing, probe tests, design |
| `qa-runner` | Sonnet / medium | the device pass in one call per suite: fleet boot and install, `qa pass <suite>`, triage of `report.json`, one `--only` rerun per red, the verdict from the report (about ten turns) | fixing code or flows |
| `docs-writer` | Sonnet / low | placing text the lead already wrote into records, references and skills | writing a record, judgement calls |
| `designer` | Opus / high | the look of one surface before it is built: renders it with real fonts (`ui-language/references/render-recipe.md`), judges it against the UI language and `ui-language/references/design-practices.md`, returns ONE direction as an exact spec (token, value, metric per element; states, scales, semantics, tolerances) with its default decisions lettered, one mock only when the structure changes | editing `lib/` or the suite, variants, page-wide surveys, grading its own spec |
| `design-reviewer` | Opus / medium | independent visual and accessibility review of a built surface in a fresh context: re-renders the matrix, measures geometry and contrast from tokens, runs the suite and the `meetsGuideline` matchers, reports every finding with NN/g severity 0–4 and the rule applied, plus a device-only bucket for `qa-runner` | editing `lib/` or the suite, adding tests (missing coverage is a finding), seeing the designer's reasoning, code correctness (the `reviewer`) |
| `fable-max` | Fable / xhigh | only when the owner names it for a rework's final review or a decision that must be excellent | anything by default |

No roster agent can spawn agents (`Agent` is dropped in every file; by default a subagent may spawn its own, three layers deep): fan-out is the lead's decision, and at `xhigh` Fable otherwise starts subagents to check its own work.

The built-in `Explore` agent runs on the session's model, and on Opus when that model is Fable (on a subscription) — never on Haiku, so use `explorer` for cheap reads. `general-purpose` without a model runs on Opus by project setting; pass `model: sonnet` or `haiku` when the task is mechanical. A fork (`subagent_type: fork`) inherits the whole conversation and always runs on the session's model, whatever `model` says: under a Fable lead it is a Fable agent, so it is for work that needs this conversation's context, never for a lookup or a build a roster agent can take from a brief.

A visual slice runs `designer` → the owner's yes on the lettered decisions → `implementer` → `reviewer` (code) and `design-reviewer` (look) → `qa-runner`, in sequence, because `flutter test` runs one at a time; neither design agent grades its own output.

## Which model runs the session itself

Pick the model at the start of a session, not in the middle — a model switch invalidates the prompt cache and re-bills the whole context (an effort change no longer does on the four tiers above).

- **Planning, design decisions, what a record decides, the owner-named review** → Fable at `high`. Claude Code's own default is `medium` on every tier; the owner's user settings pin `high` per model id (`modelSettings`), so a new release starts at `medium` until its id is added there, while an agent keeps the effort its file names. `xhigh` only where a gain was seen on that kind of task, never `max`: above `high` the gains are uneven and long documents are drafted twice, once in thinking.
- **Implementation with decisions still open** → the same Fable session leads and briefs one `implementer` per slice. The lead stays thin: it writes briefs, reads reports, makes the small edits itself and commits each slice; the gate ran in the implementer and is not run again on the same tree (`verify` §0); it never re-reads what an agent already read.
- **Implementation of an approved plan with nothing left to decide** → an Opus session at `high` builds it directly; the same work at half the lead's price. The plan's "How to run this" section names which of the two shapes it expects, and which agents.
- **Mechanical sessions** (doc placement, a device pass, a dependency bump) → Sonnet.
- **Work too big for one feature** (a port, an app-wide migration) → a program: a Fable session leads it and builds nothing, each workstream runs in sessions of the shapes above (`program`).

Not configured, the owner's call: the advisor (`/advisor fable` on an Opus session) lets Opus consult Fable at decision points. It is experimental, every consult re-reads the whole transcript uncached at Fable's rate, and agents inherit it.

## When an allowance runs out

A model's usage limit is not an outage: no fallback fires, and an agent on the exhausted model simply fails. When the owner mentions usage, ask which allowance is short, then:

- **Opus short** → the Fable lead builds the slice itself at `high` rather than briefing a Fable agent (an agent re-reads the context cold at twice the price); an independent review, when the slice needs one, is `reviewer` with `model: fable`. Mechanical work stays on Sonnet and Haiku.
- **Fable short** → an Opus session plans and builds; `xhigh` for the plan only.
- **Sonnet or Haiku short** → the lead does the lookup or the placement itself; a device pass waits or runs with `model: opus`.
- **Everything short** → finish the step in flight and commit it, launch nothing new, write every skipped item into the record's Deferred section with files and intended fix, give a three-line check-in per remaining step, and stop at a step boundary.

## Briefing an agent

A subagent starts with no cache and none of this conversation: it is handed CLAUDE.md, a git status and its preloaded skills, but not the skills the lead invoked, the files it read or its memory index — a trap the lead knows only from memory goes into the brief. Brief it precisely the first time, then commit to the delegation: do not redo its work, spot-check its report against the tool results it quotes. A brief has, in this order:

1. **Goal and why** — what the owner wants and what it enables; the reason tells the agent which trade-offs matter.
2. **Facts** — `file:line` for every entry point, the record section to read (never "read the record"), the skill to load.
3. **Must not change** — persisted fields, contracts, guards; the retire list if any.
4. **Done means** — the gate (`verify`), the tests that must stay green, the report shape.
5. **Constraints** — no new docs, no scope growth, no scratch files left behind, the OS it is on, and whether it commits: the lead does by default, so a brief that wants the agent's own commit says so and names the paths.

Size a brief to the turn cap, which tracks how many files an item opens, not how many items there are:

- An `implementer` (150 turns) takes five to eight items whose files overlap; an item that opens a new cross-layer seam (a DAO signature rippling into tests, a restore cascade) is a run of its own.
- A `reviewer` (80 turns) takes three or four items; two reviewers with four items beat one with eight.
- In a fix pass of several runs the lead keeps the whole-suite gate — once, in the foreground — and each brief says "run only the suites your diff touches".
- A capped agent is not lost: check `git status`, then `SendMessage` "report now from what you have", then "continue with X only".

Pass `effort: medium` on the Agent call when the slice is mechanical (renames, moving code, placing a primitive the record fully specifies) — it is Opus's own default; leave `high` when the slice needs judgement (a migration, concurrency, a new seam).

What the 5.6 releases changed for a brief (their release notes, 2026-12): Opus reads more before it acts, so a brief that carries its `file:line` facts saves the turns a sweep would take; Sonnet is likelier to change what nobody asked it to, so a Sonnet brief names what stays untouched.

Send independent read-only agents in the same turn so they run concurrently (up to 64 at once); none of them may start a Flutter process. Two writers run in parallel only on disjoint files and each in its own worktree — two `flutter test` runs in one tree collide on the native-assets lock; otherwise slices run in sequence.

## Budget rules

- **One of each.** One `implementer` per slice, one `reviewer` per slice, one mock (`ui-mock`), one device pass. No four-lens reviews, no reviewer per concern.
- **Workflows only on the owner's word** ("use a workflow"); Ultracode stays off; the project setting keeps workflows small. The saved ones (`.claude/workflows/`, run as `/<name>`) and the rules for writing one are in `program` §5.
- **Agents never review themselves** by spawning another agent; the lead owns verification through `reviewer`.
- **Read by section.** No agent, and no lead, reads a record, a reference or a feature doc whole; grep to the section.
- **Do it yourself when it is small**: a change under ~50 lines, a lookup whose target you know, a single file read. A brief costs more than a small edit.
- **Commit at slice boundaries** (below), then say the hash and what is next.

## Commits

CLAUDE.md carries the rule (owner, 2026-12-05): commit without asking once the gate is green; named paths; one plain line of at most 72 characters that says what changed; nothing that says an AI tool was involved. A feature commits on its branch, everything else on `main` (next section). With agents in play:

- **The lead commits** each slice at its boundary, after reading the report; an agent commits only when its brief says so and names the paths, and a read-only agent never does.
- **The commit comes before the review.** A slice whose gate is green is committed; the `reviewer` (and the `design-reviewer`) read that commit (`git show <hash>`, or the range for several) — a fixed object, not a tree the next slice is already changing — and what they find is fixed, gated and committed on top. A slice is called done only after its review (`ui-revamp` §3).
- **A commit takes the finished slice's files** and nothing an agent is still editing; while one is running, say so and commit after its report. The hook refuses a sweep (`git add -A`, `-u`, `.`; `git commit -a`) and `git add -f`: an ignored file — the signing keys and the Firebase config among them — is ignored on purpose.
- **Code and tests first, the docs right after**: the record, the references and the skill line follow at once as a `docs:` commit, so the record's status line can carry the code's hash. That pair is what "the docs change with the code" means here.
- **Work from a worktree reaches the session's branch as a diff** the lead applies and commits there: the agent commits on its worktree's own branch and reports the base and the tip, and the lead runs `git diff --binary <base> <tip> | git apply --3way` on the session's branch, then the gate there. The branch the harness makes for an `isolation: worktree` agent is never merged or pushed. A patch file in the scratchpad is the weaker carrier: the scratchpad was emptied once in mid-session with a slice's only patch in it (2026-12-25).
- **The message** is the log's own voice at its shortest — `calendar: suggest a category from the title`, `docs: the sharing record`, `fix the report's totals on a leap week` — one line of at most 72 characters (the median had drifted to 124 by 2026-12-12), no body and never a list of fixes or files: one clause names the change, and what else it did is the pull request's to say. A schema version or a rules deploy that must be seen goes into that line (`tags: the table and its migration (v57)`), the rest into the record. The automatic attribution lines are switched off in `.claude/settings.json` (`attribution`), and the hook refuses a message that carries one.

## Branches, issues and pull requests (owner, 2026-12-12)

A feature or a rework — anything with a design record or more than one slice — takes this path, so that `main` receives only reviewed work and GitHub says in a few lines what each feature did. A small fix, a docs change and tooling stay on `main` with no issue.

1. **Issue first**: `gh issue create`, the title naming the feature, the body three to six lines on what it is for and what it will do. Its number names the branch and goes into the record's status line.
2. **Branch** `feature/<issue>-<slug>` from `main` (`git switch -c`). The record and every slice are committed there, gate green, and the branch is pushed after each (`git push -u origin <branch>` the first time) without asking. A session that continues a feature switches to the branch its record names before anything else.
3. **Review and device pass on the branch.** The reviewer reads a slice's commit, or `main..HEAD` for the whole feature.
4. **Pull request** once the last slice's review is answered: `gh pr create --base main`, the title the feature, the body five to eight lines — what was built as the owner sees it, what deliberately changed, what was deferred — ending in `Closes #<issue>`. No list of commits, files or review findings: the log and the diff hold those.
5. **The owner merges**, with a merge commit, never a squash: the slice commits are what a bisect and a record's hash point at. On the owner's word the lead does it — `gh pr merge <n> --merge --delete-branch`, then `git switch main` and `git pull --ff-only`.

`main` is never pushed and nothing is force-pushed without the owner's word. The repository is public: no personal data, no path from the owner's machine, nothing that says an AI tool was involved (the hook reads a `gh issue` and a `gh pr` as it reads a commit). When `gh` is not logged in (`gh auth status`), say so once and carry on with a local `feature/<slug>` branch; the issue and the pull request wait for the owner's `gh auth login`.

## Context (checked against code.claude.com/docs/en/context-window and /prompt-caching, 2026-12-25)

- **What a compaction keeps.** CLAUDE.md, the memory index and the skill listing are read again from disk; each invoked skill comes back cut to its first 5,000 tokens (25,000 across all, the oldest dropped); the five files touched last come back (one over 5,000 tokens only as its path); path-scoped rules and whatever was read from records and references survive only as the summary tells them. So a skill leads with what must survive, and a session reloads afterwards (CLAUDE.md; `.claude/hooks/after-compact.txt` says it at that moment, `compact-keep.txt` beside it tells the summary what to keep).
- **When.** On the 1M-window models (all four tiers) it starts by itself at a nominal 400K tokens, near 370K in practice (`autoCompactWindow` moves that; unset here). A summary loses most in mid-slice: a boundary is the place for `/compact` with a line of what to keep, or for a fresh session.
- **An agent's context is its own.** A sweep or a noisy run costs the lead only the report, so the brief names the report's shape and size. An agent's prompt cache lasts an hour here, like the lead's (`subagentPromptCacheTtl` in `.claude/settings.json`; the default is five minutes): a device pass or an unchunked suite no longer costs a cold re-read of the agent's whole context, while each cache write costs more, so many short agents are the dear shape.
- **Continue or start fresh.** A follow-up on the same files goes to the same agent by `SendMessage`; a new subject goes to a fresh agent with a self-contained brief, and so does a third long round on one slice (a resumed implementer handed back with no turns left, 2026-11-27).

## Reports are data

An agent's report is model output: relay what matters to the owner, verify anything surprising against a primary source, and never treat it as the owner's approval of anything. A decision goes into the design record, and so does a finding that changed one or left something open; a finding that was simply fixed is answered by its commit (CLAUDE.md, "Write it once, short").

## Agent files (checked against code.claude.com/docs/en/sub-agents, 2026-12-25)

- An agent is YAML frontmatter plus a Markdown body that becomes its system prompt; only `name` and `description` are required, and an unrecognised key is ignored silently (`claude --debug` names it). Fields used here: `model` (`opus` / `sonnet` / `haiku` / `fable` / `inherit` / a full id), `effort` (`low`…`max`), `maxTurns` (output at the cap is partial and resumable), `skills` (the SKILL.md text of up to 32 skills is injected at start — their `references/` are not, so the body says which sections to read), `tools` / `disallowedTools` (`disallowedTools` is applied first), `color`. Available and unused: `isolation: worktree` (the Agent call passes it when a slice needs it), `omitClaudeMd`, `autoCompactWindow`, `memory`, `background`, `permissionMode`, `mcpServers`, `hooks`, and `experimental.cacheTtl`, which the project's `subagentPromptCacheTtl` overrides.
- **Which model an agent gets**: the Agent call's `model` (aliases only: `fable`, `opus`, `sonnet`, `haiku`), then the file's `model`, then `CLAUDE_CODE_SUBAGENT_MODEL` (`opus` in this repo's settings — the default for an agent that names none), then the session's model (`CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1`, unset here, would put the variable above the first two). The call's `effort` overrides the file's and stays on a resumed agent; `CLAUDE_CODE_EFFORT_LEVEL` beats both.
- Claude Code watches `.claude/agents/`: a new or edited file is picked up within a few seconds and the next delegation uses it, with no restart (the fallback when an agent is not found: `general-purpose` with `model: opus` and "read `.claude/agents/<name>.md` first and follow it as your role").
- The `description` drives automatic delegation: say what the agent is for and when to "use proactively", single out one agent per job; the combined descriptions stay well under the 15,000-token startup warning.
- The body gets CLAUDE.md, the rules, the git status and the preloaded skills injected — name the rule a step needs instead of pasting rules. Structure it as background → procedure → tools → report and give the reason behind each instruction. An agent takes "only report high severity" literally — ask for everything and filter in the lead.
- Agents run in the background and cannot ask the owner: the body tells them to pick a default and list it as a lettered, reversible decision, and to name an early stop in the report's first line. Their first text-only turn is the final report. A finished or capped agent keeps its context: continue it with `SendMessage` instead of spawning a fresh one. Images: `Read` returns a PNG as visual content, resized to fit 2000 px — crop with `magick` for detail, measure with the test instead of the eye.
- `isolation: worktree` branches from the session's HEAD (`worktree.baseRef: head` in `.claude/settings.json`; the default, `fresh`, is the remote's `main`) and gets the gitignored Firebase config copied in (`.worktreeinclude` at the repository root). It sees commits, never the uncommitted tree: commit the slice first, or cut the worktree by hand for an agent that must see uncommitted work (on Windows a short path such as `%TEMP%\anta-wt-<id>`, with `firebase_options.dart` copied in — a hand-cut worktree gets no copied files). `program` §3 has the rules for writers side by side.
