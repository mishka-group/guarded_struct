---
name: verify
description: See a change to Guarded Struct working in a project that uses it, not only in its own suite. Use it after a change to a public function, an option, a DSL, an error or a mix task and before saying it works, or when someone asks to run, try, check or show it.
---

# See it work

A green suite says the code does what its tests ask. This says a project can use it.

## 1. Try it as a caller

For one function or a DSL, a script is enough. Run it outside this folder, so only what the package ships is there:

```elixir
Mix.install([{:guarded_struct, path: "<the path of this checkout>"}])

# the example of the docs of what you changed, then the same with a wrong input
```

For a mix task, make a new project in a temporary folder, add this checkout as a `path:` dependency, and run the task twice: the
second run changes nothing.

What else shows it at work:

- The Livebook `guidance/guarded-struct.livemd` runs every feature: "Run all".
- For the Ash part, add `{:ash, "~> 3.42"}` to the script and use a resource with `Ash.DataLayer.Ets`: create, update and bulk update.
- For a change of types or docs, run `mix docs` in a project with a guarded module and read the page of its `t()`.

## 2. Try it wrong

An empty input, a wrong type, an option that does not exist, a dependency that is not there. The error says what to do, in words of
the caller and not of our code.

## 3. Try who already uses it

When what others call has changed: compile one Mishka repo that uses it against this checkout (`docs/STRUCTURE.md` says who), and run its
tests of that part. Leave no local line behind in that repo.

## 4. Show it

The script and what it printed, the wrong inputs and their errors, the repo you compiled against it, and what you did not try.
