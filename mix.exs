defmodule Jido.Shell.MixProject do
  use Mix.Project

  @version "3.0.0"
  @source_url "https://github.com/agentjido/jido_shell"
  @description "Virtual workspace shell for LLM-human collaboration in the AgentJido ecosystem"

  def project do
    [
      app: :jido_shell,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      test_load_filters: test_load_filters(),
      test_ignore_filters: [&String.starts_with?(&1, "test/plumbline/")],
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),

      # Test Coverage
      test_coverage: [
        tool: ExCoveralls,
        summary: [threshold: 90],
        coverage_options: [minimum_coverage: 90]
      ],

      # Dialyzer
      dialyzer: [
        plt_local_path: "priv/plts/project.plt",
        plt_core_path: "priv/plts/core.plt",
        plt_add_apps: [:mix],
        flags: [:error_handling, :unknown]
      ],

      # Package
      package: package(),

      # Documentation
      name: "Jido.Shell",
      description: @description,
      source_url: @source_url,
      homepage_url: @source_url,
      source_ref: "v#{@version}",
      docs: docs()
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.github": :test,
        "coveralls.html": :test,
        "coveralls.json": :test
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger, :ssh, :public_key],
      mod: {Jido.Shell.Application, []}
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      # Runtime dependencies
      {:jason, "~> 1.4"},
      {:uniq, "~> 0.6"},
      {:zoi, "~> 0.19.0 or ~> 0.20.0"},
      vfs_dep(),
      {:bash, "~> 0.6.0", optional: true},
      {:lua, "~> 1.0.0-rc.1"},

      # Dev/Test dependencies
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:excoveralls, "~> 0.18", only: [:dev, :test]},
      {:git_hooks, "~> 0.8", only: [:dev, :test], runtime: false},
      {:git_ops, "~> 2.9", only: :dev, runtime: false},
      {:mimic, "~> 2.0", only: :test},
      {:plumbline, "1.0.0-rc.1", only: plumbline_envs(), runtime: false},
      {:stream_data, "~> 1.0", only: [:dev, :test]},

      # Code generation
      {:igniter, "~> 0.7", optional: true}
    ]
  end

  # Plumbline requires Elixir 1.20. Keep the dependency in the lock on older versions.
  defp plumbline? do
    Version.match?(System.version(), "~> 1.20")
  end

  defp plumbline_envs do
    if plumbline?(), do: [:dev, :test], else: []
  end

  # The API contracts use Plumbline.APICase, so older Elixir versions skip them.
  defp test_load_filters do
    [
      fn path ->
        String.ends_with?(path, "_test.exs") and
          (plumbline?() or not String.starts_with?(path, "test/plumbline/"))
      end
    ]
  end

  defp vfs_dep do
    case System.get_env("JIDO_VFS_PATH") do
      nil -> {:jido_vfs, "~> 1.0"}
      path -> {:jido_vfs, path: Path.expand(path)}
    end
  end

  defp aliases do
    [
      setup: ["deps.get", "git_hooks.install"],
      test: "test --exclude flaky",
      q: ["quality"],
      quality: [
        "format --check-formatted",
        "jido_shell.guardrails",
        "compile --warnings-as-errors",
        "credo --strict",
        "dialyzer"
      ]
    ]
  end

  defp package do
    [
      files: package_files(),
      maintainers: ["Mike Hostetler"],
      licenses: ["Apache-2.0"],
      links: %{
        "Changelog" => "https://hexdocs.pm/jido_shell/changelog.html",
        "Discord" => "https://jido.run/discord",
        "Documentation" => "https://hexdocs.pm/jido_shell",
        "GitHub" => @source_url,
        "Website" => "https://jido.run"
      }
    ]
  end

  defp package_files do
    lib_files =
      "lib/**/*"
      |> Path.wildcard()
      |> Enum.reject(&File.dir?/1)

    lib_files ++
      ~w(mix.exs LICENSE README.md MIGRATION.md CHANGELOG.md CONTRIBUTING.md GUARDRAILS.md AGENTS.md usage-rules.md .formatter.exs)
  end

  defp docs do
    [
      main: "readme",
      source_ref: "v#{@version}",
      extras: [
        {"README.md", title: "Overview"},
        "MIGRATION.md",
        "CHANGELOG.md",
        "CONTRIBUTING.md",
        "GUARDRAILS.md",
        "LICENSE"
      ],
      groups_for_modules: [
        Core: [
          Jido.Shell,
          Jido.Shell.Agent,
          Jido.Shell.Backend,
          Jido.Shell.ShellSession,
          Jido.Shell.ShellSessionServer,
          Jido.Shell.ShellSession.State,
          Jido.Shell.Error
        ],
        Backends: [
          Jido.Shell.Backend.Bash,
          Jido.Shell.Backend.Lua,
          Jido.Shell.Backend.Local,
          Jido.Shell.Backend.Sprite,
          Jido.Shell.Backend.SSH,
          Jido.Shell.Backend.Bash.JidoInterop,
          Jido.Shell.Backend.Bash.VfsAdapter,
          Jido.Shell.Backend.Lua.JidoApi,
          Jido.Shell.Backend.Lua.Session,
          Jido.Shell.Backend.OutputLimiter
        ],
        Environments: [
          Jido.Shell.Environment,
          Jido.Shell.Environment.Sprite
        ],
        Execution: [
          Jido.Shell.Exec,
          Jido.Shell.StreamJson
        ],
        Sandbox: [
          Jido.Shell.Sandbox.Bash,
          Jido.Shell.Sandbox.NetworkPolicy
        ],
        Commands: ~r/Jido\.Shell\.Command.*/,
        "Virtual Filesystem": [
          Jido.Shell.VFS,
          Jido.Shell.VFS.Mount,
          Jido.Shell.VFS.MountTable
        ],
        Transports: [
          Jido.Shell.Transport.IEx
        ],
        Guardrails: [
          Jido.Shell.Guardrails,
          Jido.Shell.Guardrails.Rule
        ],
        "Mix Tasks": [
          Mix.Tasks.JidoShell,
          Mix.Tasks.JidoShell.Guardrails,
          Mix.Tasks.JidoShell.Install
        ],
        Internals: [
          Jido.Shell.CommandRunner,
          Jido.Shell.Application
        ]
      ]
    ]
  end
end
