defmodule Cn.Fixtures do
  @moduledoc false

  import ExUnit.Assertions

  def load(name) do
    [__DIR__, "../fixtures", "#{name}.json.gz"]
    |> Path.join()
    |> File.read!()
    |> :zlib.gunzip()
    |> JSON.decode!()
  end

  def write(dir, files) do
    for {name, contents} <- files do
      path = Path.join(dir, name)
      path |> Path.dirname() |> File.mkdir_p!()
      File.write!(path, contents)
    end
  end

  def assert_merges(cases, merge) do
    mismatches =
      for [input, expected] <- cases, (actual = merge.(input)) != expected do
        "#{inspect(input)}\n  expected: #{inspect(expected)}\n  actual:   #{inspect(actual)}"
      end

    assert mismatches == [],
           "#{length(mismatches)} of #{length(cases)} differ\n\n" <>
             (mismatches |> Enum.take(10) |> Enum.join("\n\n"))
  end
end
