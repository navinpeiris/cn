defmodule CnTest do
  use ExUnit.Case, async: true

  doctest Cn
  doctest Cn.Config, import: true

  test "accepts every shape a class attribute takes" do
    assert Cn.cn(nil) == ""
    assert Cn.cn([]) == ""
    assert Cn.cn([nil, false, true, "", []]) == ""
    assert Cn.cn(:hidden) == "hidden"

    assert Cn.cn(["p-2", ["m-1", [nil, "p-4"]], {["flex", "gap-2"], true}, {"block", nil}]) ==
             "m-1 p-4 flex gap-2"

    assert Cn.cn(" p-2\n\tflex\u00A0p-4 ") == "flex p-4"
  end

  test "rejects values that can't be classes" do
    assert_raise FunctionClauseError, fn -> Cn.cn(["p-2", 1]) end
    assert_raise FunctionClauseError, fn -> Cn.cn(%{"p-2" => true}) end
  end
end
