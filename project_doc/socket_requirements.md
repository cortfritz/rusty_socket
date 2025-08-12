Socket requirements (writersroomprosdk)

- Usage patterns identified:
  - Connect with custom path and websocket-only transports
  - Listen to events: "connect", "disconnect", "connect_error", "msg"
  - Emit event: "msg" with JSON payloads (and potentially binaries)
  - Manual reconnect logic in app layer
  - Manual disconnect and remove listeners
  - Periodic ping via app-level timer

- Current RustySocket surface:
  - connect(url, opts) [opts TBD], emit(event, payload), disconnect(), poll()
  - All events forwarded as binary via poll; caller parses as needed (JSON.decode/1)
  - Binary-first pipeline for efficiency

- Gaps to close:
  - Support `transport: :websocket` (now enforced internally)
  - Support `path: "/wrp/edit/ws"` (option; currently expect full URL)
  - Forward explicit lifecycle events: connect/disconnect/connect_error
  - Provide `connected?/1` helper
  - Consider push-based event delivery to owner pid (remove polling)
  - Optional: acks, reconnect options, headers/auth, TLS, namespaces


