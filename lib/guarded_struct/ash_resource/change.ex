# Ash is a dependency of the user's app, not of guarded_struct: every `Ash.*` call goes
# through `apply/3` so this module compiles without undefined-module warnings when the
# user's deps have no Ash.
# credo:disable-for-this-file Credo.Check.Refactor.Apply
defmodule GuardedStruct.AshResource.Change do
  @moduledoc """
  An `Ash.Resource.Change` module that plugs `__guarded_change__/1` into the
  Ash changeset pipeline.

  ## Usage

  ### Manual wiring

      defmodule MyApp.User do
        use Ash.Resource, extensions: [GuardedStruct.AshResource]

        guardedstruct do
          field :email, :string, derives: "sanitize(trim, downcase) validate(email_r)"
        end

        changes do
          change GuardedStruct.AshResource.Change
        end
      end

  ### Auto-wiring

  Set `auto_wire: true` on the `guardedstruct` section and the change is
  injected automatically — no `changes do ... end` block needed.

  ## Atomic mode

  `atomic/3` runs the GuardedStruct pipeline in Elixir on the plain
  literal values Ash placed in `changeset.attributes` and
  `changeset.atomics`, then returns `{:atomic, sanitized_map}` — the
  shape Ash uses to substitute pre-computed values into the single SQL
  statement. The action stays atomic (one UPDATE, no extra round-trip)
  and the persisted value is the sanitized one.

  This means sanitize / validate / derive / `auto:` MFAs / custom
  `Derive.Extension` ops all work in atomic mode. The only blocker is
  when the user explicitly provides an `Ash.Expr` for a field via
  `Ash.Changeset.atomic_update/3`:

      Ash.Changeset.atomic_update(record, :counter, expr(counter + 1))

  In that case we can't sanitize a value we won't know until the SQL
  evaluates, so `atomic/3` returns `{:not_atomic, reason}` and Ash
  falls back to the imperative path. This is rare in practice — 99% of
  changesets pass plain literals.

  No `require_atomic? false` flag is needed on update / destroy actions.

  ## What the change writes

  Both paths set again only the guarded fields whose value the pipeline
  changed or filled in. Every other attribute stays as the action set it,
  in `changeset.attributes` or in `changeset.atomics`, so an action's own
  `change atomic_update(:token, expr(nil))` still clears `:token` on a
  record whose loaded copy already holds `nil`.

  ## Bulk operations

      Ash.bulk_create(input_list, MyApp.User, :create,
        return_records?: true,
        return_errors?: true
      )

  `Ash.bulk_update/3` also works — `strategy: :atomic` (the default) uses
  our atomic pattern; `strategy: :stream` uses the imperative `change/3`
  path. Both produce identical results.
  """

  # The functions Ash reads from a change module, the ones `use Ash.Resource.Change`
  # generates. They are written by hand because Ash is not a compile dependency of
  # GuardedStruct, so the macro is not there when this module compiles.
  def has_change?, do: true
  def has_batch_change?, do: true
  def has_before_batch?, do: false
  def has_after_batch?, do: false
  def atomic?, do: true

  @doc false
  def init(opts), do: {:ok, opts}

  @doc false
  def batch_callbacks?(_, _, _), do: true

  @doc """
  The `Ash.Resource.Change` callback for the non-atomic / regular-change
  path. Runs the GuardedStruct pipeline on `changeset.attributes` and
  applies the transformed values back, or adds errors.
  """
  def change(changeset, _opts, _context) do
    apply_pipeline(changeset)
  end

  @doc """
  The atomic-mode callback.

    * If any field's atomic value is an `Ash.Expr`, bail with
      `{:not_atomic, reason}` — we can't transform a value we won't
      know until the SQL evaluates.
    * Otherwise, run the GuardedStruct pipeline on the combined
      `attributes` + `atomics` literals and return
      `{:atomic, sanitized_map}` for Ash to substitute into the
      single-statement UPDATE.
  """
  def atomic(changeset, _opts, _context) do
    attrs = changeset.attributes || %{}
    atomics_map = atomics_to_map(changeset)
    owned = changeset.resource.__guarded_field_name_set__()

    {owned_expr_keys, owned_plain_atomics} =
      Enum.reduce(atomics_map, {[], %{}}, fn {k, v}, {exprs, plains} ->
        cond do
          not MapSet.member?(owned, k) -> {exprs, plains}
          ash_expr?(v) -> {[k | exprs], plains}
          true -> {exprs, Map.put(plains, k, v)}
        end
      end)

    cond do
      owned_expr_keys != [] ->
        {:not_atomic,
         "fields #{inspect(owned_expr_keys)} were provided as Ash.Expr in " <>
           "changeset.atomics — the GuardedStruct pipeline can't " <>
           "sanitize/validate a value it won't see until the SQL evaluates"}

      map_size(attrs) == 0 and map_size(owned_plain_atomics) == 0 ->
        :ok

      true ->
        run_atomic(changeset, Map.merge(owned_plain_atomics, attrs))
    end
  end

  defp atomics_to_map(changeset) do
    case Map.get(changeset, :atomics) do
      nil -> %{}
      list when is_list(list) -> Map.new(list)
      map when is_map(map) -> map
      _ -> %{}
    end
  end

  defp ash_expr?(value), do: apply(Ash.Expr, :expr?, [value])

  @doc """
  Bulk-action entry. Maps `change/3` over each changeset.
  """
  def batch_change(changesets, opts, context) do
    Enum.map(changesets, &change(&1, opts, context))
  end

  # Imperative change path — `change/3`. `force_change_attribute` is fine
  # here because Ash's non-atomic pipeline reads attributes from the
  # changeset before issuing SQL. Only the guarded fields the pipeline
  # changed are set again: Ash drops a forced value equal to the record in
  # hand, so setting every attribute again would undo an action's own clear
  # (`atomic_update(:x, expr(nil))`) on a stale record.
  defp apply_pipeline(changeset) do
    case changeset.resource.__guarded_change__(changeset.attributes) do
      {:ok, transformed_attrs} ->
        transformed_attrs
        |> guarded_changes(changeset.attributes, changeset.resource)
        |> then(&force_change_attributes(changeset, &1))

      {:error, errs} when is_list(errs) ->
        add_guarded_errors(changeset, maybe_filter_required(errs, changeset.action_type))
    end
  end

  # Atomic change path — returns `{:atomic, %{attr => value}}` directly,
  # which is the shape Ash accepts for atomic-SQL substitution. Plain
  # values are fine (Ash casts them through the attribute type); we only
  # use Ash.Expr when we need data-layer-side computation.
  defp run_atomic(changeset, input_attrs) do
    resource = changeset.resource

    case resource.__guarded_change__(input_attrs) do
      {:ok, transformed_attrs} ->
        transformed_attrs
        |> guarded_changes(input_attrs, resource)
        |> atomic_result()

      {:error, errs} when is_list(errs) ->
        errs = maybe_filter_required(errs, changeset.action_type)

        if errs == [] do
          :ok
        else
          {:ok, add_guarded_errors(changeset, errs)}
        end
    end
  end

  # On UPDATE / DESTROY actions the user provides only a subset of
  # attributes — fields not in the changeset shouldn't trigger required
  # errors (Ash already enforces required-ness via `allow_nil?` on the
  # attribute schema). Drop `:required_fields` errors for updates.
  defp maybe_filter_required(errs, :update),
    do: Enum.reject(errs, &(Map.get(&1, :action) == :required_fields))

  defp maybe_filter_required(errs, :destroy),
    do: Enum.reject(errs, &(Map.get(&1, :action) == :required_fields))

  defp maybe_filter_required(errs, _), do: errs

  # The guarded fields whose value the pipeline changed or filled in. Every
  # other key stays as the action set it, in `attributes` or in `atomics`.
  defp guarded_changes(transformed_attrs, input_attrs, resource) do
    guarded = resource.__guarded_field_name_set__()

    Map.filter(transformed_attrs, fn {key, value} ->
      MapSet.member?(guarded, key) and Map.fetch(input_attrs, key) !== {:ok, value}
    end)
  end

  defp atomic_result(atomic_map) when map_size(atomic_map) == 0, do: :ok
  defp atomic_result(atomic_map), do: {:atomic, atomic_map}

  defp force_change_attributes(changeset, attrs),
    do: apply(Ash.Changeset, :force_change_attributes, [changeset, attrs])

  # `Ash.Changeset.add_error/2` takes the whole list and adds the errors in
  # order, each as its own error.
  defp add_guarded_errors(changeset, errs) do
    errors = Enum.flat_map(errs, &to_ash_errors/1)
    apply(Ash.Changeset, :add_error, [changeset, errors])
  end

  # A `sub_field` or `conditional_field` error holds the errors of its fields
  # under `:errors`. Each becomes its own error, with the names of the fields it
  # is nested in as its `path`, so a form can place it on the nested field. An
  # error named like the field holding it is about that field itself and keeps
  # its path: a `conditional_field` child, or a `sub_field`'s own derive or
  # validator.
  defp to_ash_errors(%{field: field, errors: errors})
       when is_map(errors) or (is_list(errors) and errors != []) do
    errors
    |> List.wrap()
    |> Enum.flat_map(fn
      %{field: ^field} = err -> to_ash_errors(err)
      err -> err |> to_ash_errors() |> set_path([field])
    end)
  end

  defp to_ash_errors(%{field: field, message: message} = err) do
    [
      apply(Ash.Error.Changes.InvalidAttribute, :exception, [
        [field: field, message: message, value: Map.get(err, :value), vars: vars_for(err)]
      ])
    ]
  end

  defp to_ash_errors(other), do: [other]

  # `Ash.Error.set_path/2` puts the path in front of the one the errors have.
  defp set_path(errors, path), do: apply(Ash.Error, :set_path, [errors, path])

  defp vars_for(%{action: action}) when is_atom(action), do: [validation: action]
  defp vars_for(_), do: []
end
