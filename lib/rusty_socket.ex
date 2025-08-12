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

  @spec disconnect(pid()) :: :ok | {:error, term()}
  def disconnect(server), do: Session.disconnect(server)
end
