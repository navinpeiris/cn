defmodule CnBench.MixProject do
  use Mix.Project

  def project, do: [app: :cn_bench, version: "0.1.0", elixir: "~> 1.18", deps: deps()]

  def application, do: [extra_applications: [:logger]]

  defp deps do
    [
      {:cn, path: ".."},
      {:tw_merge, "0.1.1"},
      {:tailwind_combine, "0.4.0"},
      {:tailwind_merge, "0.1.0"},
      {:twix, "0.3.0"},
      {:twm, "0.1.0"},
      {:turboprop, "0.4.2"},
      {:tails, "0.1.11"},
      gleam(:gg_cn, "1.0.0"),
      gleam(:global_value, "~> 1.0"),
      gleam(:gleam_regexp, "~> 1.0"),
      gleam(:gleam_stdlib, "~> 1.0")
    ]
  end

  defp gleam(app, version) do
    ebin = "../../_build/#{Mix.env()}/lib/#{app}/ebin"
    compile = "mkdir -p #{ebin} && erlc -I include -o #{ebin} src/*.erl"
    {app, version, compile: compile, app: false, manager: :make, override: true}
  end
end
