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
        class_groups: @hero ++ [foo: ["foo-a", "foo-b"]],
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
  end
end
