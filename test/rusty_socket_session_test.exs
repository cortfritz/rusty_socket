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

  test "emit msg and receive response" do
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

    assert :ok = RustySocket.disconnect(pid)
  end
end


