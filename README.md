# RustySocket

**TODO: Add description**

## Installation

If [available in Hex](https://hex.pm/docs/publish), the package can be installed
by adding `rusty_socket` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:rusty_socket, "~> 0.1.0"}
  ]
end
```

Documentation can be generated with [ExDoc](https://github.com/elixir-lang/ex_doc)
and published on [HexDocs](https://hexdocs.pm). Once published, the docs can
be found at <https://hexdocs.pm/rusty_socket>.

## Local integration test server

For integration tests, run the Socket.IO server:

```
cd test/support
npm init -y
npm i socket.io
node server.js
```

Then run tests:

```
RSI_TEST_URL=http://localhost:4200 mix test --include integration

## Usage

Start a session and connect (websocket only with custom path):

```
{:ok, pid} = RustySocket.start_link(owner: self())
RustySocket.connect(pid, "http://localhost:4200", path: "/wrp/edit/ws")

# Handle events (raw binary payloads)
receive do
  {:rusty_socket, _ref, event, payload_bin} -> IO.inspect({event, payload_bin})
after 2_000 -> :timeout
end
```

Optional per-event handlers:

```
RustySocket.on(pid, "msg", fn _event, payload_bin -> IO.inspect(payload_bin) end)
```

Emit JSON or binary:

```
RustySocket.emit(pid, "msg", JSON.encode_to_iodata!(%{"type" => "sync", "messages" => []}))
RustySocket.emit(pid, "bin", <<1,2,3,4>>)
```

Emit with ack (forwards `<event>_ack` message on ack):

```
RustySocket.emit_with_ack(pid, "msg", JSON.encode_to_iodata!(%{"type" => "sync"}), 1000)
```
```

