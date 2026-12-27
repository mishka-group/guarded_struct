defmodule GuardedStruct.Derive.Extension.Dsl.Sanitizer do
  @moduledoc false

  defstruct [:name, :fun, :describe, :__spark_metadata__]

  @type t :: %__MODULE__{
          name: atom(),
          fun: term(),
          describe: String.t() | map() | nil
        }
end
