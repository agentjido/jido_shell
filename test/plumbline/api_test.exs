# Plumbline requires Elixir 1.20. Older test lanes do not load it, so these
# contracts compile to nothing there and run only where Plumbline is available.
unless Code.ensure_loaded?(Plumbline.APICase) do
  defmodule Plumbline.APICase do
    @moduledoc false
    defmacro __using__(_opts), do: quote(do: import(Plumbline.APICase))
    defmacro public_api(_module, _block), do: nil
    defmacro internal(_module), do: nil
  end
end

defmodule Jido.Shell.PublicAPITest do
  use Plumbline.APICase, async: true

  public_api Jido.Shell do
    @spec version() :: String.t()
  end

  public_api Jido.Shell.Agent do
    @function list_dir: 1
    @function new: 1
    @function run: 2
    @function run_all: 2
    @spec cwd(session()) :: {:error, Jido.Shell.Error.t()} | {:ok, String.t()}
    @spec list_dir(session(), String.t()) :: {:error, Jido.Shell.Error.t()} | {:ok, [map()]}
    @spec new(term() | workspace_id(), keyword()) :: {:error, term()} | {:ok, session()}
    @spec read_file(session(), String.t()) :: {:error, Jido.Shell.Error.t()} | {:ok, binary()}
    @spec run(session(), String.t(), keyword()) :: result()
    @spec run_all(session(), [String.t()], keyword()) :: [{String.t(), result()}]
    @spec state(session()) ::
            {:error, Jido.Shell.Error.t()} | {:ok, Jido.Shell.ShellSession.State.t()}
    @spec stop(session()) :: :ok | {:error, :not_found}
    @spec write_file(session(), String.t(), binary()) :: :ok | {:error, Jido.Shell.Error.t()}
    @type result() :: {:error, Jido.Shell.Error.t()} | {:ok, String.t()}
    @type session() :: String.t() | pid()
    @type workspace_id() :: String.t()
  end

  public_api Jido.Shell.Backend do
    @callback cancel(state(), command_ref()) :: :ok | {:error, term()}
    @callback cd(state(), path :: String.t()) :: {:error, term()} | {:ok, state()}
    @callback configure_network(state(), policy :: map()) :: {:error, term()} | {:ok, state()}
    @callback cwd(state()) :: {:error, term()} | {:ok, String.t(), state()}
    @callback execute(state(), command :: String.t(), args :: [String.t()], exec_opts()) ::
                {:error, term()} | {:ok, command_ref(), state()}
    @callback init(config :: map()) :: {:error, term()} | {:ok, state()}
    @callback terminate(state()) :: :ok
    @optional_callbacks configure_network: 2
    @type command_ref() :: term()
    @type exec_opts() :: [
            dir: String.t(),
            env: %{optional(String.t()) => String.t()},
            timeout: pos_integer(),
            output_limit: pos_integer(),
            execution_context: map(),
            session_state: Jido.Shell.ShellSession.State.t()
          ]
    @type state() :: term()
  end

  public_api Jido.Shell.Backend.Bash do
  end

  public_api Jido.Shell.Backend.Bash.JidoInterop do
  end

  public_api Jido.Shell.Backend.Bash.VfsAdapter do
  end

  public_api Jido.Shell.Backend.Local do
  end

  public_api Jido.Shell.Backend.Lua do
  end

  public_api Jido.Shell.Backend.Lua.JidoApi do
    @function cat: 2
    @function cd: 2
    @function cp: 2
    @function echo: 2
    @function env: 2
    @function ls: 2
    @function mkdir: 2
    @function pwd: 2
    @function rm: 2
    @function seq: 2
    @function sleep: 2
    @function write: 2
    @spec context_key() :: atom()
    @spec install_globals(Lua.t()) :: Lua.t()
  end

  public_api Jido.Shell.Backend.Lua.Session do
    @function child_spec: 1
    @spec eval(pid(), String.t(), eval_context()) :: eval_result()
    @spec new(Lua.t()) :: GenServer.on_start()
    @spec stop(pid()) :: :ok
    @type eval_context() :: map()
    @type eval_result() :: {:error, Jido.Shell.Error.t()} | {:ok, nil | {:state_update, map()}}
  end

  public_api Jido.Shell.Backend.OutputLimiter do
    @spec check(non_neg_integer(), non_neg_integer(), nil | non_neg_integer()) ::
            {:limit_exceeded, Jido.Shell.Error.t()} | {:ok, non_neg_integer()}
  end

  public_api Jido.Shell.Backend.SSH do
  end

  public_api Jido.Shell.Backend.Sprite do
  end

  public_api Jido.Shell.Command do
    @callback name() :: String.t()
    @callback run(state :: Jido.Shell.ShellSession.State.t(), args :: map(), emit :: emit()) ::
                run_result()
    @callback schema() :: term()
    @callback summary() :: String.t()
    @type emit() :: (event :: term() -> :ok)
    @type run_result() :: {:error, Jido.Shell.Error.t()} | {:ok, term()}
  end

  public_api Jido.Shell.Command.Bash do
  end

  public_api Jido.Shell.Command.Cat do
  end

  public_api Jido.Shell.Command.Cd do
  end

  public_api Jido.Shell.Command.Cp do
  end

  public_api Jido.Shell.Command.Echo do
  end

  public_api Jido.Shell.Command.Env do
  end

  public_api Jido.Shell.Command.Help do
  end

  public_api Jido.Shell.Command.Ls do
  end

  public_api Jido.Shell.Command.Mkdir do
  end

  public_api Jido.Shell.Command.Parser do
    @spec parse(String.t()) :: {:error, term()} | {:ok, String.t(), [String.t()]}
    @spec parse_program(String.t()) :: {:error, term()} | {:ok, [command_entry()]}
    @type command_entry() :: %{operator: operator(), command: String.t(), args: [String.t()]}
    @type operator() :: :always | :and_if
  end

  public_api Jido.Shell.Command.Pwd do
  end

  public_api Jido.Shell.Command.Registry do
    @spec commands() :: %{required(String.t()) => module()}
    @spec list() :: [String.t()]
    @spec lookup(String.t()) :: {:error, :not_found} | {:ok, module()}
  end

  public_api Jido.Shell.Command.Rm do
  end

  public_api Jido.Shell.Command.Seq do
  end

  public_api Jido.Shell.Command.Sleep do
  end

  public_api Jido.Shell.Command.Write do
  end

  public_api Jido.Shell.CommandRunner do
    @function run: 3
    @spec execute(Jido.Shell.ShellSession.State.t(), String.t(), Jido.Shell.Command.emit()) ::
            Jido.Shell.Command.run_result()
    @spec execute_argv(
            Jido.Shell.ShellSession.State.t(),
            [String.t(), ...],
            Jido.Shell.Command.emit()
          ) :: Jido.Shell.Command.run_result()
    @spec run(pid(), Jido.Shell.ShellSession.State.t(), String.t(), keyword()) :: term()
  end

  public_api Jido.Shell.Environment do
    @callback provision(workspace_id :: String.t(), config :: map(), opts :: keyword()) ::
                {:error, term()} | {:ok, provision_result()}
    @callback status(session_id :: String.t(), opts :: keyword()) :: {:error, term()} | {:ok, map()}
    @callback teardown(session_id :: String.t(), opts :: keyword()) :: teardown_result()
    @optional_callbacks status: 2
    @type provision_result() :: %{
            :session_id => String.t(),
            :workspace_dir => String.t(),
            :workspace_id => String.t(),
            optional(:sprite_name) => String.t(),
            optional(atom()) => term()
          }
    @type teardown_result() :: %{
            teardown_verified: boolean(),
            teardown_attempts: pos_integer(),
            warnings: [String.t()] | nil
          }
  end

  public_api Jido.Shell.Environment.Sprite do
    @type provision_result() :: %{
            session_id: String.t(),
            sprite_name: String.t(),
            workspace_dir: String.t(),
            workspace_id: String.t()
          }
    @type teardown_result() :: Jido.Shell.Environment.teardown_result()
  end

  public_api Jido.Shell.Error do
    @function command: 1
    @function session: 1
    @function shell: 1
    @function validation: 2
    @function vfs: 2
    @spec category(t()) :: atom()
    @spec command(atom(), map()) :: t()
    @spec reason(t()) :: atom()
    @spec session(atom(), map()) :: t()
    @spec shell(atom(), map()) :: t()
    @spec validation(String.t(), list(), map()) :: t()
    @spec vfs(atom(), String.t(), map()) :: t()
    @struct __exception__: :optional, code: :optional, context: :optional, message: :optional
    @type error_code() :: atom() | {atom(), atom()}
    @type t() :: %Jido.Shell.Error{
            __exception__: term(),
            code: error_code(),
            context: map(),
            message: String.t()
          }
  end

  public_api Jido.Shell.Exec do
    @function run: 3
    @function run_in_dir: 4
    @spec escape_path(String.t()) :: String.t()
    @spec run(module(), String.t(), String.t(), keyword()) :: {:error, term()} | {:ok, String.t()}
    @spec run_in_dir(module(), String.t(), String.t(), String.t(), keyword()) ::
            {:error, term()} | {:ok, String.t()}
  end

  public_api Jido.Shell.Guardrails do
    @function check: 0
    @function check: 1
    @spec check(String.t(), options()) :: :ok | {:error, [violation()]}
    @spec configured_rules() :: [module()]
    @spec default_rules() :: [module()]
    @spec format_violations([violation()]) :: String.t()
    @type option() :: {:rules, [module()]}
    @type options() :: [option()]
    @type violation() ::
            {:collapsed_namespace_module, %{path: String.t(), line: pos_integer(), module: String.t()}}
            | {:legacy_layout_path, %{path: String.t()}}
  end

  public_api Jido.Shell.Guardrails.Rule do
    @callback check(project_root :: String.t()) :: :ok | [Jido.Shell.Guardrails.violation()]
  end

  public_api Jido.Shell.Sandbox.Bash do
    @spec execute(Jido.Shell.ShellSession.State.t(), String.t(), Jido.Shell.Command.emit()) ::
            execute_result()
    @spec statements(String.t()) :: [String.t()]
    @type execute_result() ::
            {:error, Jido.Shell.Error.t()}
            | {:error, term()}
            | {:ok, Jido.Shell.ShellSession.State.t()}
  end

  public_api Jido.Shell.Sandbox.NetworkPolicy do
    @spec enforce(String.t(), policy_context()) :: :ok | {:error, Jido.Shell.Error.t()}
    @type policy_context() :: keyword() | map()
  end

  public_api Jido.Shell.ShellSession do
    @function start: 1
    @function start_with_filesystem: 1
    @function start_with_filesystem_pid: 1
    @function start_with_vfs: 1
    @function teardown_workspace: 1
    @spec generate_id() :: String.t()
    @spec lookup(String.t() | pid()) :: {:error, :not_found} | {:ok, pid()}
    @spec start(workspace_id(), keyword()) ::
            {:error, Jido.Shell.Error.t() | term()} | {:ok, String.t()}
    @spec start_with_filesystem(Jido.VFS.filesystem(), keyword()) ::
            {:error, term()} | {:ok, String.t()}
    @spec start_with_filesystem_pid(Jido.VFS.filesystem(), keyword()) ::
            {:error, term()} | {:ok, pid()}
    @spec start_with_vfs(workspace_id(), keyword()) ::
            {:error, Jido.Shell.Error.t() | term()} | {:ok, String.t()}
    @spec stop(String.t() | pid()) :: :ok | {:error, :not_found | term()}
    @spec teardown_workspace(workspace_id(), keyword()) :: :ok | {:error, Jido.Shell.Error.t()}
    @spec via_registry(String.t()) :: {:via, Registry, {atom(), String.t()}}
    @type workspace_id() :: String.t()
  end

  public_api Jido.Shell.ShellSession.State do
    @spec add_to_history(t(), String.t()) :: t()
    @spec add_transport(t(), pid()) :: t()
    @spec clear_current_command(t()) :: t()
    @spec command_running?(t()) :: boolean()
    @spec new!(map()) :: t()
    @spec new(map()) :: {:error, term()} | {:ok, t()}
    @spec remove_transport(t(), pid()) :: t()
    @spec schema() :: term()
    @spec set_current_command(t(), map() | nil) :: t()
    @spec set_cwd(t(), String.t()) :: t()
    @struct backend: :optional,
            backend_state: :optional,
            current_command: :optional,
            cwd: :optional,
            env: :optional,
            history: :optional,
            id: :required,
            meta: :optional,
            transports: :optional,
            workspace_id: :required
    @type t() :: %Jido.Shell.ShellSession.State{
            backend: any(),
            backend_state: any() | nil | nil,
            current_command: any() | nil | nil,
            cwd: binary(),
            env: map(),
            history: [binary()],
            id: binary(),
            meta: map(),
            transports: any(),
            workspace_id: binary()
          }
  end

  public_api Jido.Shell.ShellSessionServer do
    @function child_spec: 1
    @function run_command: 2
    @function subscribe: 2
    @spec cancel(String.t() | pid()) :: {:error, Jido.Shell.Error.t()} | {:ok, :cancelled}
    @spec get_state(String.t() | pid()) ::
            {:error, Jido.Shell.Error.t()} | {:ok, Jido.Shell.ShellSession.State.t()}
    @spec run_command(String.t() | pid(), String.t(), keyword()) ::
            {:error, Jido.Shell.Error.t()} | {:ok, :accepted}
    @spec start_link(keyword()) :: GenServer.on_start()
    @spec subscribe(String.t() | pid(), pid(), keyword()) ::
            {:error, Jido.Shell.Error.t()} | {:ok, :subscribed}
    @spec unsubscribe(String.t() | pid(), pid()) ::
            {:error, Jido.Shell.Error.t()} | {:ok, :unsubscribed}
  end

  public_api Jido.Shell.StreamJson do
    @function run: 5
    @spec run(module(), module(), String.t(), String.t(), String.t(), keyword()) ::
            {:error, term()} | {:ok, String.t(), [map()]}
    @type event_callback() :: (map() -> any())
    @type fallback_eligible_callback() :: (term() -> boolean())
    @type heartbeat_callback() :: (non_neg_integer() -> any())
    @type mode_callback() :: (String.t() -> any())
    @type raw_line_callback() :: (String.t() -> any())
  end

  public_api Jido.Shell.Transport.IEx do
    @function attach: 1
    @function start: 1
    @spec attach(String.t(), keyword()) :: :ok | {:error, :not_found | Jido.Shell.Error.t()}
    @spec start(String.t(), keyword()) :: :ok | {:error, Jido.Shell.Error.t() | term()}
  end

  public_api Jido.Shell.VFS do
    @function mount: 3
    @function unmount_workspace: 1
    @spec delete(workspace_id(), path()) :: :ok | {:error, Jido.Shell.Error.t()}
    @spec exists?(workspace_id(), path()) :: boolean()
    @spec init() :: :ok
    @spec list_dir(workspace_id(), path()) :: {:error, Jido.Shell.Error.t()} | {:ok, [map()]}
    @spec list_mounts(workspace_id()) :: [Jido.Shell.VFS.Mount.t()]
    @spec mkdir(workspace_id(), path()) :: :ok | {:error, Jido.Shell.Error.t()}
    @spec mount(workspace_id(), path(), module(), keyword()) :: :ok | {:error, Jido.Shell.Error.t()}
    @spec read_file(workspace_id(), path()) :: {:error, Jido.Shell.Error.t()} | {:ok, binary()}
    @spec stat(workspace_id(), path()) :: {:error, Jido.Shell.Error.t()} | {:ok, map()}
    @spec unmount(workspace_id(), path()) :: :ok | {:error, Jido.Shell.Error.t()}
    @spec unmount_workspace(workspace_id(), keyword()) :: :ok | {:error, Jido.Shell.Error.t()}
    @spec write_file(workspace_id(), path(), binary()) :: :ok | {:error, Jido.Shell.Error.t()}
    @type path() :: String.t()
    @type workspace_id() :: String.t()
  end

  public_api Jido.Shell.VFS.Mount do
    @spec new(String.t(), module(), keyword()) :: {:error, term()} | {:ok, t()}
    @struct adapter: :optional,
            child_pid: :optional,
            filesystem: :optional,
            opts: :optional,
            ownership: :optional,
            path: :optional
    @type ownership() :: :none | :owned | :shared
    @type t() :: %Jido.Shell.VFS.Mount{
            adapter: module(),
            child_pid: nil | pid(),
            filesystem: Jido.VFS.filesystem(),
            opts: keyword(),
            ownership: ownership(),
            path: String.t()
          }
  end

  public_api Jido.Shell.VFS.MountTable do
    @function child_spec: 1
    @function unmount_workspace: 1
    @spec attach(String.t(), String.t(), Jido.VFS.filesystem()) :: :ok | {:error, term()}
    @spec init() :: :ok
    @spec list(String.t()) :: [Jido.Shell.VFS.Mount.t()]
    @spec mount(String.t(), String.t(), module(), keyword()) :: :ok | {:error, term()}
    @spec resolve(String.t(), String.t()) ::
            {:error, :no_mount} | {:ok, Jido.Shell.VFS.Mount.t(), String.t()}
    @spec unmount(String.t(), String.t()) :: :ok | {:error, :not_found}
    @spec unmount_workspace(String.t(), keyword()) :: :ok
  end

  public_api Mix.Tasks.JidoShell do
  end

  public_api Mix.Tasks.JidoShell.Guardrails do
  end

  public_api Mix.Tasks.JidoShell.Install do
  end
end
