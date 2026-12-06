defmodule GuardedStruct.Contract do
  @moduledoc """
  A contract is a guardedstruct block with at least one `callback`: the shape of what a plugin
  module declares, plus the functions it must define. It replaces a hand-written behaviour whose
  callbacks mostly return constants (a key, a label, a colour) and a registry that reads them one
  by one.

      defmodule MyApp.CardClass do
        use GuardedStruct

        guardedstruct gettext: MyApp.Gettext do
          field :key, String.t(), enforce: true, derives: "validate(string, max_len=80)"
          field :label, String.t(), enforce: true, translate: true
          field :tone, atom(), enforce: true, derives: "validate(enum=Atom[amber::rose])"

          sub_field :confirm, struct() do
            field :title, String.t(), enforce: true, translate: true
            field :ok, String.t(), enforce: true, translate: true
          end

          callback :claims?, [facts :: map()], boolean()
        end
      end

      defmodule MyApp.CardClasses.Risk do
        use MyApp.CardClass,
          key: "risk",
          label: "Risky action",
          tone: :rose,
          confirm: %{title: "Approve this risky action?", ok: "Yes, do it"}

        @impl true
        def claims?(%{risky: true}), do: true
        def claims?(_facts), do: false
      end

      MyApp.CardClasses.Risk.info()
      # => %MyApp.CardClass{key: "risk", label: "Risky action", tone: :rose, confirm: %{...}}

  ## What the contract module gets

  - A `@callback` for each `callback`, and `@optional_callbacks` for the `optional: true` ones.
  - `@callback info() :: t()`: the using module's values.
  - `__using__/1`: the using module becomes an implementation (`@behaviour`), its options are
    built with the contract's `builder/1` while it compiles (a value the derives refuse is a
    `CompileError` that names the field), and it gets `info/0`, overridable (`super/0` gives the
    translated values). Elixir's behaviour check warns about a callback it does not define.
  - The code the block's `using: {module, function}` returns, given the `use` options as written,
    when it names one: a contract whose plugins are also something else (a `Jido.Action`, a
    `Phoenix.Component`) adds that `use` there, so a plugin still writes one line.
  - `__contract_values__/0` on the using module: the built struct as written, untranslated, a
    constant. A registry that matches a module by its key reads it, so a lookup runs no gettext.

  ## Text

  A field with `translate: true` holds words a person reads. A literal string given for it is
  wrapped in `Gettext.Macros.gettext_noop_with_backend/2` with the block's `gettext:` backend, so
  `mix gettext.extract` finds it in the using module, and `info/0` returns it translated with
  `Gettext.dgettext/3` in the default domain, in the caller's locale. Fields inside a `sub_field`
  (and lists of them, `structs: true`) and in a `conditional_field`'s branches work the same. Gettext is the using project's dependency:
  this module only writes the calls.
  """

  @doc """
  The code `use Contract, opts` expands to. `opts` is the keyword list as written in the using
  module.
  """
  @spec using(module(), Macro.t()) :: Macro.t()
  def using(contract, opts) when is_list(opts) do
    %{gettext: backend, translate: paths} = facts = contract.__contract__()
    marked = mark(opts, paths, backend)

    quote do
      unquote(require_gettext(backend))
      unquote(extra(facts[:using], opts))
      @behaviour unquote(contract)
      @__guarded_contract_info__ GuardedStruct.Contract.build!(
                                   unquote(contract),
                                   unquote(marked),
                                   __ENV__
                                 )

      @doc false
      def __contract_values__, do: @__guarded_contract_info__

      @impl unquote(contract)
      def info, do: unquote(info_body(backend, paths))

      defoverridable info: 0
    end
  end

  def using(contract, opts) do
    raise ArgumentError,
          "use #{inspect(contract)} takes a keyword list written in place, got: " <>
            Macro.to_string(opts)
  end

  @doc """
  Builds the using module's options with the contract's `builder/1`, or raises a
  `CompileError` at the `use` line that names each refused field.
  """
  @spec build!(module(), keyword(), Macro.Env.t()) :: struct()
  def build!(contract, opts, %Macro.Env{} = env) do
    case contract.builder(Map.new(opts)) do
      {:ok, info} ->
        info

      {:error, errors} ->
        raise CompileError,
          file: env.file,
          line: env.line,
          description:
            "#{inspect(env.module)} does not fit #{inspect(contract)}: #{inspect(errors)}"
    end
  end

  @doc """
  Applies `translate` to the text at each of `paths` in `info`: a path is the field names from
  the top, through `sub_field`s; a list of sub_field structs is walked item by item, and a `nil`
  is left alone.
  """
  @spec translate(struct(), [[atom()]], (String.t() -> String.t())) :: struct()
  def translate(info, paths, translate) when is_function(translate, 1) do
    Enum.reduce(paths, info, &at(&2, &1, translate))
  end

  defp at(nil, _path, _translate), do: nil
  defp at(list, path, translate) when is_list(list), do: Enum.map(list, &at(&1, path, translate))
  defp at(text, [], translate) when is_binary(text), do: translate.(text)
  defp at(other, [], _translate), do: other

  defp at(%{} = map, [key | rest], translate) when is_map_key(map, key),
    do: Map.update!(map, key, &at(&1, rest, translate))

  defp at(other, _path, _translate), do: other

  defp extra(nil, _opts), do: nil
  defp extra({module, function}, opts), do: apply(module, function, [opts])

  defp require_gettext(nil), do: nil
  defp require_gettext(_backend), do: quote(do: require(Gettext.Macros))

  defp info_body(nil, _paths), do: quote(do: @__guarded_contract_info__)
  defp info_body(_backend, []), do: quote(do: @__guarded_contract_info__)

  defp info_body(backend, paths) do
    quote do
      GuardedStruct.Contract.translate(
        @__guarded_contract_info__,
        unquote(paths),
        &Gettext.dgettext(unquote(backend), "default", &1)
      )
    end
  end

  defp mark(opts, _paths, nil), do: opts
  defp mark(opts, paths, backend), do: Enum.reduce(paths, opts, &mark_path(&2, &1, backend))

  defp mark_path(text, [], backend) when is_binary(text),
    do: quote(do: Gettext.Macros.gettext_noop_with_backend(unquote(backend), unquote(text)))

  defp mark_path(ast, [], _backend), do: ast

  defp mark_path({:%{}, meta, pairs}, path, backend),
    do: {:%{}, meta, mark_path(pairs, path, backend)}

  defp mark_path(list, [key | rest] = path, backend) when is_list(list) do
    Enum.map(list, fn
      {^key, value} -> {key, mark_path(value, rest, backend)}
      {:%{}, _meta, _pairs} = item -> mark_path(item, path, backend)
      other -> other
    end)
  end

  defp mark_path(ast, _path, _backend), do: ast
end
