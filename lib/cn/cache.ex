defmodule Cn.Cache do
  @moduledoc false

  @max_entries 8192

  def max_entries, do: @max_entries

  def create, do: :ets.new(__MODULE__, [:named_table, :public, :set, read_concurrency: true])

  def fetch(key, fun) do
    case :ets.lookup(__MODULE__, key) do
      [{_key, value}] ->
        value

      [] ->
        value = fun.()
        if :ets.info(__MODULE__, :size) >= @max_entries, do: :ets.delete_all_objects(__MODULE__)
        :ets.insert(__MODULE__, {key, value})
        value
    end
  end
end
