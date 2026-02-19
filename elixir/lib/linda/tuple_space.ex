defmodule Linda.TupleSpace do
  use GenServer

  @type waiter :: {:rd, GenServer.from()} | {:in, GenServer.from()} | {:ex, GenServer.from(), String.t(), integer()}

  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, %{}, name: name)
  end

  def wr(key, value), do: wr(__MODULE__, key, value)
  def wr(server, key, value), do: GenServer.call(server, {:wr, key, value}, :infinity)

  def rd(key), do: rd(__MODULE__, key)
  def rd(server, key), do: GenServer.call(server, {:rd, key}, :infinity)

  def take(key), do: take(__MODULE__, key)
  def take(server, key), do: GenServer.call(server, {:in, key}, :infinity)

  def ex(key_in, key_out, svc_id), do: ex(__MODULE__, key_in, key_out, svc_id)

  def ex(server, key_in, key_out, svc_id),
    do: GenServer.call(server, {:ex, key_in, key_out, svc_id}, :infinity)

  @impl true
  def init(_arg) do
    {:ok, %{tuples: %{}, waiters: %{}}}
  end

  @impl true
  def handle_call({:wr, key, value}, _from, state) do
    state = put_tuple(state, key, value)
    {state, _new_keys} = drain_keys(state, [key])
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:rd, key}, from, state) do
    state = enqueue_waiter(state, key, {:rd, from})
    {state, _new_keys} = drain_keys(state, [key])
    {:noreply, state}
  end

  @impl true
  def handle_call({:in, key}, from, state) do
    state = enqueue_waiter(state, key, {:in, from})
    {state, _new_keys} = drain_keys(state, [key])
    {:noreply, state}
  end

  @impl true
  def handle_call({:ex, key_in, key_out, svc_id}, from, state) do
    state = enqueue_waiter(state, key_in, {:ex, from, key_out, svc_id})
    {state, _new_keys} = drain_keys(state, [key_in])
    {:noreply, state}
  end

  defp drain_keys(state, []), do: {state, []}

  defp drain_keys(state, [key | rest]) do
    {state, produced} = drain_key(state, key, [])
    drain_keys(state, rest ++ produced)
  end

  defp drain_key(state, key, produced) do
    tuples = Map.get(state.tuples, key, :queue.new())
    waiters = Map.get(state.waiters, key, :queue.new())

    case :queue.out(waiters) do
      {:empty, _} ->
        {state, produced}

      {{:value, waiter}, waiters_rest} ->
        case fulfill_waiter(state, key, tuples, waiter, waiters_rest, produced) do
          {:blocked, state, produced} ->
            {state, produced}

          {:done, state, produced} ->
            drain_key(state, key, produced)
        end
    end
  end

  defp fulfill_waiter(state, key, tuples, {:rd, from} = waiter, waiters_rest, produced) do
    case :queue.peek(tuples) do
      {:value, value} ->
        GenServer.reply(from, {:ok, value})

        state =
          state
          |> put_queue(:waiters, key, waiters_rest)
          |> put_queue(:tuples, key, tuples)

        {:done, state, produced}

      :empty ->
        waiters = :queue.in_r(waiter, waiters_rest)

        state =
          state
          |> put_queue(:waiters, key, waiters)
          |> put_queue(:tuples, key, tuples)

        {:blocked, state, produced}
    end
  end

  defp fulfill_waiter(state, key, tuples, {:in, from} = waiter, waiters_rest, produced) do
    case :queue.out(tuples) do
      {{:value, value}, tuples_rest} ->
        GenServer.reply(from, {:ok, value})

        state =
          state
          |> put_queue(:waiters, key, waiters_rest)
          |> put_queue(:tuples, key, tuples_rest)

        {:done, state, produced}

      {:empty, _} ->
        waiters = :queue.in_r(waiter, waiters_rest)

        state =
          state
          |> put_queue(:waiters, key, waiters)
          |> put_queue(:tuples, key, tuples)

        {:blocked, state, produced}
    end
  end

  defp fulfill_waiter(state, key, tuples, {:ex, from, key_out, svc_id} = waiter, waiters_rest, produced) do
    case :queue.out(tuples) do
      {{:value, value}, tuples_rest} ->
        {reply, state, produced} =
          case run_service(svc_id, value) do
            {:ok, out} ->
              state = put_tuple(state, key_out, out)
              {{:ok, :ok}, state, [key_out | produced]}

            :no_service ->
              {{:error, :no_service}, state, produced}
          end

        GenServer.reply(from, reply)

        state =
          state
          |> put_queue(:waiters, key, waiters_rest)
          |> put_queue(:tuples, key, tuples_rest)

        {:done, state, produced}

      {:empty, _} ->
        waiters = :queue.in_r(waiter, waiters_rest)

        state =
          state
          |> put_queue(:waiters, key, waiters)
          |> put_queue(:tuples, key, tuples)

        {:blocked, state, produced}
    end
  end

  defp run_service(1, value), do: {:ok, String.upcase(value)}
  defp run_service(2, value), do: {:ok, value |> String.graphemes() |> Enum.reverse() |> Enum.join()}
  defp run_service(3, value), do: {:ok, value |> String.graphemes() |> length() |> Integer.to_string()}
  defp run_service(_, _value), do: :no_service

  defp enqueue_waiter(state, key, waiter) do
    waiters = Map.get(state.waiters, key, :queue.new())
    put_in(state.waiters[key], :queue.in(waiter, waiters))
  end

  defp put_tuple(state, key, value) do
    tuples = Map.get(state.tuples, key, :queue.new())
    put_in(state.tuples[key], :queue.in(value, tuples))
  end

  defp put_queue(state, field, key, queue) do
    updated =
      if :queue.is_empty(queue) do
        Map.delete(Map.fetch!(state, field), key)
      else
        Map.put(Map.fetch!(state, field), key, queue)
      end

    Map.put(state, field, updated)
  end
end
