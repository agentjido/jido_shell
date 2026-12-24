defmodule Jido.Shell.Plumbline.Guardrails do
  @moduledoc false
  @behaviour Plumbline.Plugin
  alias Plumbline.{Check, Command}

  @impl true
  def check, do: Check.new!(:required, "guardrails", equals: 0)

  @impl true
  def command, do: Command.mix(~w(jido_shell.guardrails))
end
