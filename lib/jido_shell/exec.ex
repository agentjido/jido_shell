defmodule Jido.Shell.Exec do
  @moduledoc """
  Generic command execution helpers for shell-backed workflows.
  """

  @doc """
  Runs `command` through `shell_agent_mod.run/3` and trims the output.

  The `:timeout` option sets the limit in milliseconds (default `60_000`).
  Errors from the agent are returned unchanged.
  """
  @spec run(module(), String.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def run(shell_agent_mod, session_id, command, opts \\ [])
      when is_atom(shell_agent_mod) and is_binary(session_id) and is_binary(command) do
    timeout = Keyword.get(opts, :timeout, 60_000)

    case shell_agent_mod.run(session_id, command, timeout: timeout) do
      {:ok, output} -> {:ok, String.trim(output)}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Runs `command` after changing to `cwd`, with the same options as `run/4`.

  The directory is quoted with `escape_path/1`.
  """
  @spec run_in_dir(module(), String.t(), String.t(), String.t(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def run_in_dir(shell_agent_mod, session_id, cwd, command, opts \\ [])
      when is_atom(shell_agent_mod) and is_binary(session_id) and is_binary(cwd) and
             is_binary(command) do
    wrapped = "cd #{escape_path(cwd)} && #{command}"
    run(shell_agent_mod, session_id, wrapped, opts)
  end

  @doc """
  Quotes `path` as one single-quoted shell word.

      iex> Jido.Shell.Exec.escape_path("it's here")
      "'it'\\\\''s here'"
  """
  @spec escape_path(String.t()) :: String.t()
  def escape_path(path) when is_binary(path) do
    "'#{String.replace(path, "'", "'\\''")}'"
  end
end
