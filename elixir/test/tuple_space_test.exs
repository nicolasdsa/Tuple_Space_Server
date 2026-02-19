defmodule Linda.TupleSpaceTest do
  use ExUnit.Case, async: false

  test "WR/RD/IN/EX and blocking semantics" do
    {:ok, _pid} = start_supervised({Linda.TupleSpace, name: :test_space})

    :ok = Linda.TupleSpace.wr(:test_space, "k", "v1")
    :ok = Linda.TupleSpace.wr(:test_space, "k", "v2")

    assert {:ok, "v1"} = Linda.TupleSpace.rd(:test_space, "k")
    assert {:ok, "v1"} = Linda.TupleSpace.take(:test_space, "k")
    assert {:ok, "v2"} = Linda.TupleSpace.take(:test_space, "k")

    parent = self()

    Task.start(fn ->
      send(parent, {:blocked_rd, Linda.TupleSpace.rd(:test_space, "wait")})
    end)

    refute_receive {:blocked_rd, _}, 100
    :ok = Linda.TupleSpace.wr(:test_space, "wait", "ready")
    assert_receive {:blocked_rd, {:ok, "ready"}}, 1_000

    :ok = Linda.TupleSpace.wr(:test_space, "in1", "abc")
    assert {:ok, :ok} = Linda.TupleSpace.ex(:test_space, "in1", "out1", 1)
    assert {:ok, "ABC"} = Linda.TupleSpace.rd(:test_space, "out1")

    :ok = Linda.TupleSpace.wr(:test_space, "in2", "xyz")
    assert {:error, :no_service} = Linda.TupleSpace.ex(:test_space, "in2", "out2", 99)
  end
end
