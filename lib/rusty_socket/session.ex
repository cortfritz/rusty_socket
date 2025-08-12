defmodule RustySocket.Session do
  @moduledoc """
  GenServer owning a Rust `rust-socketio` client via NIF.

  Messages from Rust are delivered to the owner pid as `{:rusty_socket, ref, event, payload}`
  where `payload` is a binary (JSON or raw bytes).
  """

  use GenServer
  alias RustySocket.Native

  defstruct [:client_ref, :owner, handlers: %{}]

  @type t :: %__MODULE__{client_ref: reference(), owner: pid()}

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    owner = Keyword.get(opts, :owner, self())
    GenServer.start_link(__MODULE__, owner, opts)
  end

  @impl true
  def init(owner) when is_pid(owner) do
    case Native.new_client(owner) do
      {:ok, client_ref} ->
        # start polling loop (queue-based delivery)
        Process.send_after(self(), :poll, 50)
        {:ok, %__MODULE__{client_ref: client_ref, owner: owner, handlers: %{}}}
      {:error, reason} -> {:stop, reason}
    end
  end

  @spec connect(pid(), String.t(), keyword()) :: :ok | {:error, term()}
  def connect(server, url, opts \\ []), do: GenServer.call(server, {:connect, url, opts})

  @spec emit(pid(), String.t(), iodata()) :: :ok | {:error, term()}
  def emit(server, event, payload), do: GenServer.call(server, {:emit, event, IO.iodata_to_binary(payload)})

  @spec emit_with_ack(pid(), String.t(), iodata(), non_neg_integer()) :: :ok | {:error, term()}
  def emit_with_ack(server, event, payload, timeout_ms \\ 2_000),
    do: GenServer.call(server, {:emit_with_ack, event, IO.iodata_to_binary(payload), timeout_ms})

  @spec disconnect(pid()) :: :ok | {:error, term()}
  def disconnect(server), do: GenServer.call(server, :disconnect)

  @spec connected?(pid()) :: boolean()
  def connected?(server), do: GenServer.call(server, :connected?)

  @spec on(pid(), String.t(), (String.t(), binary() -> any())) :: :ok
  def on(server, event, fun) when is_function(fun, 2), do: GenServer.call(server, {:on, event, fun})

  @spec off(pid(), String.t(), (String.t(), binary() -> any())) :: :ok
  def off(server, event, fun) when is_function(fun, 2), do: GenServer.call(server, {:off, event, fun})

  @doc false
  # Event messages from NIF arrive as {:rusty_socket, client_ref, event, payload_bin}
  def handle_info({:rusty_socket, client_ref, event, payload_bin}, %__MODULE__{client_ref: client_ref} = state) do
    send(state.owner, {:rusty_socket, client_ref, event, payload_bin})
    # run any registered handlers
    state = run_handlers(state, event, payload_bin)
    {:noreply, state}
  end

  @impl true
  def handle_info(:poll, %__MODULE__{client_ref: ref} = state) do
    state =
      case Native.poll(ref) do
        {:ok, event, payload_bin} ->
          send(state.owner, {:rusty_socket, ref, event, payload_bin})
          run_handlers(state, event, payload_bin)
        _ -> state
      end
    Process.send_after(self(), :poll, 50)
    {:noreply, state}
  end

  @impl true
  def handle_call({:connect, url, opts}, _from, %__MODULE__{client_ref: ref} = state) do
    case Native.connect(ref, build_url(url, opts), :erlang.term_to_binary(%{transport: :websocket, path: Keyword.get(opts, :path)})) do
      :ok -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:emit, event, payload_bin}, _from, %__MODULE__{client_ref: ref} = state) do
    case Native.emit(ref, event, payload_bin) do
      :ok -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:emit_with_ack, event, payload_bin, timeout_ms}, _from, %__MODULE__{client_ref: ref} = state) do
    case Native.emit_with_ack(ref, event, payload_bin, timeout_ms) do
      :ok -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:disconnect, _from, %__MODULE__{client_ref: ref} = state) do
    case Native.disconnect(ref) do
      :ok -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:connected?, _from, %__MODULE__{client_ref: ref} = state) do
    {:reply, Native.connected(ref), state}
  end

  @impl true
  def handle_call({:on, event, fun}, _from, %__MODULE__{handlers: handlers} = state) do
    funs = Map.get(handlers, event, [])
    handlers = Map.put(handlers, event, [fun | funs])
    {:reply, :ok, %{state | handlers: handlers}}
  end

  @impl true
  def handle_call({:off, event, fun}, _from, %__MODULE__{handlers: handlers} = state) do
    funs = Map.get(handlers, event, [])
    handlers = Map.put(handlers, event, Enum.reject(funs, &(&1 == fun)))
    {:reply, :ok, %{state | handlers: handlers}}
  end



  defp build_url(url, opts) do
    case Keyword.get(opts, :path) do
      nil -> url
      path when is_binary(path) ->
        norm_path =
          path
          |> ensure_leading_slash()
          |> ensure_trailing_slash()

        case URI.parse(url) do
          %URI{} = uri -> URI.to_string(%{uri | path: norm_path})
          _ -> url
        end
    end
  end

  defp ensure_leading_slash(<<"/", _::binary>> = p), do: p
  defp ensure_leading_slash(p), do: "/" <> p

  defp ensure_trailing_slash(p) do
    if String.ends_with?(p, "/"), do: p, else: p <> "/"
  end

  defp safe_invoke(fun, event, payload) do
    try do
      fun.(event, payload)
    rescue
      _ -> :ok
    catch
      _, _ -> :ok
    end
  end

  defp run_handlers(%__MODULE__{handlers: handlers} = state, event, payload) do
    case Map.get(handlers, event) do
      nil -> state
      funs when is_list(funs) -> Enum.each(funs, fn fun -> safe_invoke(fun, event, payload) end); state
    end
  end
end
