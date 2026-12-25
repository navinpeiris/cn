defmodule CnBench do
  defmodule TailwindMergeModule do
    use TailwindMerge
  end

  @seed {2026, 12, 25}
  @cold_slices 5
  @cold_slice_size 200
  @warm_calls 300
  @budget_ms 1_000
  @accuracy_calls 5_000

  def libraries do
    gg_cn = :gg_cn.new()

    [
      {"cn", &Cn.cn/1},
      {"tw_merge", &TwMerge.merge/1},
      {"tailwind_combine", &TailwindCombine.merge/1},
      {"tailwind_merge", &TailwindMergeModule.tw/1},
      {"gg_cn", &:gg_cn.tw_merge(gg_cn, Enum.join(&1, " "))},
      {"twm", &Twm.merge/1},
      {"turboprop", &Turboprop.Merge.merge/1},
      {"tails", &Tails.classes/1},
      {"twix", &Twix.tw/1}
    ]
  end

  def run do
    :rand.seed(:exsss, @seed)
    cases = "data/cases.json" |> File.read!() |> JSON.decode!() |> Enum.shuffle()
    {timed, rest} = Enum.split(cases, @cold_slices * @cold_slice_size + @warm_calls)
    timed = Enum.map(timed, fn [args, _expected] -> args end)
    {cold, warm} = Enum.split(timed, @cold_slices * @cold_slice_size)

    IO.puts("Elixir #{System.version()}, OTP #{System.otp_release()}, #{cpu()}\n")

    sample = Enum.take(rest, @accuracy_calls)
    IO.puts("Compared with tailwind-merge on #{@accuracy_calls} calls")
    IO.puts("library            differs    raises")
    timeable = Enum.filter(libraries(), &worth_timing?(&1, sample))
    IO.puts("cn on all #{length(cases)} distinct calls: #{inspect(compare(&Cn.cn/1, cases))}\n")

    IO.puts("library            cold µs   warm µs  concurrent calls/s")

    for {name, merge} <- timeable do
      cold = cold |> Enum.chunk_every(@cold_slice_size) |> Enum.map(&time(&1, merge)) |> median()
      warm_time = best(fn -> time(warm, merge) end)
      throughput = 1_000_000 / best(fn -> concurrently(warm, merge) end)

      IO.puts(
        String.pad_trailing(name, 16) <>
          format(cold, 2, 10) <> format(warm_time, 2, 10) <> format(throughput, 0, 20)
      )
    end
  end

  defp worth_timing?({name, merge}, sample) do
    results = compare(merge, sample)
    raised = Map.get(results, :raised, 0)

    IO.puts(
      String.pad_trailing(name, 16) <>
        format(Map.get(results, :differs, 0), 0, 10) <> format(raised, 0, 10)
    )

    raised < length(sample) / 10
  end

  defp time(calls, merge) do
    {microseconds, _} = :timer.tc(fn -> each(calls, merge) end)
    microseconds / length(calls)
  end

  defp concurrently(calls, merge) do
    processes = System.schedulers_online()
    run = fn -> each(calls, merge) end

    {microseconds, _} =
      :timer.tc(fn ->
        1..processes |> Enum.map(fn _ -> Task.async(run) end) |> Task.await_many(:infinity)
      end)

    microseconds / (length(calls) * processes)
  end

  defp each([], _merge), do: :ok

  defp each([args | rest], merge) do
    attempt(merge, args)
    each(rest, merge)
  end

  defp best(measure) do
    measure.()
    deadline = System.monotonic_time(:millisecond) + @budget_ms

    Stream.repeatedly(measure)
    |> Stream.take_while(fn _ -> System.monotonic_time(:millisecond) < deadline end)
    |> Enum.min(fn -> measure.() end)
  end

  defp median(values), do: values |> Enum.sort() |> Enum.at(div(length(values), 2))

  defp compare(merge, cases) do
    cases
    |> Task.async_stream(
      fn [args, expected] ->
        case attempt(merge, args) do
          :raised -> :raised
          ^expected -> :same
          actual -> if(sorted(actual) == sorted(expected), do: :same, else: :differs)
        end
      end,
      timeout: :infinity,
      ordered: false
    )
    |> Enum.frequencies_by(fn {:ok, result} -> result end)
  end

  # Tails returns the right classes in another order, which makes no difference to CSS.
  defp sorted(classes), do: classes |> String.split() |> Enum.sort()

  defp attempt(merge, args) do
    merge.(args)
  rescue
    _ -> :raised
  catch
    _, _ -> :raised
  end

  defp format(number, decimals, width),
    do: (number / 1) |> :erlang.float_to_binary(decimals: decimals) |> String.pad_leading(width)

  defp cpu,
    do: "#{System.schedulers_online()} schedulers, #{:erlang.system_info(:system_architecture)}"
end

{:ok, _} = TwMerge.Cache.start_link([])
{:ok, _} = Twm.Cache.start_link([])
{:ok, _} = Turboprop.Cache.start_link([])
CnBench.run()
