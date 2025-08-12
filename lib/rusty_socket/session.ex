defmodule RustySocket.Session do
  @moduledoc """
  GenServer owning a Rust `rust-socketio` client via NIF.

  Messages from Rust are delivered to the owner pid as `{:rusty_socket, ref, event, payload}`
  where `payload` is a binary (JSON or raw bytes).
  """

  use GenServer
  alias RustySocket.Native

  defstruct [:client_ref, :owner]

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
        {:ok, %__MODULE__{client_ref: client_ref, owner: owner}}
      {:error, reason} -> {:stop, reason}
    end
  end

  @spec connect(pid(), String.t(), keyword()) :: :ok | {:error, term()}
  def connect(server, url, opts \\ []), do: GenServer.call(server, {:connect, url, opts})

  @spec emit(pid(), String.t(), iodata()) :: :ok | {:error, term()}
  def emit(server, event, payload), do: GenServer.call(server, {:emit, event, IO.iodata_to_binary(payload)})

  @spec disconnect(pid()) :: :ok | {:error, term()}
  def disconnect(server), do: GenServer.call(server, :disconnect)

  @spec connected?(pid()) :: boolean()
  def connected?(server), do: GenServer.call(server, :connected?)

  @doc false
  # Event messages from NIF arrive as {:rusty_socket, client_ref, event, payload_bin}
  def handle_info({:rusty_socket, client_ref, event, payload_bin}, %__MODULE__{client_ref: client_ref} = state) do
    send(state.owner, {:rusty_socket, client_ref, event, payload_bin})
    {:noreply, state}
  end

  @impl true
  def handle_call({:connect, url, opts}, _from, %__MODULE__{client_ref: ref} = state) do
    opts_bin = :erlang.term_to_binary(opts)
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
  def handle_info(:poll, %__MODULE__{client_ref: ref} = state) do
    case Native.poll(ref) do
      {:ok, event, payload_bin} ->
        send(state.owner, {:rusty_socket, ref, event, payload_bin})
      _ -> :noop
    end
    Process.send_after(self(), :poll, 50)
    {:noreply, state}
  end

  defp build_url(url, opts) do
    case Keyword.get(opts, :path) do
      nil -> url
      path when is_binary(path) ->
        case URI.parse(url) do
          %URI{path: _} = uri -> URI.to_string(%{uri | path: path})
          _ -> url
        end
    end
  end
end
