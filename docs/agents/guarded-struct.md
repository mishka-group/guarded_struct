# guarded_struct: how our projects use it

This library is the tool of hard rule 13 in every Mishka repo. Read this page before you change what a block can say or what `builder/1`
answers: it is how the callers write it. How to call each part is in `usage-rules/`, one file a topic, and in the `guarded-struct*` skills.

## The rule

Hard rule 13 in full. **guarded_struct for every shape, in its advanced form**: every struct and map-shaped value, inside an Ash resource
(`GuardedStruct.AshResource`, `auto_wire true`) or outside it; never `defstruct`, a hand-made `new/1` or several small
modules for one shape. **The pattern of Mishka Automation with guarded_struct is always the preferred one** (owner,
2026-12-22): one nested shape made through `builder/1` in place of several small struct modules, so files go away. Look for
the option that says it before writing code. When a caller cannot say something here, that is a gap of this library, not a reason for a
`defstruct` there.

## In this repo

- **The targets of Spark entities** (`lib/guarded_struct/dsl/`) are `defstruct`: Spark fills them while a module compiles, before any builder
  is there. The same goes for what the library needs to build itself.
- **Errors** are Splode exceptions (`lib/guarded_struct/errors/`).
- **Example modules for tests** are guarded modules in `test/support/fixtures/`. Add a field to one that fits before you write a new module.

## How the callers use it

| They have | They write | So we keep |
|---|---|---|
| the options of a function | `authorized_fields: true`, `derives:` on each field | an unknown key is an error with the key's name |
| a fixed map of an Ash resource | `guardedstruct do auto_wire true … end` with a `sub_field` for the map | plain maps at every depth, and updates that stay atomic |
| a record in a record, a list of them | `sub_field`, with `structs: true` for the list | one module for each, a `t()` that links them |
| settings that differ by kind | `conditional_field` with a `validator:` and a `hint:` on each child | the hint in the error |
| a free map from outside | `dynamic_field` | its keys never become atoms |
| a rule over several fields | `main_validator` | it runs before the `derives:` of the fields, on the values as given |
| rules an admin picks at runtime | `GuardedStruct.Validate.run/2` with a derive string their code writes | a string that does not parse answers `:bad_parameters`, and never raises |
| a rule used in many places | a derive extension | the op checked while compiling |
| the contract of a plugin | a block with a `callback` | the same rules for each plugin module |
| words in the reader's language | `use GuardedStruct.Messages` with their Gettext | every text a callback, none written in place |

Two public modules to read: `mishka_slug/lib/mishka_slug/options.ex` (the options of a function) and
`mishka_cms_core/lib/mishka_cms_core/runtime/resources/page.ex` (inside a resource).

## What they lean on

1. `builder/1` answers `{:ok, struct}` or `{:error, list}`, and each error has `field`, `action` and `message`. A page puts the message at its
   field, so a `field` or an `action` that changes breaks a form.
2. A main validator gets only the keys the input has: a missing key is not there with its default.
3. A `sub_field` with `default: %{}` is built only when its key was sent.
4. A derive string is code: its operands are evaluated. Nothing here may make it easy to put a visitor's text into one.
5. `url` and `email` ask DNS when they check; `email_r` does not.
6. A module that uses us compiles with no warning, with or without Ash and the other optional packages.

Change one of these only with a line in `CHANGELOG.md`, in `usage-rules/` and in the skill of the topic, and after a look at the callers
(`.claude/skills/blast-radius/SKILL.md`).
