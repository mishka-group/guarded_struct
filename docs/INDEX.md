# Guarded Struct: handbook index

Short pages for people and agents. A page that is not reachable from here fails
`test/guarded_struct/agent_files_test.exs`.

## The rules

| Page | Holds |
|---|---|
| [../AGENTS.md](../AGENTS.md) | the agent rules |
| [the `mishka-code-design` skill](../.claude/skills/mishka-code-design/SKILL.md) | how Mishka code is written |
| [the `verify` skill](../.claude/skills/verify/SKILL.md) | see a change working in a project that uses it |
| [the `guarded-struct` skill](../.claude/skills/guarded-struct/SKILL.md) | the whole library on one page |
| [the `guarded-struct-dsl` skill](../.claude/skills/guarded-struct-dsl/SKILL.md) | the block, its fields and the module it makes |
| [the `guarded-struct-derive` skill](../.claude/skills/guarded-struct-derive/SKILL.md) | the `derives:` string and its ops |
| [the `guarded-struct-conditional` skill](../.claude/skills/guarded-struct-conditional/SKILL.md) | `conditional_field` |
| [the `guarded-struct-api` skill](../.claude/skills/guarded-struct-api/SKILL.md) | `builder`, `Validate`, `Diff`, `Info`, telemetry, errors |
| [the `guarded-struct-extensions` skill](../.claude/skills/guarded-struct-extensions/SKILL.md) | custom ops |
| [the `guarded-struct-ash` skill](../.claude/skills/guarded-struct-ash/SKILL.md) | inside an Ash resource |
| [STRUCTURE.md](STRUCTURE.md) | all our repos and what each is for, and the tree of this one |
| [REVIEW.md](REVIEW.md) | what matters in a review here |
| [contracts.md](contracts.md) | fixed shapes: landing, report, commit, PR, issue, handoff |
| [guardrails.md](guardrails.md) | every check, what runs it and what it catches |
| [../dependency-rules.md](../dependency-rules.md) | for links to the usage rules of the dependencies; none yet |
| [../usage-rules.md](../usage-rules.md), `usage-rules/` | for who builds on Guarded Struct, one topic a page |
| [../GLOSSARY.md](../GLOSSARY.md) | the words this project uses |
| [../FRICTION.md](../FRICTION.md) | the guesses log |
| [../TODO.md](../TODO.md) | known gaps |
| [../SECURITY.md](../SECURITY.md) | how to report a security problem |
| [../README.md](../README.md) | what a person gets |

## Principles

[principles/README.md](principles/README.md): how we write Elixir in any project, one topic a page: simplicity, libraries, style, data,
errors, processes, telemetry, testing and performance.

## Guides

| Guide | About |
|---|---|
| [agents/working.md](agents/working.md) | clones, tests, code to copy, known gaps |
| [agents/guarded-struct.md](agents/guarded-struct.md) | how our projects shape data with this library |
| [agents/generators.md](agents/generators.md) | Igniter, macros, DSLs |
| [agents/testing.md](agents/testing.md) | the test harness, and how a kit is built |
| [agents/domain.md](agents/domain.md) | glossary and decisions, how to use them |
| [agents/issue-tracker.md](agents/issue-tracker.md) | GitHub issues |
| [agents/triage-labels.md](agents/triage-labels.md) | labels |

## Decisions, guides, history

- [adr/README.md](adr/README.md): the decisions; the template is [adr/adr-template.md](adr/adr-template.md).
- [artifacts/README.md](artifacts/README.md): illustrated guides; none yet.
- [handoffs/README.md](handoffs/README.md): how a handoff is written; none yet.
