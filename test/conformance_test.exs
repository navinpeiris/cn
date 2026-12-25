defmodule Cn.ConformanceTest do
  use ExUnit.Case, async: true

  import Cn.Fixtures

  alias Cn.Config
  alias Cn.Engine

  {tables, []} = Config.build([])
  @tables tables

  for suite <-
        ~w(correctness fuzz numbers arbitrary_values adversarial bounds) do
    test "#{suite}: matches tailwind-merge" do
      unquote(suite) |> load() |> assert_merges(&Engine.merge(&1, @tables))
    end
  end

  for suite <- ~w(default_config logical) do
    test "#{suite}: merges the way Tailwind's utilities interact" do
      load("expectations")[unquote(suite)]["merges"] |> assert_merges(&Cn.cn/1)
    end
  end

  test "default_config: puts every utility in the right group" do
    groups = Enum.map(Config.default().class_groups, fn {name, _definitions} -> name end)

    for [class, expected] <- load("expectations")["default_config"]["classifications"] do
      actual =
        case Engine.classify(class, @tables) do
          {_context, group, _postfix?} -> [Enum.at(groups, group)]
          nil -> []
        end

      assert {class, actual} == {class, expected}
    end
  end

  test "merging the output again changes nothing" do
    cases = "correctness" |> load() |> Enum.take_every(10)
    for [_input, output] <- cases, do: assert(Engine.merge(output, @tables) == output)
  end

  test "cached results equal fresh ones" do
    cases = "fuzz" |> load() |> Enum.take(3000)
    for _ <- 1..2, do: assert_merges(cases, &Cn.cn/1)
    assert_merges(cases, &(&1 |> String.split(" ") |> Cn.cn()))
  end

  test "join: matches clsx" do
    cases = for [args, expected] <- load("joins"), do: [to_classes(args), expected]
    assert_merges(cases, &Cn.join/1)
  end

  for {name, _theme} <- load("themes") do
    @tag :tmp_dir
    test "theme: reads #{name} the way Tailwind does", %{tmp_dir: dir} do
      %{"files" => files, "classes" => classes} = load("themes")[unquote(name)]
      write(dir, files)
      {tables, _files} = Config.build(css: Path.join(dir, "assets/css/app.css"))

      recognised =
        for [class, other, _exists?] <- classes,
            do: [class, other, Engine.merge("#{class} #{other}", tables) == other]

      assert recognised == classes
    end
  end

  defp to_classes(%{"pairs" => pairs}), do: Enum.map(pairs, &List.to_tuple/1)
  defp to_classes(list) when is_list(list), do: Enum.map(list, &to_classes/1)
  defp to_classes(value), do: value

  test "a group can conflict with a hundred others" do
    targets = for i <- 1..100, do: "t#{i}"

    config =
      Config.merge(Config.default(),
        extend: [
          class_groups: [{"big", ["big"]} | Enum.map(targets, &{&1, [&1]})],
          conflicting_class_groups: [big: targets]
        ]
      )

    classes = Enum.map_join(1..64, " ", &"v#{&1}:big")
    overridden = Enum.map_join(targets, " ", &"v1:#{&1}")

    assert Engine.merge("#{overridden} #{classes}", Config.compile(config)) == classes
  end
end
