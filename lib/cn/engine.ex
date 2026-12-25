defmodule Cn.Engine do
  @moduledoc false

  alias Cn.Cache
  alias Cn.Validators

  def cn(input, tables) do
    Cache.fetch({tables.id, input}, fn -> input |> join() |> merge(tables) end)
  end

  def join(input), do: input |> join([]) |> IO.iodata_to_binary()

  defp join(skipped, acc) when skipped in [nil, false, true, "", []], do: acc
  defp join(class, []) when is_binary(class), do: [class]
  defp join(class, acc) when is_binary(class), do: [class, ?\s | acc]
  defp join([head | tail], acc), do: join(head, join(tail, acc))
  defp join({class, condition}, acc), do: if(condition, do: join(class, acc), else: acc)
  defp join(class, acc) when is_atom(class), do: class |> Atom.to_string() |> join(acc)

  def merge(classes, tables) do
    case split(classes, classes, 0, 0, []) do
      [] -> ""
      [class] -> class
      reversed -> keep_last(reversed, tables, %{}, [])
    end
  end

  defp keep_last([], _tables, _claimed, [?\s | kept]), do: IO.iodata_to_binary(kept)

  defp keep_last([class | rest], tables, claimed, kept) do
    case classify(class, tables) do
      nil ->
        keep_last(rest, tables, claimed, [?\s, class | kept])

      {context, group, _postfix?} when is_map_key(claimed, {context, group}) ->
        keep_last(rest, tables, claimed, kept)

      {context, group, postfix?} ->
        claimed =
          claimed
          |> claim([group], context)
          |> claim(Map.get(tables.conflicts, group, []), context)
          |> claim(
            if(postfix?, do: Map.get(tables.postfix_conflicts, group, []), else: []),
            context
          )

        keep_last(rest, tables, claimed, [?\s, class | kept])
    end
  end

  defp claim(claimed, [], _context), do: claimed

  defp claim(claimed, [group | rest], context),
    do: claimed |> Map.put({context, group}, []) |> claim(rest, context)

  # JavaScript's \s, which tailwind-merge splits on, also covers these non-ASCII characters.
  @unicode_whitespace [0xA0, 0x1680, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF] ++
                        Enum.to_list(0x2000..0x200A)

  defp split(<<>>, input, start, position, acc), do: take(input, start, position, acc)

  defp split(<<char, rest::binary>>, input, start, position, acc)
       when char == ?\s or char in 9..13,
       do: split(rest, input, position + 1, position + 1, take(input, start, position, acc))

  defp split(<<char, rest::binary>>, input, start, position, acc) when char < 128,
    do: split(rest, input, start, position + 1, acc)

  for char <- @unicode_whitespace, size = byte_size(<<char::utf8>>) do
    defp split(<<unquote(char)::utf8, rest::binary>>, input, start, position, acc) do
      next = position + unquote(size)
      split(rest, input, next, next, take(input, start, position, acc))
    end
  end

  defp split(<<_byte, rest::binary>>, input, start, position, acc),
    do: split(rest, input, start, position + 1, acc)

  defp take(_input, start, start, acc), do: acc
  defp take(input, start, position, acc), do: [binary_part(input, start, position - start) | acc]

  def classify(class, %{prefix: nil} = tables), do: classify_unprefixed(class, tables)

  def classify(class, %{prefix: prefix} = tables) do
    size = byte_size(class) - byte_size(prefix)

    if size > 0 and String.starts_with?(class, prefix),
      do: class |> binary_part(byte_size(prefix), size) |> classify_unprefixed(tables)
  end

  defp classify_unprefixed(class, tables) do
    {modifiers, base, slash} = parse(class, class, 0, 0, 0, 0, [], nil)
    slash = if slash && match?("!" <> _, base), do: slash - 1, else: slash
    {base, important?} = pop_important(base)

    case resolve(base, slash, tables) do
      {nil, _postfix?} -> nil
      {group, postfix?} -> {context(modifiers, important?, tables), group, postfix?}
    end
  end

  defp parse(<<>>, class, start, position, _brackets, _parens, modifiers, slash) do
    slash = if slash != nil and slash > start, do: slash - start
    {modifiers, binary_part(class, start, position - start), slash}
  end

  defp parse(<<?:, rest::binary>>, class, start, position, 0, 0, modifiers, slash) do
    modifier = binary_part(class, start, position - start)
    parse(rest, class, position + 1, position + 1, 0, 0, [modifier | modifiers], slash)
  end

  defp parse(<<?/, rest::binary>>, class, start, position, 0, 0, modifiers, _slash),
    do: parse(rest, class, start, position + 1, 0, 0, modifiers, position)

  defp parse(
         <<?\\, _, rest::binary>>,
         class,
         start,
         position,
         brackets,
         parens,
         modifiers,
         slash
       ),
       do: parse(rest, class, start, position + 2, brackets, parens, modifiers, slash)

  defp parse(<<quote, rest::binary>>, class, start, _position, brackets, parens, modifiers, slash)
       when quote in [?", ?'] do
    rest = skip_quoted(rest, quote)
    position = byte_size(class) - byte_size(rest)
    parse(rest, class, start, position, brackets, parens, modifiers, slash)
  end

  defp parse(<<char, rest::binary>>, class, start, position, brackets, parens, modifiers, slash) do
    {brackets, parens} =
      case char do
        ?[ -> {brackets + 1, parens}
        ?] -> {brackets - 1, parens}
        ?( -> {brackets, parens + 1}
        ?) -> {brackets, parens - 1}
        _ -> {brackets, parens}
      end

    parse(rest, class, start, position + 1, brackets, parens, modifiers, slash)
  end

  defp skip_quoted(<<quote, rest::binary>>, quote), do: rest
  defp skip_quoted(<<?\\, _, rest::binary>>, quote), do: skip_quoted(rest, quote)
  defp skip_quoted(<<_byte, rest::binary>>, quote), do: skip_quoted(rest, quote)
  defp skip_quoted(<<>>, _quote), do: <<>>

  defp pop_important(""), do: {"", false}

  defp pop_important(base) do
    size = byte_size(base) - 1

    cond do
      :binary.last(base) == ?! -> {binary_part(base, 0, size), true}
      :binary.first(base) == ?! -> {binary_part(base, 1, size), true}
      true -> {base, false}
    end
  end

  defp context(modifiers, important?, _tables) when modifiers in [[], [""]], do: important?
  defp context([modifier], important?, _tables), do: {important?, modifier}

  defp context(modifiers, important?, tables),
    do: {important?, sort_modifiers(modifiers, tables.order_sensitive_modifiers, [], [])}

  defp sort_modifiers([], _order_sensitive, segment, sorted), do: Enum.sort(segment) ++ sorted

  defp sort_modifiers([modifier | rest], order_sensitive, segment, sorted) do
    if match?("[" <> _, modifier) or modifier in order_sensitive do
      sort_modifiers(rest, order_sensitive, [], [modifier | Enum.sort(segment) ++ sorted])
    else
      sort_modifiers(rest, order_sensitive, [modifier | segment], sorted)
    end
  end

  defp resolve(base, slash, tables) when slash in [nil, 0],
    do: {group(base, tables), false}

  defp resolve(base, slash, tables) do
    case base |> binary_part(0, slash) |> group(tables) do
      nil ->
        {group(base, tables), false}

      group ->
        full_group = if group in tables.postfix_lookup, do: group(base, tables), else: group
        if full_group in [nil, group], do: {group, true}, else: {full_group, false}
    end
  end

  defp group("[" <> rest = base, tables) do
    if String.ends_with?(rest, "]") do
      case :binary.split(rest, ":") do
        [property, _value] when property != "" -> {:property, property}
        _ -> nil
      end
    else
      lookup(base, tables.trie)
    end
  end

  defp group("-" <> rest, tables) when rest != "", do: lookup(rest, tables.trie)
  defp group(base, tables), do: lookup(base, tables.trie)

  defp lookup(name, {_group, children, validators}) do
    {part, rest} = next_part(name, name, 0)

    exact =
      case children do
        %{^part => {group, _, _}} when rest == nil -> group
        %{^part => child} -> lookup(rest, child)
        _ -> nil
      end

    exact || first_valid(validators, name)
  end

  defp next_part(<<>>, name, _size), do: {name, nil}
  defp next_part(<<?-, rest::binary>>, name, size), do: {binary_part(name, 0, size), rest}
  defp next_part(<<_byte, rest::binary>>, name, size), do: next_part(rest, name, size + 1)

  defp first_valid([], _value), do: nil

  defp first_valid([{validator, group} | rest], value),
    do: if(Validators.valid?(validator, value), do: group, else: first_valid(rest, value))
end
