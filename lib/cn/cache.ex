defmodule Cn.Cache do
  @moduledoc false

  @max_entries 8192

  def max_entries, do: @max_entries

  def create, do: :ets.new(__MODULE__, [:named_table, :public, :set, read_concurrency: true])

  def fetch(id, classes, merge) do
    case lookup({id, classes}) do
      [{_key, result}] ->
        result

      [] ->
        classes = :binary.copy(classes)
        result = merge.(classes)
        if :ets.info(__MODULE__, :size) >= @max_entries, do: :ets.delete_all_objects(__MODULE__)
        :ets.insert(__MODULE__, {{id, classes}, result})
        result

      :not_running ->
        merge.(classes)
    end
  end

  defp lookup(key) do
    :ets.lookup(__MODULE__, key)
  rescue
    ArgumentError -> :not_running
  end
end
