# Reviewing a change to Guarded Struct

For a person or an agent who reviews. The rules a change follows are in [AGENTS.md](../AGENTS.md).

## Important

Report these first, and hold the change for them:

- **A caller breaks with no warning**: a public function, an option, a DSL word, an error or a generated file that changed
  shape and has no line in `CHANGELOG.md`.
- **An input from outside is trusted**: an atom made from it, a path, a template or HTML built from it, a size with no limit.
- **A failure is taken for a yes**: a check that answers `:ok` when it could not run.
- **A secret or personal data is written down**: in a log, an error, telemetry, or the state of a process, which a crash logs whole.
- **It works only in the CMS**: a name of the CMS, a site or an extension in the code; an optional dependency used where it may be missing.
- **A value that was not checked comes out as `{:ok, _}`**: an op that is skipped, a sanitizer that failed and left the raw value, a nested
  value of the wrong shape.
- **An atom is made from input**, or a derive string is built from it: its operands are evaluated.
- **The struct and the Ash resource answer differently** to the same block, or an atomic update differs from a plain one.
- **What a compile error should say comes at runtime**: a bad `derives:` string or option that builds.
- **A module using us compiles with a new warning**, or needs an optional package it does not have.

## How

- Each finding names the file and line, the input that breaks it, and what the caller then sees; a rule of
  `AGENTS.md` or of the `mishka-code-design` skill is named by its number or heading.
- A claim you could not confirm is a question.
- Skip: generated files, copied skills in `.claude/skills/`, what `mix ci` checks, `mix.lock` and `dependency-rules.md`.
- At most five remarks on style, after everything else.
- Nothing important found is a good review: say what you checked.
