defmodule Jido.Shell do
  @moduledoc """
  Jido.Shell v3: Virtual workspace shell for LLM-human collaboration.

  Jido.Shell provides a virtual shell environment embedded in the BEAM, designed as a
  shared workspace for humans and LLM agents using familiar shell semantics.

  ## Key Features

  - **Virtual by default** — In-memory VFS as primary mode
  - **Shared state** — Multiple accessors see and manipulate the same VFS
  - **Familiar interface** — Reuse LLMs' bash training with familiar commands
  - **Predictable** — Small API, synchronous execution, no hidden state
  - **AgentJido native** — First-class integration with Jido agents
  - **Observable** — Structured errors for debugging and agent reasoning
  - **Validated** — Zoi schemas ensure command arguments are well-typed

  ## Quick Start

      # Start a session with an in-memory filesystem
      {:ok, session} = Jido.Shell.Agent.new("my_workspace")

      # Run commands synchronously
      {:ok, "/\n"} = Jido.Shell.Agent.run(session, "pwd")
      {:ok, _listing} = Jido.Shell.Agent.run(session, "ls")

      :ok = Jido.Shell.Agent.stop(session)

  For streaming output, subscribe to a session with
  `Jido.Shell.ShellSessionServer.subscribe/2`.

  """

  @doc """
  Returns the current Jido.Shell version.

  ## Examples

      iex> {:ok, %Version{}} = Version.parse(Jido.Shell.version())

  """
  @spec version() :: String.t()
  def version do
    # Load the application spec so the version is available before the app starts.
    _ = Application.load(:jido_shell)
    :jido_shell |> Application.spec(:vsn) |> to_string()
  end
end
