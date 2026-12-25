# Guardrails

The full gate is `mix ci` (it runs in the test env; the steps are the `ci` alias of `mix.exs`). CI on GitHub (`.github/workflows/ci.yml`)
runs the same checks as separate jobs through the shared Mishka workflow (see `.claude/skills/mishka-ci/`); `mix spark.formatter --check` is in
`mix ci` alone. No rule a tool holds is repeated in `AGENTS.md`.

One-time per clone: `git config core.hooksPath .githooks`.

| Step | Tool | Catches |
|---|---|---|
| Dangerous git | `.claude/hooks/block-dangerous-git.sh` | push, hard reset, clean, forced branch delete by an agent. It matches text: the rule is what holds |
| Not to be undone | `permissions` in `.claude/settings.json` | a forced push, a lost stash, a Hex release, a read of a `.env` file; a PR merge asks |
| Commit hook | `.githooks/pre-commit` | format and `credo --strict` on staged files |
| Push hook | `.githooks/pre-push` | says how far the branch is behind `master`, and that code changed with no test; it never stops a push |
| Audit | `mix hex.audit`, `mix deps.audit`; in CI also `mix deps.unlock --check-unused` | retired or vulnerable packages, unused locks |
| Audit, daily | `.github/workflows/hex-audit.yml` | an advisory published after the package was locked |
| Compile | `mix compile --warnings-as-errors` | every warning |
| Format | `mix format --check-formatted` | style drift, and deprecated syntax (`migrate: true` in `.formatter.exs`) |
| Spark DSL | `mix spark.formatter --check`, `mix spark.cheat_sheets --check` | stale `locals_without_parens`, stale DSL cheat sheets |
| Lint | `mix credo --strict` (with `ex_slop` and `jump_credo_checks`, `.credo.exs`) | bugs, smells, patterns written by habit |
| Patterns | `mix guarded_struct.credence` (`test/support/mix/tasks/`) | code that works but is written the slow or roundabout way |
| Security | `mix sobelow --config` (`.sobelow-conf`) | unsafe code and config |
| Types | `mix dialyzer` | wrong shapes |
| Copies | `mix ex_dna --max-clones 0` | copied code |
| Tests | `mix test`; in CI with `--warnings-as-errors` | behaviour |
| Licenses | `reuse lint` by hand; no workflow runs it | a new file with no SPDX header or entry; the older source files have none yet (`TODO.md`) |

**What the first two rows do not hold.** Both match the text of a command, not what it does: a script, an
alias or `git -C <dir> push --force` passes, and an `Edit`
rule does not see a program that writes the file itself, nor a `Read` rule a `grep -r` or a script that prints it. They stop a slip. What must hold whoever runs
it needs branch protection on GitHub. A command that is refused goes to the owner, never to another
spelling. The settings count only in a session started at the root of this repo.

## Project checks

Rules no general tool knows become tests here. A `FRICTION.md` row seen twice becomes one.

| Check | Where | Catches |
|---|---|---|
| The files for agents are true | `test/guarded_struct/agent_files_test.exs` | a hard rule taken out, renamed or renumbered; a page under `docs/` the index cannot reach, an ADR missing from the list or a heading, a number used twice, a link or path to nothing; `AGENTS.md` over 2,600 words, a page of `docs/principles/` over 600 or without its line |
| The pipeline holds for any input | `test/property/`, `test/parser_property_test.exs` | an input, a nesting, two processes at once or an atomic update that breaks the builder or the parser |
| A derive that cannot be run is refused | `test/op_param_validator_test.exs`, `test/sanitize_fail_closed_test.exs` | a bad parameter that compiles; a sanitizer that lets a value through when it fails |
| An optional package may be missing | `test/optional_packages_test.exs` | an op that crashes, and does not name the package to add |
| The installer writes what it says | `test/mix/tasks/guarded_struct.install_test.exs` | the `lint` alias, the config line or the notice missing |
