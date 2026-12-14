# yunbian (芸编)

[![verify](https://github.com/PengCheng-H/yunbian/actions/workflows/verify.yml/badge.svg)](https://github.com/PengCheng-H/yunbian/actions/workflows/verify.yml)
[![tag](https://img.shields.io/github/v/tag/PengCheng-H/yunbian?label=repo)](https://github.com/PengCheng-H/yunbian/tags)
[![python](https://img.shields.io/badge/python-3.12-3776AB?logo=python&logoColor=white)](https://www.python.org/)

> *yunbian* (芸编) is the classical Chinese word for a book collection — from 芸香草, the herb once tucked into scrolls to keep the pages free of insects.
> This repository keeps the scrolls: reusable craft, rules, and tooling.

[中文 README](./README.md) · This page is a summary. The full documentation is in Chinese and is the single source of truth.

---

## What this is

A repository of **reusable AI skills** — not business code, not a framework. Each skill is a **capability pack an AI coding assistant loads on demand**: a methodology, copyable templates, and executable scripts.

The unit of delivery is the skill directory. Copy it anywhere and it still works — no cross-skill dependencies, no runtime, no service to deploy.

## What's inside

| Skill | Version | In one line | Fits |
|-------|---------|-------------|------|
| [`eng-workflow`](./skills/eng-workflow/) | 2.0.2 | The **workflow constitution and router for any change to a repo** (decides which stage it belongs to, who signs off, and which gate applies; hands single-discipline work to the specialised skills below), **plus** a complete engineering-doc system, a human-AI delivery pipeline, a stage-to-skill registry (when to call or install another skill, including where branch topology and environment promotion belong), a visual-design contract, a version-number claiming registry, an always-on context budget, periodic cross-version audits (S10-R), dependency and performance baselines, legacy-project onboarding, skeleton version ledger, and a troubleshooting manual | Any codebase that will be maintained for more than a month |
| [`release-ops`](./skills/release-ops/) | 1.1.2 | Idempotent tagging, follow-up branch push, CAS version claiming, version-range registration, rollback decision, staged rollout, change tickets — extracted from real failures in this repo, shipped as a portable script skeleton | Any repo that ships releases, or runs multiple agents in parallel |
| [`code-review`](./skills/code-review/) | 1.1.2 | A/B/C-graded review depth, executable lead list, a fifth layer for merge semantics (each branch green does not mean the merge is green), review records, G3/G7 gate verdicts — closes the gap of "someone confirms, but nobody said how to review" | Teams with PR gates and inconsistent review standards |
| [`parallel-work`](./skills/parallel-work/) | 1.1.2 | One branch and one git worktree per task, with a local ledger, port and local-resource isolation, tag landing checks, session handoff, and clean close — it does not replace version claiming | Repos running several tasks or AI sessions in parallel |
| [`env-promotion`](./skills/env-promotion/) | 1.0.3 | Environment promotion: the branch topology from dev to test to staging to production, the admission rules and sign-off on every promotion edge, hotfix backflow, and drift checks — a read-only checker that never merges for you | Teams with several environments that cannot say which branch is production, or do not know whether a hotfix must be back-ported |
| [`doc-audit`](./skills/doc-audit/) | 1.0.2 | Document-system audit: criteria, structure and size scan, broken-link triage (genuine / moved / never-committed), version-range governance checks, graded conclusions with a paper trail — it records findings and changes nothing | Taking over an existing codebase whose docs have silently drifted from reality |

| [`ui-baseline`](./skills/ui-baseline/) | 1.0.2 | UI baselines: an enforced viewport (never `--window-size`), a `innerWidth` assertion before anything is produced, screenshots and numbers from the same page context, naming and archiving rules, multi-variant manifests, and diff triage — it produces evidence, it does not fix the UI | Whenever UI review, visual regression, or "the screenshot looks like it overflows" is involved |

**How they fit together**: `eng-workflow` owns *where information lives, in what order work runs, and when a gate blocks*. The others own *how to execute one kind of activity*. They are **referenced** from the generated `docs/WORKFLOW.md` (stages S3/S7/S6.5) rather than copied into templates — copying would create two sources of truth. `code-review` reviews a single change (including merge semantics); `doc-audit` reviews whether the document system has drifted from the repository; `eng-workflow`'s S10-R reviews accumulated decay across versions — the three complement each other. `parallel-work` owns task workspaces; `env-promotion` owns *which edge leads to production and whether a fix must be back-ported*; if a release is involved, claim the version first via `release-ops`, then open the worktree. The order is **open space → promote → claim and tag** — reversing it leaves "what is production" with two answers. `doc-audit` and `ui-baseline` are evidence-gathering tools; they are pulled in when needed and do not occupy a pipeline stage.

## Quick start

Skill bodies follow the [Agent Skills open standard](https://agentskills.io), so installing into a different assistant is just a different target directory:

```bash
# Default: WorkBuddy
./scripts/install.sh eng-workflow

# Other hosts (user level)
./scripts/install.sh eng-workflow --host claude     # Claude Code  ~/.claude/skills
./scripts/install.sh eng-workflow --host codex      # Codex CLI    ~/.agents/skills
./scripts/install.sh eng-workflow --host cursor     # Cursor
./scripts/install.sh eng-workflow --host gemini     # Gemini CLI
./scripts/install.sh eng-workflow --host copilot    # GitHub Copilot
./scripts/install.sh eng-workflow --host windsurf   # Windsurf
./scripts/install.sh eng-workflow --host trae       # Trae (auto-detects ~/.trae-cn vs ~/.trae)

# One copy serving four hosts at once (Codex / Cursor / Gemini CLI / Copilot)
./scripts/install.sh eng-workflow --host agents

# All hosts, or a specific project
./scripts/install.sh all --host all
./scripts/install.sh eng-workflow --project /path/to/your-project

# Sync several local hosts after a pull (authoritative version check included)
./scripts/sync-local.sh                                # workbuddy + trae by default
./scripts/sync-local.sh --hosts workbuddy,trae,claude

./scripts/install.sh --list-hosts                      # show every target path
```

Installed copies are static — they detach from the repo. `bash <copy>/scripts/skill_selfcheck.sh` compares the copy against upstream and exits `10` when it is behind. It only reports; it never auto-updates, because overwriting a copy would destroy local customisation.

Then generate the doc skeleton inside your own project:

```bash
python3 ~/.workbuddy/skills/eng-workflow/scripts/init_doc_system.py /path/to/your-project --name YourProject
```

`--mode lite` trims the skeleton for small tools; `--ui no` drops the whole visual-design branch for back-end/CLI/SDK projects.

## Which assistants actually work

Support is stated per host with its **verification status**, not as a flat claim:

| Host | Project-level path | Verification |
|---|---|---|
| WorkBuddy | `.workbuddy/skills/` | ✅ client-verified |
| Gemini CLI | `.agents/skills/` (preferred) / `.gemini/skills/` | ✅ client-verified |
| GitHub Copilot | `.github/skills/` → `.agents/` → `.claude/` | ✅ client-verified |
| Claude Code | `.claude/skills/` | ⚠️ installed, list not observable in non-interactive mode |
| Codex CLI | `.agents/skills/` | ⚠️ installed, list requires an authenticated session |
| Cursor | `.cursor/skills/` / `.agents/skills/` | 📄 documented |
| Windsurf | `.windsurf/skills/`, single-file export | 📄 documented |
| Trae | `.trae/skills/` (CN build: `.trae-cn/skills/`) | 📄 documented |

**A path assertion passing does not mean the client loads it.** That distinction is the whole point of the matrix in [`docs/跨工具适配矩阵.md`](./docs/跨工具适配矩阵.md), and of the evidence log in [`docs/8家实测清单.md`](./docs/8家实测清单.md), which records what was *actually observed* for each host — including the cases where the client silently skipped everything.

Hosts that can't read a directory structure (Windsurf `.windsurfrules`, Copilot instructions) get a flattened single file:

```bash
./scripts/portable.sh code-review                       # → portable-out/code-review.md
./scripts/portable.sh all --format cursor --globs "docs/**/*.md,AGENTS.md"
./scripts/portable.sh eng-workflow --max-chars 40000
```

Honest limits: a flattened file carries the methodology only. Templates and scripts cannot be inlined — a template loses its placeholders, a script becomes dead text. Correctness over completeness: the export lists what it left out instead of pretending to be whole. Size is also a real constraint — `eng-workflow` flattens to roughly 43k tokens, so it belongs on an on-demand-loading host, not an always-on one.

## Engineering properties worth knowing

This repo is maintained under its own rules, and most of its content is about *how those rules are enforced*:

- **Single source of truth.** One fact, one file. Version numbers live in exactly three places that a gate cross-checks (`VERSION` / frontmatter `metadata.version` / `CHANGELOG.md`) — and deliberately *not* in a fourth.
- **Gates over good intentions.** Four human gates that must leave a record, plus one machine gate where a red CI build blocks the pipeline outright. No `--no-verify` bypass.
- **Idempotent release.** `./scripts/release.sh repo-vX.Y.Z` converges: rerunning it never reports `already exists`, and it never moves or force-pushes an existing tag. Branch push is a separate, equally idempotent step — because tagging without pushing `main` was a real bug here.
- **Silent failures are treated as the enemy.** A wrong output path that produces no error is worse than a loud crash. `--host codex` once installed into a directory Codex never reads, with every assertion green. Each such case is now a reverse assertion and a documented trap.
- **Telemetry-free, offline.** Everything is shell and Python standard library. No network at runtime, no third-party dependencies.

```bash
./scripts/verify.sh        # structure, frontmatter, version consistency, template links
./scripts/test-release.sh  # release idempotency (local bare repo, no network)
```

## Repository layout

```
yunbian/
├── README.md / README.en.md   # overview (Chinese full / this English summary)
├── AGENTS.md                  # rules for AI agents working in this repo
├── CHANGELOG.md               # repo-level changes; the only tag↔version source
├── ROADMAP.md                 # candidate skills, P0–P3
├── docs/                      # human guide, AI guide, skill spec, host matrix, evidence log
├── skills/<name>/             # self-contained: SKILL.md + references + assets + scripts
│   ├── SKILL.md               # entry: when to use, how to use, where resources live
│   ├── references/            # methodology (the why, not just the how)
│   ├── assets/                # copyable templates, placeholders intact
│   └── scripts/               # automation
└── scripts/                   # install / verify / portable / release / push / tests
```

## Go deeper

| I want to | Read |
|---|---|
| See what it generates | [`yunbian-demo`](https://github.com/PengCheng-H/yunbian-demo) — a real 70-file `docs/` tree produced by `eng-workflow` |
| Read the human guide | [`docs/使用指南-人.md`](./docs/使用指南-人.md) *(Chinese)* |
| Read the AI guide | [`docs/使用指南-AI.md`](./docs/使用指南-AI.md) *(Chinese)* |
| Add a new skill | [`docs/新增-skill-规范.md`](./docs/新增-skill-规范.md) *(Chinese)* |
| Check host compatibility | [`docs/跨工具适配矩阵.md`](./docs/跨工具适配矩阵.md) *(Chinese)* |
| Contribute or vote on candidates | [`CONTRIBUTING.md`](./CONTRIBUTING.md) · [`ROADMAP.md`](./ROADMAP.md) · [roadmap discussion](https://github.com/PengCheng-H/yunbian/issues/1) |
| Report a vulnerability | [`SECURITY.md`](./SECURITY.md) — private channel, please don't open a public issue |

MIT licensed. Documentation is written in Chinese; this file is the English summary and is kept in sync at the level of capability and status, not word-for-word.

---

> The name is the thesis: a cabinet of scrolls is worth more than the scrolls, because someone decided where each one belongs.