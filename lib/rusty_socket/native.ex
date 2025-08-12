defmodule RustySocket.Native do
  @moduledoc false
  use Rustler, otp_app: :rusty_socket, crate: :rustysocket_native

  # NIFs: implemented in Rust
  def new_client(_owner), do: :erlang.nif_error(:nif_not_loaded)
  def connect(_client_ref, _url, _opts_bin), do: :erlang.nif_error(:nif_not_loaded)
  def emit(_client_ref, _event, _payload_bin), do: :erlang.nif_error(:nif_not_loaded)
  def emit_with_ack(_client_ref, _event, _payload_bin, _timeout_ms), do: :erlang.nif_error(:nif_not_loaded)
  def disconnect(_client_ref), do: :erlang.nif_error(:nif_not_loaded)
  def poll(_client_ref), do: :erlang.nif_error(:nif_not_loaded)
  def connected(_client_ref), do: :erlang.nif_error(:nif_not_loaded)
end
