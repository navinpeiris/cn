defmodule Cn.Application do
  @moduledoc false
  use Application

  @impl Application
  def start(_type, _args) do
    Cn.Cache.create()
    Supervisor.start_link([], strategy: :one_for_one, name: Cn.Supervisor)
  end
end
