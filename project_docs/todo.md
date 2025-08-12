RustySocket TODO

- Elixir API
  - Add `RustySocket.connected?/1`
  - Add connect options: `path`, `transport: :websocket` (map to NIF)
  - Switch to push-based event delivery (owner pid) and remove polling

- NIF (Rust)
  - Decode `opts_bin` to support path/headers/auth; set path on builder URL
  - Register and enqueue lifecycle events (connect/close/error)
  - Optional: acks, reconnect options, TLS

- Tests (ExUnit)
  - Connect/disconnect with custom path and websocket-only
  - Emit/receive `msg` JSON and binary payloads
  - Lifecycle events: connect, disconnect, connect_error
  - Manual reconnect path
  - Yjs path `/wrp/edit/yjsws`


