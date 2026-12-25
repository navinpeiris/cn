defmodule Cn.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/navinpeiris/cn"

  def project do
    [
      app: :cn,
      name: "Cn",
      version: @version,
      description:
        "Fast Tailwind CSS v4 class merging for Elixir and Phoenix: joins conditional classes and resolves conflicts exactly like tailwind-merge.",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      package: package(),
      source_url: @source_url,
      docs: docs(),
      elixirc_paths: if(Mix.env() == :test, do: ["lib", "test/support"], else: ["lib"]),
      test_ignore_filters: [~r"^test/support/"],
      test_coverage: [summary: [threshold: 100], ignore_modules: [Cn.DefaultConfig, Cn.Fixtures]]
    ]
  end

  def application do
    [mod: {Cn.Application, []}]
  end

  def cli do
    [preferred_envs: [verify: :test]]
  end

  defp deps do
    [
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:rbtz_credo_checks, "~> 0.12", only: [:dev, :test], runtime: false}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url, "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"},
      files: ~w(lib mix.exs README.md COMPARISON.md CHANGELOG.md LICENSE NOTICE.md)
    ]
  end

  defp docs do
    [
      main: "readme",
      source_ref: "v#{@version}",
      extras: ["README.md", "COMPARISON.md", "CHANGELOG.md", "NOTICE.md", "LICENSE"]
    ]
  end

  defp aliases do
    [
      verify: [
        "compile --force --warnings-as-errors",
        "format --check-formatted",
        "test --cover --raise --warnings-as-errors",
        "credo --strict"
      ]
    ]
  end
end
