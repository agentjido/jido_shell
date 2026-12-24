defmodule Jido.Shell.Agent do
  @moduledoc """
  Agent-friendly API for Jido.Shell sessions.

  This module provides a simple, synchronous API suitable for
  Jido agents and other programmatic access patterns.

  ## Usage

      # Start a session
      {:ok, session} = Jido.Shell.Agent.new("my_workspace")

      # Run commands synchronously
      {:ok, output} = Jido.Shell.Agent.run(session, "ls")
      {:ok, output} = Jido.Shell.Agent.run(session, "cat file.txt")

      # Direct file operations
      :ok = Jido.Shell.Agent.write_file(session, "/path/to/file.txt", "content")
      {:ok, content} = Jido.Shell.Agent.read_file(session, "/path/to/file.txt")

      # Get session state
      {:ok, state} = Jido.Shell.Agent.state(session)

  """

  alias Jido.Shell.ShellSession
  alias Jido.Shell.ShellSessionServer

  @type session :: String.t() | pid()
  @type workspace_id :: String.t()
  @type result :: {:ok, String.t()} | {:error, Jido.Shell.Error.t()}

  @doc """
  Creates a new session with in-memory VFS.

  Returns the session ID which can be used for subsequent operations.
  """
  @spec new(workspace_id() | term(), keyword()) :: {:ok, session()} | {:error, term()}
  def new(workspace_id, opts \\ [])

  def new({adapter, _} = filesystem, opts) when is_atom(adapter),
    do: ShellSession.start_with_filesystem(filesystem, opts)

  def new(workspace_id, opts) when is_binary(workspace_id) do
    ShellSession.start_with_vfs(workspace_id, opts)
  end

  def new(workspace_id, _opts) do
    {:error, Jido.Shell.Error.session(:invalid_workspace_id, %{workspace_id: workspace_id})}
  end

  @doc """
  Runs a command and waits for completion.

  Returns the collected output or error.

  ## Options

  - `:timeout` - Receive timeout in milliseconds (default: 30000)
  - `:execution_context` - Per-command execution context passed to sandboxed commands
  """
  @spec run(session(), String.t(), keyword()) :: result()
  def run(session, command, opts \\ [])

  def run(pid, command, opts) when is_pid(pid) do
    with {:ok, state} <- ShellSessionServer.get_state(pid) do
      run_session(state.id, pid, command, opts)
    end
  end

  def run(session_id, command, opts), do: run_session(session_id, session_id, command, opts)

  defp run_session(session_id, pid, command, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)

    command_opts =
      opts
      |> Keyword.drop([:timeout])
      |> Keyword.update(:execution_context, %{max_runtime_ms: timeout}, fn ctx ->
        Map.put_new(ctx, :max_runtime_ms, timeout)
      end)

    case ShellSessionServer.subscribe(pid, self()) do
      {:ok, :subscribed} ->
        drain_session_events(session_id)

        result =
          case ShellSessionServer.run_command(pid, command, command_opts) do
            {:ok, :accepted} -> collect_output(session_id, command, [], timeout, false)
            {:error, _} = error -> error
          end

        _ = ShellSessionServer.unsubscribe(pid, self())
        result

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Runs multiple commands in sequence.
  """
  @spec run_all(session(), [String.t()], keyword()) :: [{String.t(), result()}]
  def run_all(session_id, commands, opts \\ []) do
    Enum.map(commands, fn cmd ->
      {cmd, run(session_id, cmd, opts)}
    end)
  end

  @doc """
  Reads a file from the session's VFS.
  """
  @spec read_file(session(), String.t()) :: {:ok, binary()} | {:error, Jido.Shell.Error.t()}
  def read_file(session_id, path) do
    with {:ok, state} <- ShellSessionServer.get_state(session_id) do
      full_path = resolve_path(state.cwd, path)
      Jido.Shell.VFS.read_file(state.workspace_id, full_path)
    end
  end

  @doc """
  Writes a file to the session's VFS.
  """
  @spec write_file(session(), String.t(), binary()) :: :ok | {:error, Jido.Shell.Error.t()}
  def write_file(session_id, path, content) do
    with {:ok, state} <- ShellSessionServer.get_state(session_id) do
      full_path = resolve_path(state.cwd, path)
      Jido.Shell.VFS.write_file(state.workspace_id, full_path, content)
    end
  end

  @doc """
  Lists directory contents.
  """
  @spec list_dir(session(), String.t()) :: {:ok, [map()]} | {:error, Jido.Shell.Error.t()}
  def list_dir(session_id, path \\ ".") do
    with {:ok, state} <- ShellSessionServer.get_state(session_id) do
      full_path = resolve_path(state.cwd, path)
      Jido.Shell.VFS.list_dir(state.workspace_id, full_path)
    end
  end

  @doc """
  Gets the current session state.
  """
  @spec state(session()) :: {:ok, Jido.Shell.ShellSession.State.t()} | {:error, Jido.Shell.Error.t()}
  def state(session_id) do
    ShellSessionServer.get_state(session_id)
  end

  @doc """
  Gets the current working directory.
  """
  @spec cwd(session()) :: {:ok, String.t()} | {:error, Jido.Shell.Error.t()}
  def cwd(session_id) do
    with {:ok, state} <- state(session_id) do
      {:ok, state.cwd}
    end
  end

  @doc """
  Stops the session.
  """
  @spec stop(session()) :: :ok | {:error, :not_found}
  def stop(session_id) do
    ShellSession.stop(session_id)
  end

  # === Private ===

  defp collect_output(session_id, expected_command, acc, timeout, started?) do
    receive do
      {:jido_shell_session, ^session_id, {:command_started, ^expected_command}} ->
        collect_output(session_id, expected_command, acc, timeout, true)

      {:jido_shell_session, ^session_id, _event} when not started? ->
        collect_output(session_id, expected_command, acc, timeout, started?)

      {:jido_shell_session, ^session_id, {:output, chunk}} ->
        collect_output(session_id, expected_command, [chunk | acc], timeout, started?)

      {:jido_shell_session, ^session_id, {:output_stderr, chunk}} ->
        collect_output(session_id, expected_command, [chunk | acc], timeout, started?)

      {:jido_shell_session, ^session_id, {:cwd_changed, _}} ->
        collect_output(session_id, expected_command, acc, timeout, started?)

      {:jido_shell_session, ^session_id, :command_done} ->
        output = acc |> Enum.reverse() |> Enum.join()
        {:ok, output}

      {:jido_shell_session, ^session_id, {:error, error}} ->
        {:error, error}

      {:jido_shell_session, ^session_id, :command_cancelled} ->
        {:error, Jido.Shell.Error.command(:cancelled)}

      {:jido_shell_session, ^session_id, {:command_crashed, reason}} ->
        {:error, Jido.Shell.Error.command(:crashed, %{reason: reason})}
    after
      timeout ->
        {:error, Jido.Shell.Error.command(:timeout)}
    end
  end

  defp drain_session_events(session_id) do
    receive do
      {:jido_shell_session, ^session_id, _event} ->
        drain_session_events(session_id)
    after
      0 ->
        :ok
    end
  end

  defp resolve_path(_cwd, "/" <> _ = path), do: path
  defp resolve_path(cwd, path), do: Path.join(cwd, path) |> Path.expand()
end
