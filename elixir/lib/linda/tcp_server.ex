defmodule Linda.TcpServer do
  require Logger

  def listen(port) when is_integer(port) do
    {:ok, listen_socket} =
      :gen_tcp.listen(port, [:binary, packet: :line, active: false, reuseaddr: true])

    accept_loop(listen_socket)
  end

  defp accept_loop(listen_socket) do
    case :gen_tcp.accept(listen_socket) do
      {:ok, socket} ->
        Task.start(fn -> client_loop(socket) end)
        accept_loop(listen_socket)

      {:error, reason} ->
        Logger.error("accept error: #{inspect(reason)}")
        accept_loop(listen_socket)
    end
  end

  defp client_loop(socket) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, data} ->
        line = data |> String.trim_trailing("\n") |> String.trim_trailing("\r")
        response = handle_command(line)
        :ok = :gen_tcp.send(socket, response <> "\n")
        client_loop(socket)

      {:error, :closed} ->
        :ok

      {:error, reason} ->
        Logger.error("client recv error: #{inspect(reason)}")
    end
  end

  defp handle_command(line) do
    if String.starts_with?(line, "WR ") do
      case String.split(line, " ", parts: 3, trim: true) do
        ["WR", key, value] when key != "" and value != "" ->
          :ok = Linda.TupleSpace.wr(key, value)
          "OK"

        _ ->
          "ERROR"
      end
    else
      case String.split(line, " ", trim: true) do
        ["RD", key] ->
          case Linda.TupleSpace.rd(key) do
            {:ok, value} -> "OK #{value}"
          end

        ["IN", key] ->
          case Linda.TupleSpace.take(key) do
            {:ok, value} -> "OK #{value}"
          end

        ["EX", key_in, key_out, svc_id_raw] ->
          case Integer.parse(svc_id_raw) do
            {svc_id, ""} ->
              case Linda.TupleSpace.ex(key_in, key_out, svc_id) do
                {:ok, :ok} -> "OK"
                {:error, :no_service} -> "NO-SERVICE"
              end

            _ ->
              "ERROR"
          end

        _ ->
          "ERROR"
      end
    end
  rescue
    _ -> "ERROR"
  end
end
