defmodule Cn.CustomConfigTest do
  use ExUnit.Case, async: true

  import Cn.Fixtures

  alias Cn.Config

  @fixtures load("custom_configs")

  def viewport_width?(value), do: String.ends_with?(value, "vw")

  @hero [{"font-size", [text: ["hero", "tiny"]]}]

  @configs [
    extend_literals: [extend: [class_groups: @hero]],
    extend_theme: [extend: [theme: [text: ["huge"]]]],
    custom_validator: [
      extend: [class_groups: ["font-size": [text: [&__MODULE__.viewport_width?/1]]]]
    ],
    built_in_validator: [extend: [class_groups: [shadow: [shadow: [:number]]]]],
    extend_conflicts: [
      extend: [
        class_groups: [foo: ["foo-a", "foo-b"], bar: ["bar-x", "bar-y"]],
        conflicting_class_groups: [foo: ["bar"]]
      ]
    ],
    override: [override: [class_groups: [shadow: ["shadow-custom"]]]],
    prefix: [prefix: "tw"],
    complete_config: [config: Config.default()],
    merged_config: [
      config: Config.merge(Config.default(), extend: [class_groups: [display: ["zzz"]]])
    ],
    single_definition: [
      extend: [class_groups: ["border-w": [border: "hairline"]], theme: [text: "huge"]]
    ],
    extended_fuzz: [
      extend: [
        class_groups: @hero ++ [foo: ["foo-a", "foo-b"], bar: []],
        conflicting_class_groups: [foo: ["bar"]],
        theme: [text: ["huge"]]
      ]
    ]
  ]

  for {name, options} <- @configs do
    module = Module.concat(__MODULE__, Macro.camelize("#{name}"))

    defmodule module do
      use Cn, options
    end

    test "#{name}: matches tailwind-merge with the same configuration" do
      assert_merges(@fixtures[unquote("#{name}")], &unquote(module).cn/1)
    end
  end

  test "modules with different configurations don't share cached results" do
    assert Cn.cn("text-hero text-lg") == "text-hero text-lg"
    assert __MODULE__.ExtendLiterals.cn("text-hero text-lg") == "text-lg"
  end

  test "order-sensitive modifiers and postfix lookups can be replaced and extended" do
    before_and_hover = "before:hover:p-1 hover:before:p-2"
    in_order = fn options -> Config.default() |> Config.merge(options) |> Config.compile() end

    assert Cn.cn(before_and_hover) == before_and_hover

    assert Cn.Engine.merge(before_and_hover, in_order.(override: [order_sensitive_modifiers: []])) ==
             "hover:before:p-2"

    assert Cn.cn("focus:hover:p-1 hover:focus:p-2") == "hover:focus:p-2"

    assert Cn.Engine.merge(
             "focus:hover:p-1 hover:focus:p-2",
             in_order.(extend: [order_sensitive_modifiers: ["focus"]])
           ) == "focus:hover:p-1 hover:focus:p-2"
  end

  test "an unknown definition names itself and the alternatives" do
    config = Config.merge(Config.default(), extend: [theme: [text: [:numbr]]])

    assert_raise ArgumentError, ~r/invalid class definition :numbr.*:number/s, fn ->
      Config.compile(config)
    end
  end

  test "an unknown option raises" do
    assert_raise ArgumentError, ~r/unknown keys \[:extends\]/, fn ->
      Config.build(extends: [])
    end

    assert_raise ArgumentError, ~r/unknown option :themes, expected one of \[:theme, /, fn ->
      Config.build(extend: [themes: [text: ["huge"]]])
    end
  end

  test "a misspelled class group or theme scale raises" do
    card = [card: ["card-sm"]]

    for {options, message} <- [
          {[class_groups: card, conflicting_class_groups: [card: ["shadwo"]]],
           ~r/unknown class group "shadwo" in :conflicting_class_groups/},
          {[class_groups: card, conflicting_class_groups: [crad: ["shadow"]]],
           ~r/unknown class group "crad" in :conflicting_class_groups/},
          {[conflicting_class_group_modifiers: ["font-size": ["laeding"]]],
           ~r/unknown class group "laeding" in :conflicting_class_group_modifiers/},
          {[postfix_lookup_class_groups: ["font-sise"]],
           ~r/unknown class group "font-sise" in :postfix_lookup_class_groups/},
          {[class_groups: [card: [card: [{:theme, "spacng"}]]]],
           ~r/unknown theme scale "spacng"/},
          {[theme: [radii: ["card"]]], ~r/no class group uses the theme scale "radii"/}
        ] do
      assert_raise ArgumentError, message, fn -> Config.build(extend: options) end
    end
  end

  test "a new theme scale can be used by a new class group" do
    assert merge("card-roomy card-2",
             theme: [card: ["roomy"]],
             class_groups: [card: [card: [{:theme, "card"}, :number]]]
           ) == "card-2"
  end

  test "a complete configuration doesn't need every scale a stylesheet can fill" do
    path = Path.join(System.tmp_dir!(), "cn-reset-#{System.unique_integer([:positive])}.css")
    File.write!(path, "@theme { --*: initial; }")
    on_exit(fn -> File.rm(path) end)

    config = %Config{class_groups: [{"card", ["card-sm", "card-lg"]}]}
    {tables, [^path]} = Config.build(config: config, css: path)
    assert Cn.Engine.merge("card-sm card-lg", tables) == "card-lg"
  end

  test "group and scale names can be written with underscores" do
    assert merge("text-hero text-lg", class_groups: [font_size: [text: ["hero"]]]) == "text-lg"
    assert merge("font-heavy font-bold", theme: [font_weight: ["heavy"]]) == "font-bold"

    assert merge("rounded-lg card",
             class_groups: [my_card: ["card"]],
             conflicting_class_groups: [my_card: ["rounded"]]
           ) == "card"
  end

  test "a prefix that can't match anything raises" do
    for prefix <- ["tw:", :tw] do
      assert_raise ArgumentError, ~r/invalid prefix #{inspect(prefix)}, expected a string/, fn ->
        Config.build(prefix: prefix)
      end
    end
  end

  defp merge(classes, extend) do
    {tables, []} = Config.build(extend: extend)
    Cn.Engine.merge(classes, tables)
  end
end
