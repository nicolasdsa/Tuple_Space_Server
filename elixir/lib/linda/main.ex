defmodule Linda.Main do
  def start do
    port =
      System.get_env("LINDA_PORT", "55004")
      |> String.to_integer()

    {:ok, _pid} = Linda.TupleSpace.start_link()
    Linda.TcpServer.listen(port)
  end
end
