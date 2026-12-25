defmodule Cn.ThemeCss do
  @moduledoc false

  # Longest first, so `--text-shadow-x` is a text shadow. `--color-*` and `--font-*` are left
  # out because the default configuration already accepts any name on those scales.
  @scales ~w(
    inset-shadow
    drop-shadow
    text-shadow
    font-weight
    perspective
    breakpoint
    container
    tracking
    spacing
    leading
    animate
    radius
    shadow
    aspect
    blur
    ease
    text
  )

  # Phoenix writes `phoenix-colocated` while the app compiles, so it may not exist yet.
  @without_names ~w(tailwindcss phoenix-colocated)

  def scales, do: @scales

  def read(paths) do
    trees = Enum.map(paths, &read_tree/1)
    scales = trees |> Enum.reject(&imported_by_another?(&1, trees)) |> Enum.map(&scales/1)

    resets = scales |> Enum.flat_map(& &1.resets) |> Enum.uniq()
    names = scales |> Enum.reduce([], &merge_names(&2, &1.names)) |> Enum.map(&with_dots/1)
    numeric_spacing? = Enum.any?(scales, & &1.spacing?)

    override =
      for scale <- resets do
        {scale, kept_after_reset(scale, numeric_spacing?) ++ names_in(names, scale)}
      end

    extend = Enum.reject(names, fn {scale, _names} -> scale in resets end)

    {[extend: [theme: extend], override: [theme: override]],
     trees |> Enum.flat_map(& &1.files) |> Enum.uniq()}
  end

  # `--spacing-1_5` is how a theme names `p-1.5`.
  defp with_dots({scale, names}),
    do: {scale, names |> Enum.flat_map(&[&1, String.replace(&1, "_", ".")]) |> Enum.uniq()}

  # Tailwind keeps `p-px` through a spacing reset, and a later `--spacing` brings back `p-4`.
  defp kept_after_reset("spacing", true), do: ["px", :number]
  defp kept_after_reset("spacing", false), do: ["px"]
  defp kept_after_reset(_scale, _numeric_spacing?), do: []

  defp merge_names(names, more) do
    Enum.reduce(more, names, fn {scale, added}, names ->
      List.keystore(names, scale, 0, {scale, Enum.uniq(names_in(names, scale) ++ added)})
    end)
  end

  defp names_in(names, scale), do: names |> List.keyfind(scale, 0, {scale, []}) |> elem(1)

  defp imported_by_another?(%{files: [entry | _]} = tree, trees) do
    Enum.any?(trees, fn %{files: [other_entry | _] = files} ->
      other_entry != entry and entry in files and other_entry not in tree.files
    end)
  end

  defp read_tree(path) do
    entry = Path.expand(path)
    {files, declarations} = visit(entry, entry, {[], []})
    %{files: Enum.reverse(files), declarations: declarations}
  end

  defp visit(path, entry, {files, declarations} = acc) do
    if path in files do
      acc
    else
      css = path |> read_css!(entry) |> strip_comments()

      {files, declarations} =
        ~r/@import\s+["']([^"']+)["']/
        |> Regex.scan(css, capture: :all_but_first)
        |> Enum.reduce({[path | files], declarations}, fn [import], acc ->
          follow(import, path, entry, acc)
        end)

      {files, declarations ++ theme_declarations(css)}
    end
  end

  defp follow(import, from, entry, {files, declarations} = acc) do
    case resolve(import, from) do
      :skip ->
        acc

      {:missing, locations} ->
        IO.warn(
          "cannot find #{inspect(import)}, imported from #{Path.relative_to_cwd(from)}, " <>
            "so cn won't know the names in its @theme blocks",
          []
        )

        {locations ++ files, declarations}

      path ->
        visit(path, entry, acc)
    end
  end

  defp read_css!(path, entry) do
    case File.read(path) do
      {:ok, css} ->
        css

      {:error, reason} ->
        source = if path == entry, do: path, else: "#{path} (imported from #{entry})"
        raise ArgumentError, "cannot read css #{source}: #{:file.format_error(reason)}"
    end
  end

  defp strip_comments(css) do
    Regex.replace(
      ~r{("(?:[^"\\]++|\\[\s\S])*+"|'(?:[^'\\]++|\\[\s\S])*+')|/\*[\s\S]*?(?:\*/|$)},
      css,
      fn _match, string -> string end
    )
  end

  defp theme_declarations(css) do
    ~r/"(?:[^"\\]++|\\[\s\S])*+"|'(?:[^'\\]++|\\[\s\S])*+'|[{};]|[^"'{};]+/
    |> Regex.scan(css)
    |> Enum.reduce({"", [], []}, &read_token/2)
    |> elem(2)
    |> Enum.reverse()
  end

  defp read_token(["{"], {text, blocks, declarations}),
    do: {"", [String.trim(text) =~ ~r/^@theme\b/ | blocks], declarations}

  defp read_token([token], {text, blocks, declarations}) when token in [";", "}"] do
    declarations =
      with [true | _] <- blocks, [property, value] <- String.split(text, ":", parts: 2) do
        [
          {property |> String.trim() |> String.replace("\\", ""), String.trim(value)}
          | declarations
        ]
      else
        _ -> declarations
      end

    {"", if(token == "}", do: Enum.drop(blocks, 1), else: blocks), declarations}
  end

  defp read_token([token], {text, blocks, declarations}),
    do: {text <> token, blocks, declarations}

  defp scales(tree) do
    Enum.reduce(tree.declarations, %{names: [], resets: [], spacing?: false}, &declare/2)
  end

  defp declare({"--*", "initial"}, _acc), do: %{names: [], resets: @scales, spacing?: false}
  defp declare({"--spacing", value}, acc), do: %{acc | spacing?: value != "initial"}

  defp declare({property, value}, acc) do
    scale = Enum.find(@scales, &String.starts_with?(property, "--#{&1}-"))
    name = String.replace_prefix(property, "--#{scale}-", "")

    if scale == nil or name == "" or String.contains?(name, "--"),
      do: acc,
      else: declare(scale, name, value, acc)
  end

  defp declare(scale, "*", "initial", acc) do
    %{
      names: List.keydelete(acc.names, scale, 0),
      resets: [scale | acc.resets],
      spacing?: acc.spacing? and scale != "spacing"
    }
  end

  defp declare(_scale, "*", _value, acc), do: acc

  defp declare(scale, name, "initial", acc) do
    names = acc.names |> names_in(scale) |> List.delete(name)
    %{acc | names: List.keystore(acc.names, scale, 0, {scale, names})}
  end

  defp declare(scale, name, _value, acc),
    do: %{acc | names: merge_names(acc.names, [{scale, [name]}])}

  defp resolve(<<first, _rest::binary>> = import, from) when first in [?., ?/] do
    path = Path.expand(import, Path.dirname(from))
    find_file(path) || path
  end

  defp resolve(import, from) do
    [name | subpath] =
      Regex.run(~r{^((?:@[^/]*/)?[^/]+)(/.*)?$}, import, capture: :all_but_first)

    if name in @without_names or import =~ ~r{^(data:|https?://)},
      do: :skip,
      else: resolve_package(name, Enum.join(subpath), Path.dirname(from))
  end

  defp resolve_package(name, subpath, directory) do
    locations =
      for folder <- ["node_modules", "deps"],
          ancestor <- ancestors(directory),
          do: Path.join([ancestor, folder, name])

    Enum.find_value(locations, {:missing, locations}, &package_file(&1, subpath))
  end

  defp ancestors(directory) do
    case Path.dirname(directory) do
      ^directory -> [directory]
      parent -> [directory | ancestors(parent)]
    end
  end

  defp package_file(root, subpath) do
    case read_package(root) do
      %{"exports" => exports} ->
        target = export_target(exports, "." <> subpath)
        target && find_file(Path.expand(target, root))

      %{"style" => style} when subpath == "" ->
        find_file(Path.join(root, style))

      _ ->
        find_file(root <> subpath)
    end
  end

  defp read_package(root) do
    case root |> Path.join("package.json") |> File.read() do
      {:ok, json} -> JSON.decode!(json)
      {:error, _reason} -> %{}
    end
  end

  defp find_file(path),
    do: Enum.find([path, path <> ".css", Path.join(path, "index.css")], &File.regular?/1)

  defp export_target(exports, subpath) do
    if is_map(exports) and Enum.any?(exports, fn {key, _} -> String.starts_with?(key, ".") end) do
      export_condition(exports[subpath]) || export_pattern(exports, subpath)
    else
      if subpath == ".", do: export_condition(exports)
    end
  end

  defp export_pattern(exports, subpath) do
    exports
    |> Enum.flat_map(fn {key, target} ->
      with [prefix, suffix] <- String.split(key, "*"),
           true <- String.starts_with?(subpath, prefix) and String.ends_with?(subpath, suffix),
           size when size >= 0 <- byte_size(subpath) - byte_size(prefix) - byte_size(suffix) do
        [{byte_size(prefix), binary_part(subpath, byte_size(prefix), size), target}]
      else
        _ -> []
      end
    end)
    |> Enum.max_by(fn {prefix_size, _match, _target} -> prefix_size end, fn -> nil end)
    |> case do
      {_prefix_size, match, target} ->
        path = export_condition(target)
        path && String.replace(path, "*", match)

      nil ->
        nil
    end
  end

  defp export_condition(target) when is_binary(target), do: target

  defp export_condition(targets) when is_list(targets),
    do: Enum.find_value(targets, &export_condition/1)

  defp export_condition(%{} = conditions),
    do: export_condition(conditions["style"]) || export_condition(conditions["default"])

  defp export_condition(_target), do: nil
end
