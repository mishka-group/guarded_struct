defmodule GuardedStructTest.Gettext do
  @moduledoc false
  use Gettext.Backend, otp_app: :guarded_struct, priv: "test/support/gettext"
end

defmodule GuardedStructTest.CardClass do
  @moduledoc false
  use GuardedStruct

  guardedstruct gettext: GuardedStructTest.Gettext do
    field :key, String.t(), enforce: true, derives: "validate(string, not_empty, max_len=80)"
    field :label, String.t(), enforce: true, translate: true, derives: "validate(string)"
    field :tone, atom(), enforce: true, derives: "validate(enum=Atom[amber::rose::slate])"

    sub_field :confirm, struct() do
      field :title, String.t(), enforce: true, translate: true
      field :ok, String.t(), enforce: true, translate: true
    end

    sub_field :actions, struct(), structs: true do
      field :label, String.t(), enforce: true, translate: true
      field :event, String.t(), enforce: true
    end

    callback :claims?, [facts :: map()], boolean(), doc: "Whether this class claims the card."
    callback :badge, [facts :: map()], String.t() | nil, optional: true
  end
end

defmodule GuardedStructTest.CardClasses.Risk do
  @moduledoc false
  use GuardedStructTest.CardClass,
    key: "risk",
    label: "Risky action",
    tone: :rose,
    confirm: %{title: "Approve this risky action?", ok: "Yes, do it"},
    actions: [%{label: "Send it", event: "send"}, %{label: "Not translated", event: "skip"}]

  @impl true
  def claims?(%{risky: true}), do: true
  def claims?(_facts), do: false
end

defmodule GuardedStructTest.CardClasses.Plain do
  @moduledoc false
  use GuardedStructTest.CardClass, key: "plain", label: "Plain", tone: :slate

  @impl true
  def claims?(_facts), do: true

  @impl true
  def badge(_facts), do: "new"
end

defmodule GuardedStructTest.UntranslatedContract do
  @moduledoc false
  use GuardedStruct

  guardedstruct do
    field :key, String.t(), enforce: true
    callback :run, [input :: term()], :ok
  end
end

defmodule GuardedStructTest.ContractNeeds do
  @moduledoc false

  def connection?(name, %{kind: :connection} = value), do: {:ok, name, value}
  def connection?(name, value), do: {:error, name, value}

  def extension?(name, %{kind: :extension} = value), do: {:ok, name, value}
  def extension?(name, value), do: {:error, name, value}
end

defmodule GuardedStructTest.KindBase do
  @moduledoc false
  use Spark.Dsl.Fragment, of: GuardedStruct
  import GuardedStruct, only: [guardedstruct: 2]

  guardedstruct gettext: GuardedStructTest.Gettext do
    field :key, String.t(), enforce: true, derives: "validate(string, not_empty)"
    field :label, String.t(), enforce: true, translate: true
  end
end

defmodule GuardedStructTest.TemplateContract do
  @moduledoc false
  use GuardedStruct, fragments: [GuardedStructTest.KindBase]

  guardedstruct do
    conditional_field :needs, any(), structs: true, default: [] do
      sub_field :needs, struct(), validator: {GuardedStructTest.ContractNeeds, :connection?} do
        field :kind, atom(), enforce: true
        field :name, String.t(), enforce: true, translate: true
        field :connection_kind, String.t(), enforce: true
      end

      sub_field :needs, struct(), validator: {GuardedStructTest.ContractNeeds, :extension?} do
        field :kind, atom(), enforce: true
        field :name, String.t(), enforce: true, translate: true
        field :app, atom(), enforce: true
      end
    end

    callback :draft, [], map()
  end
end

defmodule GuardedStructTest.Templates.Post do
  @moduledoc false
  use GuardedStructTest.TemplateContract,
    key: "post",
    label: "Risky action",
    needs: [
      %{kind: :connection, name: "Send it", connection_kind: "bearer"},
      %{kind: :extension, name: "Yes, do it", app: :mishka_blog}
    ]

  @impl true
  def draft, do: %{}

  @impl true
  def info, do: %{super() | key: "post!"}
end

defmodule GuardedStructTest.ActionContract do
  @moduledoc false
  use GuardedStruct

  guardedstruct using: {__MODULE__, :also} do
    field :key, String.t(), enforce: true, derives: "validate(string, not_empty)"
    callback :run, [input :: map()], map()
  end

  @doc false
  def also(opts) do
    name = "action_" <> Keyword.fetch!(opts, :key)

    quote do
      @doc false
      def action_name, do: unquote(name)
    end
  end
end

defmodule GuardedStructTest.Actions.Echo do
  @moduledoc false
  use GuardedStructTest.ActionContract, key: "echo"

  @impl true
  def run(input), do: input
end
