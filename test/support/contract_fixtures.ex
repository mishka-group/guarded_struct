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
