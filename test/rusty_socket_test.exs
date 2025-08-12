defmodule RustySocketTest do
  use ExUnit.Case

  test "compiles and exposes API" do
    assert Code.ensure_loaded?(RustySocket)
  end
end
