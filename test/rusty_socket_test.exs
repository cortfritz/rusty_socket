defmodule RustySocketTest do
  use ExUnit.Case
  doctest RustySocket

  test "greets the world" do
    assert RustySocket.hello() == :world
  end
end
