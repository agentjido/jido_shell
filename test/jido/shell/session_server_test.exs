defmodule Jido.Shell.ShellSessionServerTest do
  use Jido.Shell.Case, async: true

  alias Jido.Shell.ShellSession
  alias Jido.Shell.ShellSessionServer

  @event_timeout 1_000

  defmodule RejectCancelBackend do
    @behaviour Jido.Shell.Backend

    alias Jido.Shell.Backend.Local

    @impl true
    defdelegate init(config), to: Local

    @impl true
    defdelegate terminate(state), to: Local

    @impl true
    defdelegate cwd(state), to: Local

    @impl true
    defdelegate cd(state, path), to: Local

    @impl true
    def execute(state, "wait_for_exit", [], _opts) do
      {:ok, worker} =
        Task.Supervisor.start_child(state.task_supervisor, fn ->
          receive do
            :exit -> exit(:worker_failed)
          end
        end)

      {:ok, worker, state}
    end

    def execute(state, command, args, opts), do: Local.execute(state, command, args, opts)

    @impl true
    def cancel(_state, _ref), do: {:error, :cancel_rejected}
  end

  # Raises or throws on request so tests can check that a faulty backend
  # cannot take down its session.
  defmodule FaultyBackend do
    @behaviour Jido.Shell.Backend

    @impl true
    def init(config), do: {:ok, config}

    @impl true
    def execute(_state, "raise", [], _opts), do: raise("execute exploded")
    def execute(_state, "throw", [], _opts), do: throw(:execute_thrown)

    def execute(state, "report_opts", [], opts) do
      send(state.test_pid, {:exec_opts, opts})
      send(state.session_pid, {:command_finished, {:ok, nil}})
      {:ok, make_ref(), state}
    end

    def execute(state, "move " <> path, [], _opts) do
      send(state.session_pid, {:command_finished, {:ok, {:state_update, %{cwd: path}}}})
      {:ok, make_ref(), state}
    end

    def execute(state, "hang", [], _opts), do: {:ok, make_ref(), state}

    @impl true
    def cancel(_state, _ref), do: raise("cancel exploded")

    @impl true
    def terminate(state) do
      send(state.test_pid, :terminate_called)
      throw(:terminate_thrown)
    end

    @impl true
    def cwd(state), do: {:ok, state.cwd, state}

    @impl true
    def cd(_state, _path), do: raise("cd exploded")
  end

  describe "start_link/1" do
    test "starts a session server" do
      session_id = ShellSession.generate_id()
      {:ok, pid} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      assert Process.alive?(pid)
    end

    test "registers with SessionRegistry" do
      session_id = ShellSession.generate_id()
      {:ok, _pid} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      assert {:ok, _pid} = ShellSession.lookup(session_id)
    end

    test "accepts explicit backend configuration" do
      session_id = ShellSession.generate_id()

      {:ok, _pid} =
        ShellSessionServer.start_link(
          session_id: session_id,
          workspace_id: "test",
          backend: {Jido.Shell.Backend.Local, %{}}
        )

      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert state.backend == Jido.Shell.Backend.Local
    end
  end

  describe "get_state/1" do
    test "returns the session state" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test_ws")

      {:ok, state} = ShellSessionServer.get_state(session_id)

      assert state.id == session_id
      assert state.workspace_id == "test_ws"
      assert state.cwd == "/"
    end

    test "respects initial options" do
      session_id = ShellSession.generate_id()

      {:ok, _} =
        ShellSessionServer.start_link(
          session_id: session_id,
          workspace_id: "test",
          cwd: "/home/user",
          env: %{"FOO" => "bar"}
        )

      {:ok, state} = ShellSessionServer.get_state(session_id)

      assert state.cwd == "/home/user"
      assert state.env == %{"FOO" => "bar"}
    end

    test "returns canonical state identity" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test_ws")

      assert {:ok, %Jido.Shell.ShellSession.State{} = state} = ShellSessionServer.get_state(session_id)
      assert state.__struct__ == Jido.Shell.ShellSession.State
    end
  end

  describe "subscribe/3 and unsubscribe/2" do
    test "subscribes transport to events" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")

      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())

      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert MapSet.member?(state.transports, self())
    end

    test "unsubscribes transport" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")

      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())
      {:ok, :unsubscribed} = ShellSessionServer.unsubscribe(session_id, self())

      {:ok, state} = ShellSessionServer.get_state(session_id)
      refute MapSet.member?(state.transports, self())
    end

    test "removes transport when it crashes" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")

      transport =
        spawn(fn ->
          receive do
            :stop -> :ok
          end
        end)

      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, transport)

      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert MapSet.member?(state.transports, transport)

      Process.exit(transport, :kill)
      wait_until_transport_removed(session_id, transport)

      {:ok, state} = ShellSessionServer.get_state(session_id)
      refute MapSet.member?(state.transports, transport)
    end
  end

  describe "run_command/3" do
    test "adds command to history and broadcasts events" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())

      {:ok, :accepted} = ShellSessionServer.run_command(session_id, "echo hello")

      assert_receive {:jido_shell_session, ^session_id, {:command_started, "echo hello"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, {:output, "hello\n"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout

      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert "echo hello" in state.history
    end

    test "broadcasts error for unknown command" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())

      {:ok, :accepted} = ShellSessionServer.run_command(session_id, "unknown_cmd")

      assert_receive {:jido_shell_session, ^session_id, {:command_started, "unknown_cmd"}}, @event_timeout

      assert_receive {:jido_shell_session, ^session_id, {:error, %Jido.Shell.Error{code: {:shell, :unknown_command}}}},
                     @event_timeout
    end

    test "broadcasts busy error when command already running" do
      session_id = ShellSession.generate_id()
      {:ok, _server_pid} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())

      {:ok, :accepted} = ShellSessionServer.run_command(session_id, "sleep 5")
      assert_receive {:jido_shell_session, ^session_id, {:command_started, "sleep 5"}}, @event_timeout

      assert {:error, %Jido.Shell.Error{code: {:shell, :busy}}} =
               ShellSessionServer.run_command(session_id, "echo second")

      assert_receive {:jido_shell_session, ^session_id, {:error, %Jido.Shell.Error{code: {:shell, :busy}}}},
                     @event_timeout

      {:ok, :cancelled} = ShellSessionServer.cancel(session_id)
    end

    test "executes pwd command with session cwd" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test", cwd: "/home/user")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())

      {:ok, :accepted} = ShellSessionServer.run_command(session_id, "pwd")

      assert_receive {:jido_shell_session, ^session_id, {:command_started, "pwd"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, {:output, "/home/user\n"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout
    end

    test "clears current_command after completion" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())

      {:ok, :accepted} = ShellSessionServer.run_command(session_id, "echo test")

      assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout

      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert state.current_command == nil
    end

    test "handles cast-based command execution and cancellation paths" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())
      {:ok, server_pid} = ShellSession.lookup(session_id)

      GenServer.cast(server_pid, {:run_command, "echo cast", []})
      assert_receive {:jido_shell_session, ^session_id, {:command_started, "echo cast"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, {:output, "cast\n"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout

      # Idle cancel cast should be a no-op with explicit invalid transition handling internally.
      GenServer.cast(server_pid, :cancel)
      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert state.current_command == nil
    end

    test "broadcasts command_crashed when monitored command exits unexpectedly" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())
      {:ok, server_pid} = ShellSession.lookup(session_id)

      {:ok, :accepted} = ShellSessionServer.run_command(session_id, "sleep 1")
      assert_receive {:jido_shell_session, ^session_id, {:command_started, "sleep 1"}}, @event_timeout
      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert %{ref: ref, task: task_pid} = state.current_command

      send(server_pid, {:DOWN, ref, :process, task_pid, :boom})
      assert_receive {:jido_shell_session, ^session_id, {:command_crashed, :boom}}, @event_timeout
    end

    test "ignores late command events and late finished messages after cancellation" do
      session_id = ShellSession.generate_id()
      {:ok, _} = ShellSessionServer.start_link(session_id: session_id, workspace_id: "test")
      {:ok, server_pid} = ShellSession.lookup(session_id)

      send(server_pid, {:command_event, {:output, "late"}})
      send(server_pid, {:command_finished, {:ok, nil}})

      {:ok, state} = ShellSessionServer.get_state(session_id)
      assert state.current_command == nil
    end
  end

  describe "cancel/1" do
    @tag capture_log: true
    test "clears the command on worker exit after the backend rejects cancellation" do
      session_id = ShellSession.generate_id()
      task_supervisor = start_supervised!(Task.Supervisor)

      {:ok, _pid} =
        ShellSessionServer.start_link(
          session_id: session_id,
          workspace_id: "test",
          backend: {RejectCancelBackend, %{task_supervisor: task_supervisor}}
        )

      assert {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())
      assert {:ok, :accepted} = ShellSessionServer.run_command(session_id, "wait_for_exit")
      assert {:ok, %{current_command: %{task: worker}}} = ShellSessionServer.get_state(session_id)

      assert {:error, %Jido.Shell.Error{code: {:command, :cancel_failed}, context: %{reason: :cancel_rejected}}} =
               ShellSessionServer.cancel(session_id)

      assert {:ok, %{current_command: %{task: ^worker}}} = ShellSessionServer.get_state(session_id)

      send(worker, :exit)
      assert_receive {:jido_shell_session, ^session_id, {:command_crashed, :worker_failed}}, @event_timeout
      assert {:ok, %{current_command: nil}} = ShellSessionServer.get_state(session_id)

      assert {:ok, :accepted} = ShellSessionServer.run_command(session_id, "echo retry")
      assert_receive {:jido_shell_session, ^session_id, {:output, "retry\n"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout
    end
  end

  describe "faulty backends" do
    setup do
      session_id = ShellSession.generate_id()

      # start, not start_link: the stop test must not take the test process down.
      {:ok, pid} =
        GenServer.start(
          ShellSessionServer,
          [session_id: session_id, workspace_id: "test", backend: {FaultyBackend, %{test_pid: self()}}],
          name: ShellSession.via_registry(session_id)
        )

      on_exit(fn -> if Process.alive?(pid), do: Process.exit(pid, :kill) end)
      {:ok, :subscribed} = ShellSessionServer.subscribe(session_id, self())
      %{session_id: session_id, pid: pid}
    end

    test "turns execute exceptions and throws into start_failed errors", %{session_id: session_id, pid: pid} do
      assert {:error,
              %Jido.Shell.Error{
                code: {:command, :start_failed},
                context: %{line: "raise", reason: {:backend_exception, "execute exploded"}}
              }} = ShellSessionServer.run_command(session_id, "raise")

      assert {:error,
              %Jido.Shell.Error{
                code: {:command, :start_failed},
                context: %{line: "throw", reason: {:backend_throw, :throw, :execute_thrown}}
              }} = ShellSessionServer.run_command(session_id, "throw")

      assert Process.alive?(pid)
      assert {:ok, %{history: [], current_command: nil}} = ShellSessionServer.get_state(session_id)
    end

    test "reports a raising cancel and keeps the command", %{session_id: session_id} do
      assert {:ok, :accepted} = ShellSessionServer.run_command(session_id, "hang")

      assert {:error,
              %Jido.Shell.Error{
                code: {:command, :cancel_failed},
                context: %{line: "hang", reason: {:backend_exception, "cancel exploded"}}
              }} = ShellSessionServer.cancel(session_id)

      assert_receive {:jido_shell_session, ^session_id, {:error, %Jido.Shell.Error{code: {:command, :cancel_failed}}}},
                     @event_timeout

      assert {:ok, %{current_command: %{line: "hang"}}} = ShellSessionServer.get_state(session_id)
    end

    test "keeps the new cwd when the backend cd raises", %{session_id: session_id} do
      assert {:ok, :accepted} = ShellSessionServer.run_command(session_id, "move /next")
      assert_receive {:jido_shell_session, ^session_id, {:cwd_changed, "/next"}}, @event_timeout
      assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout
      assert {:ok, %{cwd: "/next", current_command: nil}} = ShellSessionServer.get_state(session_id)
    end

    test "stops cleanly when cancel and terminate fail during shutdown", %{session_id: session_id, pid: pid} do
      assert {:ok, :accepted} = ShellSessionServer.run_command(session_id, "hang")
      assert :ok = GenServer.stop(pid)
      assert_received :terminate_called
    end

    test "passes execution limits from strings, nested maps and keyword lists", %{session_id: session_id} do
      run = fn opts ->
        {:ok, :accepted} = ShellSessionServer.run_command(session_id, "report_opts", opts)
        assert_receive {:exec_opts, exec_opts}, @event_timeout
        assert_receive {:jido_shell_session, ^session_id, :command_done}, @event_timeout
        {Keyword.get(exec_opts, :timeout), Keyword.get(exec_opts, :output_limit)}
      end

      assert {250, 1024} =
               run.(execution_context: %{"limits" => %{"max_runtime_ms" => "250", "max_output_bytes" => 1024}})

      assert {75, 64} = run.(execution_context: [limits: [max_runtime_ms: 75], max_output_bytes: "64"])

      # Zero, negative, partly numeric and non-map limits are ignored.
      assert {nil, nil} =
               run.(execution_context: %{limits: %{max_runtime_ms: 0, max_output_bytes: "12kb"}})

      assert {nil, nil} = run.(execution_context: %{limits: "fast", max_runtime_ms: -5})
      assert {nil, nil} = run.(execution_context: %{limits: [1, 2]})
    end
  end

  describe "invalid backend specs" do
    test "rejects a backend spec that is not a module" do
      Process.flag(:trap_exit, true)

      assert {:error, %Jido.Shell.Error{code: {:session, :invalid_state_transition}, context: context}} =
               ShellSessionServer.start_link(
                 session_id: ShellSession.generate_id(),
                 workspace_id: "test",
                 backend: "local"
               )

      assert context.reason == {:invalid_backend_spec, "local"}
    end
  end

  describe "missing session handling" do
    test "returns typed errors instead of exiting for missing sessions" do
      missing = "missing-session"

      assert {:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
               ShellSessionServer.subscribe(missing, self())

      assert {:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
               ShellSessionServer.unsubscribe(missing, self())

      assert {:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
               ShellSessionServer.get_state(missing)

      assert {:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
               ShellSessionServer.run_command(missing, "echo hi")

      assert {:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
               ShellSessionServer.cancel(missing)
    end

    test "returns invalid session ID errors for malformed identifiers" do
      assert {:error, %Jido.Shell.Error{code: {:session, :invalid_session_id}}} =
               ShellSessionServer.get_state(nil)
    end

    test "handles registry entries that are not live session servers" do
      session_id = "fake-#{System.unique_integer([:positive])}"
      parent = self()

      pid =
        spawn(fn ->
          {:ok, _} = Registry.register(Jido.Shell.SessionRegistry, session_id, nil)
          send(parent, :registered)

          receive do
            {:"$gen_call", _from, _msg} -> exit(:not_a_server)
          end
        end)

      assert_receive :registered, @event_timeout
      assert Process.alive?(pid)

      assert {:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
               ShellSessionServer.get_state(session_id)
    end
  end

  defp wait_until_transport_removed(session_id, transport, attempts \\ 100)
  defp wait_until_transport_removed(_session_id, _transport, 0), do: :ok

  defp wait_until_transport_removed(session_id, transport, attempts) do
    case ShellSessionServer.get_state(session_id) do
      {:ok, %{transports: transports}} ->
        if MapSet.member?(transports, transport) do
          Process.sleep(10)
          wait_until_transport_removed(session_id, transport, attempts - 1)
        else
          :ok
        end

      _ ->
        Process.sleep(10)
        wait_until_transport_removed(session_id, transport, attempts - 1)
    end
  end
end
