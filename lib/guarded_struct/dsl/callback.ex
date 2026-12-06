defmodule GuardedStruct.Dsl.Callback do
  @moduledoc false

  defstruct [:name, :args, :returns, :doc, optional: false, __spark_metadata__: nil]

  @type t :: %__MODULE__{
          name: atom(),
          args: [Macro.t()],
          returns: Macro.t(),
          doc: String.t() | nil,
          optional: boolean(),
          __spark_metadata__: any()
        }
end
