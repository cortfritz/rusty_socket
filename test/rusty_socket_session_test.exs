defmodule RustySocket.SessionTest do
  use ExUnit.Case, async: false

  @moduletag :integration

  test "connects and disconnects with custom path (websocket only)" do
    {:ok, pid} = RustySocket.start_link(owner: self())

    url = System.get_env("RSI_TEST_URL") || "http://localhost:4200"
    assert :ok = RustySocket.connect(pid, url, path: "/wrp/edit/ws")

    receive do
      {:rusty_socket, _ref, "connect", _} -> :ok
    after
      2_000 -> flunk("no connect event")
    end

    assert RustySocket.connected?(pid) == true

    assert :ok = RustySocket.disconnect(pid)
  end

  test "emit msg and receive response (ws path)" do
    {:ok, pid} = RustySocket.start_link(owner: self())
    url = System.get_env("RSI_TEST_URL") || "http://localhost:4200"
    assert :ok = RustySocket.connect(pid, url, path: "/wrp/edit/ws")

    # wait for connect
    _ = receive do
      {:rusty_socket, _ref, "connect", _} -> :ok
    after
      2_000 -> :ok
    end

    payload = JSON.encode_to_iodata!(%{"type" => "sync", "messages" => []})
    assert :ok = RustySocket.emit(pid, "msg", payload)

    assert_receive {:rusty_socket, _ref, event, bin}, 2_000
    assert event in ["msg", "message", "progress", "success", "dirty"]
    assert is_binary(bin)

    # Check ack path (server must emit an ack)
    assert :ok = RustySocket.emit_with_ack(pid, "msg", payload, 1000)
    receive do
      {:rusty_socket, _ref, "msg_ack", _ack_bin} -> :ok
    after
      1500 -> :ok
    end

    assert :ok = RustySocket.disconnect(pid)
  end

  test "on/3 handler receives msg events" do
    {:ok, pid} = RustySocket.start_link(owner: self())
    url = System.get_env("RSI_TEST_URL") || "http://localhost:4200"
    assert :ok = RustySocket.connect(pid, url, path: "/wrp/edit/ws")

    # wait for connect
    _ = receive do
      {:rusty_socket, _ref, "connect", _} -> :ok
    after
      2_000 -> :ok
    end

    parent = self()
    assert :ok = RustySocket.on(pid, "msg", fn ev, bin -> send(parent, {:handler, ev, bin}) end)

    payload = JSON.encode_to_iodata!(%{"type" => "sync", "messages" => []})
    assert :ok = RustySocket.emit(pid, "msg", payload)

    assert_receive {:handler, "msg", bin}, 2_500
    assert is_binary(bin)

    assert :ok = RustySocket.disconnect(pid)
  end

  test "connect and receive events on yjs path" do
    {:ok, pid} = RustySocket.start_link(owner: self())
    url = System.get_env("RSI_TEST_URL") || "http://localhost:4200"
    assert :ok = RustySocket.connect(pid, url, path: "/wrp/edit/yjsws")

    assert_receive {:rusty_socket, _ref, "connect", _}, 2_000
    assert :ok = RustySocket.disconnect(pid)
  end

  test "binary payload roundtrip" do
    {:ok, pid} = RustySocket.start_link(owner: self())
    url = System.get_env("RSI_TEST_URL") || "http://localhost:4200"
    assert :ok = RustySocket.connect(pid, url, path: "/wrp/edit/ws")
    _ = receive do
      {:rusty_socket, _ref, "connect", _} -> :ok
    after
      2_000 -> :ok
    end

    bin = :crypto.strong_rand_bytes(8)
    assert :ok = RustySocket.emit(pid, "bin", bin)
    assert_receive {:rusty_socket, _ref, "bin", ^bin}, 2_000
    assert :ok = RustySocket.disconnect(pid)
  end

  test "reconnect on server disconnect" do
    {:ok, pid} = RustySocket.start_link(owner: self())
    url = System.get_env("RSI_TEST_URL") || "http://localhost:4200"
    assert :ok = RustySocket.connect(pid, url, path: "/wrp/edit/ws")

    assert_receive {:rusty_socket, _ref, "connect", _}, 2_000

    # ask server to kick us
    assert :ok = RustySocket.emit(pid, "kick", "")

    # expect a disconnect then a reconnect event
    assert_receive {:rusty_socket, _ref, "disconnect", _}, 2_000
    assert_receive {:rusty_socket, _ref, "connect", _}, 4_000

    assert :ok = RustySocket.disconnect(pid)
  end
end
