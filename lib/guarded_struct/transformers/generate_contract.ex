defmodule GuardedStruct.Transformers.GenerateContract do
  @moduledoc false

  # A block with at least one `callback` is a contract (`GuardedStruct.Contract`): this writes
  # its `@callback`s, `info/0`'s callback, `__contract__/0` and the `__using__/1` its plugins
  # call. A contract is a plain module with its own `builder/1`, so an Ash resource or a block
  # that moves its struct with `module:` cannot be one, and text to translate needs a contract
  # and a backend: those mistakes stop the build here. A `conditional_field`'s branches share its
  # name, so their translate paths are its own.

  use Spark.Dsl.Transformer

  alias GuardedStruct.Dsl.{Callback, ConditionalField, Field, SubField}
  alias GuardedStruct.Transformers.Codegen
  alias Spark.Dsl.Transformer

  @impl true
  def after?(GuardedStruct.Transformers.GenerateBuilder), do: true
  def after?(_), do: false

  @impl true
  def transform(dsl_state) do
    facts = facts(dsl_state)

    case {problem(facts), facts.callbacks} do
      {{path, message}, _callbacks} -> {:error, dsl_error(facts.module, path, message)}
      {nil, []} -> {:ok, dsl_state}
      {nil, callbacks} -> {:ok, Transformer.eval(dsl_state, [], contract_ast(facts, callbacks))}
    end
  end

  defp facts(dsl_state) do
    %{
      module: Transformer.get_persisted(dsl_state, :module),
      ash?: GuardedStruct.AshResource in Transformer.get_persisted(dsl_state, :extensions, []),
      moved?: Transformer.get_option(dsl_state, [:guardedstruct], :module) != nil,
      gettext: Transformer.get_option(dsl_state, [:guardedstruct], :gettext),
      using: Transformer.get_option(dsl_state, [:guardedstruct], :using),
      callbacks:
        dsl_state
        |> Transformer.get_entities([:guardedstruct])
        |> Enum.filter(&is_struct(&1, Callback)),
      translate: dsl_state |> Codegen.field_entities() |> translate_paths([])
    }
  end

  defp translate_paths(entities, prefix) do
    entities
    |> Enum.flat_map(fn
      %Field{translate: true, name: name} -> [Enum.reverse([name | prefix])]
      %SubField{name: name} = sub -> translate_paths(children(sub), [name | prefix])
      %ConditionalField{} = conditional -> translate_paths(children(conditional), prefix)
      _entity -> []
    end)
    |> Enum.uniq()
  end

  defp children(parent), do: parent.fields ++ parent.sub_fields ++ parent.conditional_fields

  defp problem(%{ash?: true, callbacks: [%Callback{name: name} | _]}),
    do:
      {[:callback, name],
       "an Ash resource cannot be a contract: move the callbacks to a plain module"}

  defp problem(%{ash?: true, translate: [path | _]}),
    do:
      {[:field | path], "`translate` works only in a contract, a plain module with a `callback`"}

  defp problem(%{moved?: true, callbacks: [%Callback{name: name} | _]}),
    do: {[:callback, name], "a contract cannot set `module:`: its own module is the struct"}

  defp problem(%{callbacks: [], using: {_module, _function}}),
    do: {[:using], "`using` works only in a contract: add a `callback` to the block"}

  defp problem(%{callbacks: [], translate: [path | _]}),
    do: {[:field | path], "`translate` works only in a contract: add a `callback` to the block"}

  defp problem(%{gettext: nil, translate: [path | _]}),
    do: {[:field | path], "a `translate: true` field needs the block's `gettext:` backend"}

  defp problem(%{callbacks: callbacks}) do
    with nil <- Enum.find(callbacks, &(&1.name == :info)),
         nil <- duplicate(callbacks) do
      nil
    else
      %Callback{name: :info} -> {[:callback, :info], "`info/0` is written by the contract itself"}
      %Callback{name: name} -> {[:callback, name], "callback `#{name}` is declared twice"}
    end
  end

  defp duplicate(callbacks) do
    callbacks
    |> Enum.group_by(&{&1.name, length(&1.args)})
    |> Enum.find_value(fn {_key, list} -> match?([_, _ | _], list) and hd(list) end)
  end

  defp contract_ast(facts, callbacks) do
    contract = Map.take(facts, [:gettext, :translate, :using])

    optional =
      for %Callback{optional: true, name: name, args: args} <- callbacks, do: {name, length(args)}

    quote do
      unquote_splicing(Enum.map(callbacks, &callback_ast/1))
      @optional_callbacks unquote(optional)

      @doc "Built once when the implementing module compiles; `translate` fields come back in the caller's locale."
      @callback info() :: t()

      @doc false
      def __contract__, do: unquote(Macro.escape(contract))

      defmacro __using__(opts), do: GuardedStruct.Contract.using(__MODULE__, opts)
    end
  end

  defp callback_ast(%Callback{name: name, args: args, returns: returns, doc: nil}) do
    quote do
      @callback unquote(name)(unquote_splicing(args)) :: unquote(returns)
    end
  end

  defp callback_ast(%Callback{doc: doc} = callback) do
    quote do
      @doc unquote(doc)
      unquote(callback_ast(%{callback | doc: nil}))
    end
  end

  defp dsl_error(module, path, message) do
    Spark.Error.DslError.exception(
      message: message,
      path: [:guardedstruct | path],
      module: module
    )
  end
end
