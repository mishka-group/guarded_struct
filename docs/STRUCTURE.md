# The map: our repos, and where a file goes

Two questions: **which repo** holds the thing, and **which folder** of this one. Read it before you add a file, a folder or a
dependency, and before you write something another repo may have already.

## The repos

All on `https://github.com/mishka-group/<name>`. To read one: a sibling checkout (`../<name>`) first, then `deps/<name>`, then GitHub.

| Repo | What it is for | Go there when |
|---|---|---|
| **The CMS** | | |
| `mishka_cms` | the Phoenix app that people run: config, installed extensions, demo image, the shared CI workflows | wiring an extension in, CI |
| `mishka_cms_core` | the engine: sites (tenants), accounts, permissions, settings, runtime pages and components, translations, mail, notifications, jobs | anything every extension needs; the reference for patterns |
| `mishka_cms_builder` | the visual editor of pages, layouts and components | the canvas, its panels, drag and drop |
| **Extensions of the CMS** | | |
| `mishka_blog` | posts, bloggers, comments, ratings, feeds | the reference for an extension |
| `mishka_document` | versioned docs in many languages, with reviews | the reference for an extension |
| `mishka_automation` | workflows, AI models and agents, MCP, channels, knowledge | anything with AI: other extensions ask it |
| `mishka_commerce` | the shop: products, stock, carts, orders | selling; still being built |
| `mishka_cms_migration` | brings a WordPress site into the CMS | imports from another system |
| `mishka_cms_auth_google`, `_github`, `_slack`, `_discord` | one sign-in provider each, as a plugin | the smallest real examples of a plugin |
| **Libraries, usable without the CMS** | | |
| `mishka_installer` | plugins, events and hooks | an extension point |
| `mishka_gervaz` | admin tables and forms as a DSL on Ash resources | a table, a form, a field type, an error a person sees |
| `guarded_struct` | structs with validation, sanitizing and nesting | the shape of an input, an option or an answer |
| `mishka_pay` | payments: Stripe, PayPal, more as plugins | any payment; the model for a package's `mix ci`, `AGENTS.md` and test kit |
| `mishka_slug` | slugs that keep the script of the language | an address made from a title |
| `mishka_chelekom` | UI components for Phoenix and LiveView | a component; also how we write Igniter tasks |

Private repos are not listed here, since this page may stand in a public one.

### Who depends on whom

```
guarded_struct
  ├─ mishka_installer ── mishka_pay
  ├─ mishka_slug
  └─ mishka_chelekom
mishka_gervaz

mishka_cms_core          uses installer, guarded_struct, gervaz, slug; so do most extensions
  ├─ mishka_cms_builder
  ├─ mishka_cms_auth_*
  └─ the extensions      blog, document, automation, migration; commerce also uses pay
        └─ mishka_cms    the host; ships with the builder, blog, document and the sign-ins
```

A dependency points up in this tree, never down: the core knows no extension, and a library knows no CMS. What two extensions
share goes into the core or a library. One extension reaches another as an optional dependency only: through its events, or with
modules that are compiled only when the other one is there. Such optional ones today: automation knows the builder, migration the blog.

## This project

```
guarded_struct/
├── AGENTS.md                    the rules, read first; CLAUDE.md, GEMINI.md, .cursorrules only point to it
├── README.md                    what a person gets, how to install
├── GLOSSARY.md                  one word for one idea
├── FRICTION.md  TODO.md         what an agent had to guess; the known gaps
├── CHANGELOG.md  SECURITY.md
├── usage-rules.md, usage-rules/ for who builds on this package; ships with it
├── dependency-rules.md          for links to the rules of the dependencies; none yet
├── mix.exs                      plain requirements; the pinned Spark extension list; the `ci`, `lint` and `cheat` aliases
│
├── lib/
│   ├── guarded_struct.ex        `use GuardedStruct`: the Spark DSL and what the module gets
│   ├── messages.ex              GuardedStruct.Messages: every error text, each one a callback
│   ├── guarded_struct/
│   │   ├── dsl.ex, dsl/         the section, its entities and their targets
│   │   ├── transformers/        make the code: derives and core keys parsed, builder, sub_field modules, contract, Ash
│   │   ├── verifiers/           warn after compiling: a validator or auto function that is missing, cycles, a replaced module
│   │   ├── runtime.ex           what `builder/1` runs
│   │   ├── derive/              the `derives:` string: parser, checks, built-in ops, custom ops (extension.ex, extension/)
│   │   ├── ash_resource.ex, ash_resource/   the same DSL in an Ash resource, and its change
│   │   ├── contract.ex          a block with a `callback`: the contract of a plugin module
│   │   ├── validate.ex, diff.ex, info.ex   check one value, compare two structs, read a module's fields
│   │   ├── errors.ex, errors/   the errors as Splode exceptions
│   │   ├── typedoc.ex, moduledoc.ex   the types and docs a module gets
│   │   └── helper/extra.ex      small helpers for structs and validators
│   └── mix/tasks/guarded_struct.install.ex   the Igniter installer
├── documentation/dsls/          DSL cheat sheets, made by `mix spark.cheat_sheets`; never edited by hand
├── guidance/guarded-struct.livemd   a Livebook that runs every feature; ships with the package
├── config/                      only to run and test this repo alone
├── test/
│   ├── <topic>_test.exs         flat, one file a topic; mix/tasks/ for the installer
│   ├── fixtures/, property/     tests of the shared example modules; property tests
│   ├── support/                 those modules (fixtures/), an Ash domain and resources, validators, the Credence task
│   └── guarded_struct/agent_files_test.exs   keeps the files for agents true
│
├── docs/
│   ├── INDEX.md                 every page, start here
│   ├── STRUCTURE.md             this page
│   ├── principles/              how we write Elixir in any project
│   ├── agents/                  how it is done here, one topic a page
│   ├── adr/                     decisions, with their reasons
│   ├── artifacts/  handoffs/    illustrated guides; work passed on
│   └── REVIEW.md  contracts.md  guardrails.md
├── .claude/
│   ├── skills/                  the steps of a job
│   ├── hooks/                   stops commands that lose work
│   └── settings.json            what an agent may do
├── .github/                     CI and release, thin callers of the shared workflows, and small ones of its own
├── .githooks/                   the check before a commit, the notes before a push
└── LICENSES/  REUSE.toml        the licence of each file
```

## Where does it go?

| You have | It goes to |
|---|---|
| a new option of a field or the section | `dsl.ex` and the target in `dsl/`, the transformer or `runtime.ex` that reads it, `Info`, `usage-rules/dsl.md` |
| a built-in derive op | `derive/registry.ex`, `derive/sanitizer_derive.ex` or `derive/validation_derive.ex`, its text in `lib/messages.ex`, `usage-rules/derive.md` |
| an op one project needs | that project, as a `GuardedStruct.Derive.Extension` |
| a check of what a person wrote in the DSL | a transformer when it must stop the build, a verifier when it needs other modules compiled |
| what only Ash needs | `ash_resource/` |
| code one part uses | that part's `__` folder |
| code two parts use | the closest folder that holds both; the table of helpers has the details |
| a rule for agents | the page of its topic; one line in `AGENTS.md` only when every task needs it |
| a reason somebody will ask for | a decision in `adr/` |

How a folder with `__` names its module, the rules for helpers, and the trees of the core, the builder and the host: the
`mishka-code-design` skill, `references/structure.md`. This library has no such folder yet; its one helper module is `lib/guarded_struct/helper/extra.ex`.
