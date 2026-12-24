defmodule JidoShellTest do
  use Jido.Shell.Case, async: true

  doctest Jido.Shell

  describe "version/0" do
    test "returns the application version" do
      assert Jido.Shell.version() == Mix.Project.config()[:version]
    end
  end
end
