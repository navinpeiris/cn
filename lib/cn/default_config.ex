defmodule Cn.DefaultConfig do
  @moduledoc false

  @path Path.join(__DIR__, "default_config.json")

  def path, do: @path

  def load do
    json = decode_in_order(File.read!(@path))

    [
      theme: definitions(json["theme"]),
      class_groups: definitions(json["classGroups"]),
      conflicting_class_groups: json["conflictingClassGroups"],
      conflicting_class_group_modifiers: json["conflictingClassGroupModifiers"],
      order_sensitive_modifiers: json["orderSensitiveModifiers"],
      postfix_lookup_class_groups: json["postfixLookupClassGroups"]
    ]
  end

  defp decode_in_order(json) do
    decoders = [
      object_push: fn key, value, acc -> [{key, value} | acc] end,
      object_finish: fn acc, old_acc -> {Enum.reverse(acc), old_acc} end
    ]

    {decoded, _acc, _rest} = JSON.decode(json, nil, decoders)
    Map.new(decoded)
  end

  defp definitions(groups),
    do: for({name, group} <- groups, do: {name, Enum.flat_map(group, &definition/1)})

  defp definition(class) when is_binary(class), do: [class]
  defp definition([{"$t", scale}]), do: [{:theme, scale}]

  defp definition([{"$v", "is" <> name}]),
    do: [name |> Macro.underscore() |> String.to_atom()]

  defp definition(prefixes), do: definitions(prefixes)
end
