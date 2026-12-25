defmodule Cn.CacheTest do
  use ExUnit.Case, async: false

  alias Cn.Cache

  test "never holds more than its limit" do
    for i <- 1..(Cache.max_entries() * 2) do
      assert Cn.cn("p-1 p-#{i}") == "p-#{i}"
      assert :ets.info(Cache, :size) <= Cache.max_entries()
    end
  end

  test "gives concurrent callers the right results" do
    1..20
    |> Task.async_stream(
      fn _ -> for i <- 1..2_000, do: assert(Cn.cn(["m-1", "m-#{i}"]) == "m-#{i}") end,
      on_timeout: :kill_task
    )
    |> Enum.each(&assert({:ok, _} = &1))
  end

  test "keeps only the classes, not the conditions or the text they were cut from" do
    page = String.duplicate("rounded-md ", 10_000)
    classes = binary_part(page, 0, 99)

    assert Cn.cn([classes, {"flex", %{token: "secret"}}]) == "rounded-md flex"

    entries = :ets.tab2list(Cache)
    refute inspect(entries, limit: :infinity) =~ "secret"

    for {{_id, classes}, result} <- entries, binary <- [classes, result] do
      assert :binary.referenced_byte_size(binary) < 10_000
    end
  end

  @tag :capture_log
  test "merges when the application isn't running, as in a module attribute" do
    Application.stop(:cn)
    on_exit(fn -> Application.ensure_all_started(:cn) end)

    [{module, _bytecode}] =
      Code.compile_string("""
      defmodule Cn.CacheTest.Attribute do
        @base Cn.cn(["px-2", "px-4"])
        def base, do: @base
      end
      """)

    assert module.base() == "px-4"
  end
end
