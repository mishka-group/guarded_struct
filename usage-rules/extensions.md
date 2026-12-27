# Custom derive extensions — `use GuardedStruct.Derive.Extension`

Add project-specific `sanitize(<op>)` / `validate(<op>)` atoms via a Spark DSL.

```elixir
defmodule MyApp.Derives do
  use GuardedStruct.Derive.Extension

  derives do
    validator :slug, fn input ->
      is_binary(input) and Regex.match?(~r/^[a-z0-9-]+$/, input)
    end

    sanitizer :slugify, fn input when is_binary(input) ->
      input |> String.downcase() |> String.replace(~r/[^a-z0-9-]+/u, "-")
    end
  end
end
```

The extension module exposes:

* `__validators__/0`, `__sanitizers__/0` — atom lists for compile-time checks.
* `__validate__(op, input, field)` — runtime dispatcher; returns `:__not_found__` when the op isn't declared.
* `__sanitize__(input, op)` — runtime dispatcher (pipe-friendly arg order).
* `__derive_extension__?/0` — `true`, so the registry filter accepts it.

## Registering an extension

### Global (Application config)

```elixir
# config/config.exs
config :guarded_struct, derive_extensions: [MyApp.Derives]
```

Resolved at boot, cached in `:persistent_term`. Invalidates automatically when
the config changes; call `GuardedStruct.Derive.Extension.clear_cache/0` from
test setup if you mutate the env at runtime.

### Per-module

```elixir
use GuardedStruct, derive_extensions: [MyApp.Derives]
# or compose with global config:
use GuardedStruct, derive_extensions: [MyApp.Derives, :config]
```

Resolution rules:

| Opt | Result |
|---|---|
| `nil` | Global only. |
| `[]` | No extensions (opt-out). |
| `[A, B]` | `[A, B]` only — global ignored. |
| `[:config, A]` | global ++ `[A]` (global wins on op-name collisions). |
| `[A, :config]` | `[A]` ++ global (A wins). |
| `[A, :config, B]` | `[A]` ++ global ++ `[B]`. |

Extension ops work wherever a built-in op does, including inside the op lists
of `either=[...]`, `each=[...]` and `optional=[...]`. The compile-time check of
those lists knows the ops of the extensions the module resolves to; an op that
no extension (and no built-in) declares is a `Spark.Error.DslError`.

## Validator return contract

The function passed to `validator/2` may return:

* `true` — input passes, value unchanged.
* `false` — input fails with a generic message.
* `{:error, field, action, message}` — explicit error.
* Any other value — used as the *coerced output* (replaces the input).

## Sanitizer return contract

Return value replaces the input. Sanitizers run before validators. A sanitizer
that raises fails the field with a `:sanitize` error instead of keeping the
input, and the exception is logged with its stacktrace.

## Saying what an op does

`describe:` gives an op its words, for a schema or a help text that lists what a field does:

```elixir
sanitizer :shop_html, &MyApp.Scrubber.scrub/1, describe: "script, style and iframe removed"
validator :sku, &MyApp.Sku.valid?/1, describe: %{say: "a stock number", pattern: "^[A-Z]{2}-[0-9]+$"}
```

`GuardedStruct.Info.describe(kind, op, modules)` answers it (`%{say: "script, style and iframe removed"}`), and
every built-in op's own. A `sanitize_derive` or `validate_derive` module says it with an optional
`describe(kind, op)` that answers words, a map, or `nil`.

## Compile-time shadow warning

Declaring `validator :string` / `sanitizer :trim` shadows a built-in. The
Codegen transformer returns `{:warn, dsl_state, warnings}` from its
`transform/1` callback so the message reaches the user through Spark's own
diagnostic channel and points at the offending entity's source line. The
internal Derive registry decides what counts as built-in.
