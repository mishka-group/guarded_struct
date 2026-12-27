defmodule GuardedStructTest.DescribeTest do
  use ExUnit.Case, async: true

  alias GuardedStruct.Derive.Registry
  alias GuardedStruct.Info

  defmodule Shop do
    use GuardedStruct.Derive.Extension

    derives do
      sanitizer(:shop_html, fn input -> input end, describe: "script and iframe removed")
      sanitizer(:untold, fn input -> input end)

      validator(:sku, &is_binary/1,
        describe: %{say: "a stock number", pattern: "^[A-Z]{2}-[0-9]+$"}
      )
    end
  end

  defmodule Scrubber do
    def sanitize(input, :mail_html), do: input
    def describe(:sanitize, :mail_html), do: "links kept, pictures removed"
    def describe(_kind, _op), do: nil
  end

  defmodule Silent do
    def sanitize(input, _op), do: input
  end

  test "an op of an extension or of a module says its own words, the first that has some" do
    modules = [Silent, Shop, Scrubber]
    assert Info.describe(:sanitize, :shop_html, modules) == %{say: "script and iframe removed"}
    assert Info.describe(:sanitize, :mail_html, modules) == %{say: "links kept, pictures removed"}

    assert Info.describe(:validate, :sku, modules) ==
             %{say: "a stock number", pattern: "^[A-Z]{2}-[0-9]+$"}

    assert Info.describe(:sanitize, :untold, modules) == %{}
    assert Info.describe(:validate, :shop_html, modules) == %{}
    assert Info.describe(:sanitize, :shop_html) == %{}
  end

  test "an operand is said as a schema names it" do
    assert Info.describe(:validate, {:min_len, 3}) == %{min: 3}
    assert Info.describe(:validate, {:max_len, 9}) == %{max: 9}
    assert Info.describe(:validate, {:enum, ["a", "b"]}) == %{enum: ["a", "b"]}
    assert Info.describe(:validate, {:regex, ~r/^a/}) == %{pattern: "^a"}
    assert Info.describe(:sanitize, {:clamp, [1, 5]}) == %{say: "kept from 1 to 5"}
    assert Info.describe(:sanitize, {:tag, "strip_tags"}) == %{say: "HTML tags removed"}
    assert Info.describe(:validate, %{optional: [:string]}) == %{}
  end

  test "every built-in sanitizer with no operand has words" do
    with_operand = [:tag, :clamp, :default_when_nil, :default_when_empty, :each]

    for op <- Registry.sanitize_ops(), op not in with_operand do
      assert {^op, %{say: say}} = {op, Info.describe(:sanitize, op)}
      assert String.length(say) > 3
    end
  end
end
