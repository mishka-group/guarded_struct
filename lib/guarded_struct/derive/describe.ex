defmodule GuardedStruct.Derive.Describe do
  @moduledoc false

  alias GuardedStruct.Derive.Registry

  # The words of `GuardedStruct.Info.describe/3`, by built-in op. An op missing here has none.
  @sanitize %{
    trim: "spaces around it removed",
    upcase: "uppercased",
    downcase: "lowercased",
    capitalize: "capitalized",
    basic_html: "only basic HTML kept",
    html5: "only allowed HTML kept",
    markdown_html: "only the HTML of Markdown kept",
    strip_tags: "HTML tags removed",
    string_float: "read as a number",
    string_integer: "read as a whole number",
    uniq: "repeats dropped",
    compact: "nil items dropped",
    reject_empty: "empty items dropped",
    sort: "sorted",
    squish: "spaces squished",
    no_control: "control characters removed",
    no_zero_width: "zero-width characters removed",
    rich_text_safe: "control and zero-width characters removed"
  }

  @validate %{
    not_empty: "not empty",
    not_empty_string: "not empty",
    email: "an email address",
    email_r: "an email address",
    url: "a URL",
    geo_url: "a geo URL",
    tell: "a phone number",
    location: "a latitude and a longitude",
    string_boolean: "true or false, as text",
    string_float: "a number, as text",
    string_integer: "a whole number, as text",
    datetime: "a date and time",
    utc_datetime: "a date and time in UTC",
    naive_datetime: "a date and time with no zone",
    date: "a date",
    date_struct: "a date",
    time_struct: "a time",
    past_datetime: "in the past",
    future_datetime: "in the future",
    uuid: "a UUID",
    ip: "an IP address",
    ipv4: "an IPv4 address",
    ipv6: "an IPv6 address",
    hostname: "a host name",
    port_number: "a port, 1 to 65535",
    slug: "lowercase letters, digits and single dashes",
    hex_color: "a color such as #0af or #00aaff",
    semver: "a version such as 1.2.3",
    language_code: "a language code"
  }

  @formats %{
    uuid: "uuid",
    email: "email",
    email_r: "email",
    url: "uri",
    ipv4: "ipv4",
    ipv6: "ipv6",
    hostname: "hostname",
    utc_datetime: "date-time",
    date_struct: "date"
  }

  @spec describe(:sanitize | :validate, term(), [module()]) :: map()
  def describe(kind, op, modules) do
    case built_in?(kind, op) do
      true -> built_in(kind, op)
      false -> Enum.find_value(modules, %{}, &asked(&1, kind, op))
    end
  end

  # A built-in op always runs before a module's own of the same name, so it is described first too.
  defp built_in?(:sanitize, op), do: Registry.known_sanitize?(name(op))
  defp built_in?(:validate, op), do: Registry.known_validate?(name(op))

  defp name(op) when is_atom(op), do: op
  defp name({op, _operand}) when is_atom(op), do: op
  defp name(%{} = op) when map_size(op) == 1, do: op |> Map.keys() |> hd()
  defp name(_op), do: nil

  defp built_in(:sanitize, {:tag, op}), do: said(@sanitize, to_known(op))
  defp built_in(:sanitize, {:clamp, [min, max]}), do: %{say: "kept from #{min} to #{max}"}
  defp built_in(:sanitize, op) when is_atom(op), do: said(@sanitize, op)
  defp built_in(:validate, {:min_len, min}), do: %{min: min}
  defp built_in(:validate, {:max_len, max}), do: %{max: max}
  defp built_in(:validate, {:enum, values}) when is_list(values), do: %{enum: values}
  defp built_in(:validate, {:regex, %Regex{} = regex}), do: %{pattern: Regex.source(regex)}
  defp built_in(:validate, {:regex, source}), do: %{pattern: to_string(source)}

  defp built_in(:validate, op) when is_atom(op) do
    case @formats do
      %{^op => format} -> Map.put(said(@validate, op), :format, format)
      _no_format -> said(@validate, op)
    end
  end

  defp built_in(_kind, _op), do: %{}

  defp said(words, op) do
    case words do
      %{^op => say} -> %{say: say}
      _unsaid -> %{}
    end
  end

  defp to_known(op) when is_atom(op), do: op
  defp to_known(op), do: Enum.find(Map.keys(@sanitize), &(Atom.to_string(&1) == op))

  defp asked(module, kind, op) do
    with true <- Code.ensure_loaded?(module) and function_exported?(module, :describe, 2),
         answer when not is_nil(answer) <- module.describe(kind, op) do
      described(answer)
    else
      _says_nothing -> nil
    end
  end

  defp described(say) when is_binary(say), do: %{say: say}
  defp described(%{} = described), do: described
end
