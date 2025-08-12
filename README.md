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
```

