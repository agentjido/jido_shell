# Migration Guide

This guide covers migration to the current hardening and namespace surface for `jido_shell`.

## 1. Session Namespace Renamed To ShellSession

Canonical session modules are now explicit:

- `Jido.Shell.ShellSession`
- `Jido.Shell.ShellSessionServer`
- `Jido.Shell.ShellSession.State`

Legacy module shims were removed:

- `Jido.Shell.Session`
- `Jido.Shell.SessionServer`
- `Jido.Shell.Session.State`

### Old -> new module mapping

- `Jido.Shell.Session` -> `Jido.Shell.ShellSession`
- `Jido.Shell.SessionServer` -> `Jido.Shell.ShellSessionServer`
- `Jido.Shell.Session.State` -> `Jido.Shell.ShellSession.State`

### Example update

Before (legacy API reference, no longer supported):

```elixir
{:ok, session_id} = Jido.Shell.Session.start_with_vfs("my_workspace")
{:ok, :accepted} = Jido.Shell.SessionServer.run_command(session_id, "echo hi")
```

After (canonical API):

```elixir
{:ok, session_id} = Jido.Shell.ShellSession.start_with_vfs("my_workspace")
{:ok, :accepted} = Jido.Shell.ShellSessionServer.run_command(session_id, "echo hi")
```

### Struct identity note

State identity is now canonicalized as `%Jido.Shell.ShellSession.State{}`.
Callers should use `Jido.Shell.ShellSession.State` in type specs and pattern matches.

## 2. Workspace IDs Are Strings

`workspace_id` is now `String.t()` across public APIs.

### Before

```elixir
{:ok, session_id} = Jido.Shell.ShellSession.start(:my_workspace)
```

### After

```elixir
{:ok, session_id} = Jido.Shell.ShellSession.start("my_workspace")
```

Invalid workspace identifiers now return structured errors:

```elixir
{:error, %Jido.Shell.Error{code: {:session, :invalid_workspace_id}}}
```

## 3. ShellSessionServer APIs Return Explicit Result Tuples

`Jido.Shell.ShellSessionServer` APIs return explicit success/error tuples and do not crash callers on missing sessions.

### Updated return shapes

- `subscribe/3` -> `{:ok, :subscribed} | {:error, Jido.Shell.Error.t()}`
- `unsubscribe/2` -> `{:ok, :unsubscribed} | {:error, Jido.Shell.Error.t()}`
- `get_state/1` -> `{:ok, Jido.Shell.ShellSession.State.t()} | {:error, Jido.Shell.Error.t()}`
- `run_command/3` -> `{:ok, :accepted} | {:error, Jido.Shell.Error.t()}`
- `cancel/1` -> `{:ok, :cancelled} | {:error, Jido.Shell.Error.t()}`

## 4. Agent APIs Preserve Tuple Semantics and Return Structured Errors

`Jido.Shell.Agent` returns typed errors for missing/invalid sessions instead of allowing process exits to leak.

### Example

```elixir
{:error, %Jido.Shell.Error{code: {:session, :not_found}}} =
  Jido.Shell.Agent.run("missing-session", "echo hi")
```

## 5. Interactive CLI Surface Is IEx-Only

The current public interactive surface supports:

- `mix jido_shell`
- `Jido.Shell.Transport.IEx`

The alternate rich UI mode is no longer part of the public release surface.

## 6. Command Parsing and Chaining Semantics

Top-level chaining is supported outside `bash`:

- `;` always continues
- `&&` short-circuits on error

Examples:

```text
echo one; echo two
mkdir /tmp && cd /tmp && pwd
```

Parser behavior is quote/escape aware and returns structured syntax errors for malformed input.

## 7. Command Validation and Execution Limits

Numeric commands (`sleep`, `seq`) return validation errors for invalid values instead of crashing.

Optional execution limits can be passed through `execution_context`:

```elixir
execution_context: %{
  limits: %{
    max_runtime_ms: 5_000,
    max_output_bytes: 50_000
  }
}
```

## 8. Network Policy Defaults

Sandboxed network-style commands are denied by default.

Allow access per command via `execution_context.network` allowlists (domains/ports).

## 9. Session Event Tuple

Session events are emitted as:

```elixir
{:jido_shell_session, session_id, event}
```

## 10. Sprite Lifecycle Module Renamed

The lifecycle helper module was renamed and the old name was removed:

- `Jido.Shell.SpriteLifecycle` -> `Jido.Shell.Environment.Sprite`

### Example update

Before (removed):

```elixir
{:ok, result} = Jido.Shell.SpriteLifecycle.provision(workspace_id, sprite_config)
teardown = Jido.Shell.SpriteLifecycle.teardown(session_id, sprite_name: workspace_id)
```

After (canonical):

```elixir
{:ok, result} = Jido.Shell.Environment.Sprite.provision(workspace_id, sprite_config)
teardown = Jido.Shell.Environment.Sprite.teardown(session_id, sprite_name: workspace_id)
```

## Consolidated Jido v3 compatibility

`jido_shell` is deprecated. `Jido.Shell` continues in
[jido_realm](https://github.com/agentjido/jido_realm); see
[jido_realm#62](https://github.com/agentjido/jido_realm/issues/62). The notes
below record the standalone package as checked on 2026-11-14 and apply to its
last releases.

`Jido.Shell.Agent` is a synchronous session API; it is not a `Jido.Agent`
implementation. Hosts own Action wrappers and Signal routing. Use consolidated
`jido` for both modules.

The public session contract keeps string session IDs, tuple results, and
`{:jido_shell_session, session_id, event}` notifications. A host must stop each
session when its owner is done. Workspace uses this same Shell API and the VFS
adapter contract. No core dependency is required in the Shell runtime.

The package tests check session events and file operations. The Workspace v3
boundary suite also checks file writes, shell reads, policy refusal, immutable
captures, and core Action/Signal calls in one graph. See the package result
record at `docs/plans/2026-11-14-v3-compatibility-result.md` for commands and limits.
