defmodule RustySocket do
  @moduledoc """
  Socket.IO client wrapper using a Rust NIF built on `rust-socketio`.

  Public API delegates to `RustySocket.Session` processes.
  """

  alias RustySocket.Session

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts), do: Session.start_link(opts)

  @spec connect(pid(), String.t(), keyword()) :: :ok | {:error, term()}
  def connect(server, url, opts \\ []), do: Session.connect(server, url, opts)

  @spec emit(pid(), String.t(), iodata()) :: :ok | {:error, term()}
  def emit(server, event, payload), do: Session.emit(server, event, payload)

  @spec emit_with_ack(pid(), String.t(), iodata(), non_neg_integer()) :: :ok | {:error, term()}
  def emit_with_ack(server, event, payload, timeout_ms \\ 2_000),
    do: Session.emit_with_ack(server, event, payload, timeout_ms)

  @spec disconnect(pid()) :: :ok | {:error, term()}
  def disconnect(server), do: Session.disconnect(server)

  @spec connected?(pid()) :: boolean()
  def connected?(server), do: Session.connected?(server)

  @spec on(pid(), String.t(), (String.t(), binary() -> any())) :: :ok
  def on(server, event, fun), do: Session.on(server, event, fun)

  @spec off(pid(), String.t(), (String.t(), binary() -> any())) :: :ok
  def off(server, event, fun), do: Session.off(server, event, fun)
end
