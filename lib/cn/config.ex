defmodule Cn.Config do
  @moduledoc """
  The rules `Cn` merges by: which classes belong to which group, and which groups override
  each other. The format mirrors [tailwind-merge's configuration][1].

  You rarely need this module directly. Pass options to `use Cn` instead:

      defmodule MyAppWeb.ClassNames do
        use Cn,
          css: "assets/css/app.css",
          extend: [
            theme: [text: ["huge"]],
            class_groups: ["font-size": [text: ["hero"]], card: ["card-sm", "card-lg"]],
            conflicting_class_groups: [card: ["shadow", "rounded"]]
          ]
      end

  ## Options

    * `:css` - a Tailwind stylesheet, or a list of them. Names declared in its `@theme` blocks,
      such as `--radius-card`, are added to the matching theme scales, and the calling module is
      recompiled when the stylesheet or one of its imports changes.
    * `:extend` - definitions to add to the defaults.
    * `:override` - definitions to replace the defaults with.
    * `:prefix` - the Tailwind prefix, such as `"tw"` for `tw:p-4`.
    * `:config` - a complete `Cn.Config` to start from instead of `default/0`.

  `:extend` and `:override` accept `:theme`, `:class_groups`, `:conflicting_class_groups`,
  `:conflicting_class_group_modifiers`, `:order_sensitive_modifiers` and
  `:postfix_lookup_class_groups`.

  ## Definitions

  A class group is a list of definitions. Each is one of:

    * a string: `"flex"`, or `"card-sm"`
    * a prefix with nested definitions: `{"text", ["hero"]}` or `[text: ["hero"]]` match `text-hero`
    * a theme scale: `{:theme, "spacing"}`
    * a built-in validator: #{Enum.map_join(Cn.Validators.names(), ", ", &"`#{inspect(&1)}`")}
    * a remote function that takes the rest of the class and returns a boolean:
      `&MyApp.Tailwind.viewport_width?/1`

  [1]: https://github.com/dcastil/tailwind-merge/blob/main/docs/configuration.md
  """

  alias Cn.ThemeCss
  alias Cn.Validators

  @type definition ::
          String.t()
          | atom()
          | (String.t() -> boolean())
          | {:theme, String.t()}
          | {String.t() | atom(), [definition()] | definition()}
  @type definitions :: [{String.t() | atom(), [definition()] | definition()}]
  @type t :: %__MODULE__{
          prefix: String.t() | nil,
          theme: definitions(),
          class_groups: definitions(),
          conflicting_class_groups: [{String.t(), [String.t()]}],
          conflicting_class_group_modifiers: [{String.t(), [String.t()]}],
          order_sensitive_modifiers: [String.t()],
          postfix_lookup_class_groups: [String.t()]
        }

  defstruct prefix: nil,
            theme: [],
            class_groups: [],
            conflicting_class_groups: [],
            conflicting_class_group_modifiers: [],
            order_sensitive_modifiers: [],
            postfix_lookup_class_groups: []

  @keyed ~w(theme class_groups conflicting_class_groups conflicting_class_group_modifiers)a
  @lists ~w(order_sensitive_modifiers postfix_lookup_class_groups)a

  @external_resource Cn.DefaultConfig.path()
  @default Cn.DefaultConfig.load()

  @doc """
  Returns the default Tailwind CSS v4 configuration.
  """
  @spec default() :: t()
  def default, do: struct!(__MODULE__, @default)

  @doc """
  Applies `:prefix`, `:override` and `:extend` to a configuration, in that order.

      iex> config = Cn.Config.merge(Cn.Config.default(), extend: [theme: [text: ["huge"]]])
      iex> List.keyfind(config.theme, "text", 0)
      {"text", [:tshirt_size, "huge"]}
  """
  @spec merge(t(), keyword()) :: t()
  def merge(%__MODULE__{} = config, options) do
    options = Keyword.validate!(options, [:prefix, extend: [], override: []])

    config = %{config | prefix: options[:prefix] || config.prefix}
    config = Enum.reduce(options[:override], config, &put(&1, &2, fn _current, new -> new end))
    Enum.reduce(options[:extend], config, &put(&1, &2, fn current, new -> current ++ new end))
  end

  defp put({field, entries}, config, combine) when field in @keyed do
    Map.update!(config, field, fn current ->
      Enum.reduce(entries, current, fn {name, new}, current ->
        name = to_string(name)
        existing = current |> List.keyfind(name, 0, {name, []}) |> elem(1)
        List.keystore(current, name, 0, {name, combine.(existing, List.wrap(new))})
      end)
    end)
  end

  defp put({field, values}, config, combine) when field in @lists,
    do: Map.update!(config, field, &combine.(&1, values))

  @doc false
  def build(options) do
    {css, options} = Keyword.pop(options, :css, [])
    {config, options} = Keyword.pop_lazy(options, :config, &default/0)
    {theme, css_files} = ThemeCss.read(List.wrap(css))

    {config |> merge(theme) |> merge(options) |> compile(), css_files}
  end

  @doc false
  def compile(%__MODULE__{} = config) do
    group_ids =
      config.class_groups |> Enum.with_index() |> Map.new(fn {{name, _}, id} -> {name, id} end)

    theme = Map.new(config.theme)

    trie =
      Enum.reduce(config.class_groups, {nil, %{}, []}, fn {name, definitions}, trie ->
        insert_all(definitions, trie, group_ids[name], theme)
      end)

    tables = %{
      prefix: if(config.prefix not in [nil, ""], do: config.prefix <> ":"),
      trie: validators_in_order(trie),
      conflicts: conflicts(config.conflicting_class_groups, group_ids),
      postfix_conflicts: conflicts(config.conflicting_class_group_modifiers, group_ids),
      postfix_lookup: ids(config.postfix_lookup_class_groups, group_ids),
      order_sensitive_modifiers: config.order_sensitive_modifiers
    }

    Map.put(tables, :id, :erlang.phash2(tables, 4_294_967_296))
  end

  defp conflicts(entries, group_ids) do
    for {name, targets} <- entries, id = group_ids[to_string(name)], into: %{} do
      {id, ids(targets, group_ids)}
    end
  end

  defp ids(names, group_ids), do: for(name <- names, id = group_ids[to_string(name)], do: id)

  defp insert_all(definitions, node, id, theme),
    do: definitions |> List.wrap() |> Enum.reduce(node, &insert(&1, &2, id, theme))

  defp insert("", {_id, children, validators}, id, _theme), do: {id, children, validators}

  defp insert(class, node, id, _theme) when is_binary(class),
    do: update(node, String.split(class, "-"), &put_elem(&1, 0, id))

  defp insert({:theme, scale}, node, id, theme) when is_binary(scale),
    do: theme |> Map.get(scale, []) |> insert_all(node, id, theme)

  defp insert({prefix, definitions}, node, id, theme) do
    path = prefix |> to_string() |> String.split("-")
    update(node, path, &insert_all(definitions, &1, id, theme))
  end

  defp insert(validator, {node_id, children, validators}, id, _theme) do
    unless is_function(validator, 1) or validator in Validators.names() do
      raise ArgumentError,
            "invalid class definition #{inspect(validator)}, expected a string, " <>
              "a {prefix, definitions} tuple, {:theme, scale}, a function of arity 1, " <>
              "or one of #{inspect(Validators.names())}"
    end

    {node_id, children, [{validator, id} | validators]}
  end

  defp update(node, [], fun), do: fun.(node)

  defp update({id, children, validators}, [part | path], fun) do
    child = children |> Map.get(part, {nil, %{}, []}) |> update(path, fun)
    {id, Map.put(children, part, child), validators}
  end

  defp validators_in_order({id, children, validators}) do
    children = Map.new(children, fn {part, child} -> {part, validators_in_order(child)} end)
    {id, children, Enum.reverse(validators)}
  end
end
