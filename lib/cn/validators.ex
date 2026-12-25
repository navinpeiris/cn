defmodule Cn.Validators do
  @moduledoc false

  @position ~w(position percentage)
  @size ~w(length size bg-size)
  @image ~w(image url)
  @weight ~w(number weight)
  @tshirt_sizes ~w(xs sm md lg xl)

  @names ~w(
    any
    any_non_arbitrary
    fraction
    number
    integer
    percent
    tshirt_size
    named_container_query
    arbitrary_value
    arbitrary_length
    arbitrary_number
    arbitrary_weight
    arbitrary_family_name
    arbitrary_position
    arbitrary_mask_position
    arbitrary_size
    arbitrary_image
    arbitrary_shadow
    arbitrary_variable
    arbitrary_variable_length
    arbitrary_variable_family_name
    arbitrary_variable_position
    arbitrary_variable_mask_position
    arbitrary_variable_size
    arbitrary_variable_image
    arbitrary_variable_shadow
    arbitrary_variable_weight
  )a

  def names, do: @names

  def valid?(validator, value) when is_function(validator, 1), do: validator.(value)

  def valid?(:any, _value), do: true
  def valid?(:any_non_arbitrary, value), do: arbitrary(value) == nil and variable(value) == nil

  def valid?(:number, value), do: number(value) != nil
  def valid?(:integer, value), do: value |> number() |> integral?()

  def valid?(:percent, value),
    do: String.ends_with?(value, "%") and value |> drop_last() |> number() != nil

  def valid?(:fraction, value) do
    case :binary.split(value, "/") do
      [numerator, denominator] ->
        decimal_rest(numerator) == "" and decimal_rest(denominator) == ""

      _ ->
        false
    end
  end

  def valid?(:tshirt_size, value),
    do: value in @tshirt_sizes or decimal_rest(value) in @tshirt_sizes

  def valid?(:named_container_query, "@container" <> rest) do
    case rest do
      "/" <> name -> name != ""
      "-size/" <> name -> name != ""
      "-normal/" <> name -> name != ""
      _ -> false
    end
  end

  def valid?(:named_container_query, _value), do: false

  def valid?(:arbitrary_value, value), do: arbitrary(value) != nil

  def valid?(:arbitrary_length, value),
    do: value |> arbitrary() |> labelled?(["length"], &length?/1)

  def valid?(:arbitrary_number, value),
    do: value |> arbitrary() |> labelled?(["number"], &(number(&1) != nil))

  def valid?(:arbitrary_weight, value), do: value |> arbitrary() |> labelled?(@weight, true)

  def valid?(:arbitrary_family_name, value),
    do: value |> arbitrary() |> labelled?(["family-name"], false)

  def valid?(:arbitrary_position, value), do: value |> arbitrary() |> labelled?(@position, false)

  def valid?(:arbitrary_mask_position, value) do
    case arbitrary(value) do
      nil -> false
      {nil, value} -> mask_position?(value)
      {label, _value} -> label != "color"
    end
  end

  def valid?(:arbitrary_size, value), do: value |> arbitrary() |> labelled?(@size, false)
  def valid?(:arbitrary_image, value), do: value |> arbitrary() |> labelled?(@image, &image?/1)

  def valid?(:arbitrary_shadow, value),
    do: value |> arbitrary() |> labelled?(["shadow"], &shadow?/1)

  def valid?(:arbitrary_variable, value), do: variable(value) != nil

  def valid?(:arbitrary_variable_length, value),
    do: value |> variable() |> labelled?(["length"], false)

  def valid?(:arbitrary_variable_family_name, value),
    do: value |> variable() |> labelled?(["family-name"], false)

  def valid?(:arbitrary_variable_position, value),
    do: value |> variable() |> labelled?(@position, false)

  def valid?(:arbitrary_variable_mask_position, value) do
    case variable(value) do
      nil -> false
      {label, _value} -> label != "color"
    end
  end

  def valid?(:arbitrary_variable_size, value), do: value |> variable() |> labelled?(@size, false)

  def valid?(:arbitrary_variable_image, value),
    do: value |> variable() |> labelled?(@image, false)

  def valid?(:arbitrary_variable_shadow, value),
    do: value |> variable() |> labelled?(["shadow"], true)

  def valid?(:arbitrary_variable_weight, value),
    do: value |> variable() |> labelled?(@weight, true)

  defp labelled?(nil, _labels, _unlabelled), do: false
  defp labelled?({nil, value}, _labels, test) when is_function(test), do: test.(value)
  defp labelled?({nil, _value}, _labels, unlabelled), do: unlabelled
  defp labelled?({label, _value}, labels, _unlabelled), do: label in labels

  defp arbitrary("[" <> rest), do: enclosed(rest, "]")
  defp arbitrary(_value), do: nil

  defp variable("(" <> rest), do: enclosed(rest, ")")
  defp variable(_value), do: nil

  defp enclosed(rest, closing) do
    if byte_size(rest) > 1 and String.ends_with?(rest, closing) do
      content = drop_last(rest)
      split_label(content, content, 0)
    end
  end

  defguardp is_word(char)
            when char in ?a..?z or char in ?A..?Z or char in ?0..?9 or char == ?_

  defp split_label(<<?:, value::binary>>, content, size) when size > 0 and value != "",
    do: {binary_part(content, 0, size), value}

  defp split_label(<<char, rest::binary>>, content, size)
       when is_word(char) or (char == ?- and size > 0),
       do: split_label(rest, content, size + 1)

  defp split_label(_rest, content, _size), do: {nil, content}

  # Numbers follow JavaScript's Number(), which tailwind-merge validates with: `.5`, `5.`,
  # `1e3`, `0x1f` and `Infinity` all count.
  defp number(<<sign, rest::binary>>) when sign in [?+, ?-], do: decimal(rest)
  defp number(<<?0, radix, rest::binary>>) when radix in [?x, ?X], do: radix(rest, 16)
  defp number(<<?0, radix, rest::binary>>) when radix in [?o, ?O], do: radix(rest, 8)
  defp number(<<?0, radix, rest::binary>>) when radix in [?b, ?B], do: radix(rest, 2)
  defp number(value), do: decimal(value)

  defp radix(<<sign, _rest::binary>>, _base) when sign in [?+, ?-], do: nil
  defp radix(digits, base), do: if(match?({_, ""}, Integer.parse(digits, base)), do: :integer)

  defp decimal("Infinity"), do: :infinity

  defp decimal(value) do
    {integer, rest} = digits(value)

    {fraction, rest} =
      case rest do
        "." <> rest -> digits(rest)
        _ -> {"", rest}
      end

    case exponent(rest) do
      nil -> nil
      _ when integer == "" and fraction == "" -> nil
      exponent -> {integer, fraction, exponent}
    end
  end

  defp exponent(""), do: "0"

  defp exponent(<<e, rest::binary>>) when e in [?e, ?E] do
    {sign, unsigned} =
      case rest do
        "-" <> unsigned -> {"-", unsigned}
        "+" <> unsigned -> {"", unsigned}
        _ -> {"", rest}
      end

    case digits(unsigned) do
      {digits, ""} when digits != "" -> sign <> digits
      _ -> nil
    end
  end

  defp exponent(_rest), do: nil

  defp integral?(number) when number in [nil, :infinity], do: false
  defp integral?(:integer), do: true
  defp integral?({_integer, "", "0"}), do: true

  defp integral?({integer, fraction, exponent}) do
    case Float.parse("0#{integer}.#{fraction}0e#{exponent}") do
      {float, ""} -> trunc(float) == float
      :error -> false
    end
  end

  defp decimal_rest(value) do
    case digits(value) do
      {"", _rest} ->
        :error

      {_integer, "." <> fraction = rest} ->
        case digits(fraction) do
          {"", _} -> rest
          {_fraction, rest} -> rest
        end

      {_integer, rest} ->
        rest
    end
  end

  defp digits(value), do: digits(value, value, 0)

  defp digits(<<char, rest::binary>>, value, size) when char in ?0..?9,
    do: digits(rest, value, size + 1)

  defp digits(rest, value, size), do: {binary_part(value, 0, size), rest}

  defp drop_last(value), do: binary_part(value, 0, byte_size(value) - 1)

  defp length?(value) do
    (value =~
       ~r/\d+(%|px|r?em|[sdl]?v([hwib]|min|max)|pt|pc|in|cm|mm|Q|cap|ch|ex|r?lh|cq(w|h|i|b|min|max))|\b(calc|min|max|clamp)\(.+\)|^--spacing\(.+\)|^0$/ or
       value =~ ~r/^[+-]?(\d*\.)?\d+([eE][+-]?\d+)?(r?ic|r(cap|ch|ex))$/) and
      not color_function?(value)
  end

  defp mask_position?(value) do
    value =~
      ~r/^(_*[+-]?(\d|\.\d)|[\w-]+\(|_*(inherit|initial|revert(-layer)?|unset)_*$)/i and
      not color_function?(value)
  end

  defp color_function?(value) do
    value =~
      ~r/^(rgba?|hsla?|hwb|(ok)?(lab|lch)|color-mix|color|light-dark|contrast-color|device-cmyk|--alpha)\(.+\)$/i
  end

  defp image?(value) do
    value =~
      ~r/^(url|image|image-set|cross-fade|element|(repeating-)?(linear|radial|conic)-gradient)\(.+\)$/
  end

  defp shadow?(value),
    do: value =~ ~r/^(inset_)?-?((\d+)?\.?(\d+)[a-z]+|0)_-?((\d+)?\.?(\d+)[a-z]+|0)/
end
