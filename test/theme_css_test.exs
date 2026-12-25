defmodule Cn.ThemeCssTest do
  use ExUnit.Case, async: true

  import Cn.Fixtures

  alias Cn.Config
  alias Cn.Engine
  alias Cn.ThemeCss

  @moduletag :tmp_dir

  @globals """
  @import "tailwindcss";
  @import "./theme.css" layer(theme);
  @import url("./tokens/type.css");

  /* --radius-legacy: 2px; a comment is not a declaration */
  @theme {
    --radius-card: 1.25rem;
    --radius-pill: 9999px;
    --shadow-panel: 0 30px 70px -20px rgb(0 0 0 / 0.75);
    --color-brand: oklch(0.6 0.2 250);
    --font-display: "Inter", sans-serif;
    --font-weight-heavy: 650;
    --spacing-gutter: 2rem;
    --breakpoint-wide: 96rem;
    --container-prose: 65ch;
    --ease-snappy: cubic-bezier(0.2, 0, 0, 1);
    --blur-glass: 12px;
    --drop-shadow-lift: 0 4px 8px rgb(0 0 0 / 0.2);
    --inset-shadow-well: inset 0 2px 4px rgb(0 0 0 / 0.2);
    --text-shadow-crisp: 0 1px 0 #fff;
    --perspective-stage: 1200px;
    --aspect-poster: 2 / 3;
  }

  @layer base {
    @theme inline {
      --animate-shimmer: shimmer 2s linear infinite;
    }
  }
  """

  defp write(dir, files) do
    for {name, contents} <- files do
      path = Path.join(dir, name)
      path |> Path.dirname() |> File.mkdir_p!()
      File.write!(path, contents)
    end
  end

  defp write_globals(dir) do
    write(dir, %{
      "app/globals.css" => @globals,
      "app/theme.css" =>
        "@theme {\n  --tracking-display: -0.02em;\n  --leading-display: 1.05;\n}",
      "app/tokens/type.css" => """
      @theme inline {
        --text-display: 3rem;
        --text-display--line-height: 1.1;
        --text-display--letter-spacing: -0.02em;
        --text-eyebrow: 0.75rem;
      }
      """
    })

    Path.join(dir, "app/globals.css")
  end

  defp theme(paths) do
    {options, _files} = paths |> List.wrap() |> ThemeCss.read()
    Map.new(Config.merge(Config.default(), options).theme)
  end

  defp theme(dir, css) do
    write(dir, %{"theme.css" => css})
    dir |> Path.join("theme.css") |> theme()
  end

  defp merger(options) do
    {tables, _files} = Config.build(options)
    &Engine.merge(&1, tables)
  end

  defp relative(files, dir), do: Enum.map(files, &Path.relative_to(&1, dir))

  test "names declared in @theme conflict like Tailwind's own", %{tmp_dir: dir} do
    css = write_globals(dir)
    cn = merger(css: css)

    assert_merges(load("custom_configs")["theme_css"], cn)
    assert cn.("rounded-legacy rounded-lg") == "rounded-legacy rounded-lg"

    assert Enum.take(theme(css)["radius"], -2) == ["card", "pill"]
    refute "display--line-height" in theme(css)["text"]
    refute "brand" in theme(css)["color"]
  end

  test "reports every stylesheet it read, entry first", %{tmp_dir: dir} do
    {_options, files} = ThemeCss.read([write_globals(dir)])
    assert relative(files, dir) == ["app/globals.css", "app/theme.css", "app/tokens/type.css"]
  end

  test "`use Cn` recompiles when a stylesheet changes", %{tmp_dir: dir} do
    css = write_globals(dir)

    [{module, _bytecode}] =
      Code.compile_string("""
      defmodule Cn.ThemeCssTest.FromStylesheet do
        use Cn, css: #{inspect(css)}
        def stylesheets, do: @external_resource
      end
      """)

    assert module.cn("rounded-card rounded-lg") == "rounded-lg"

    assert module.stylesheets() |> relative(dir) |> Enum.sort() ==
             ["app/globals.css", "app/theme.css", "app/tokens/type.css"]
  end

  test "a reset replaces the default scale", %{tmp_dir: dir} do
    css = "@theme {\n  --radius-*: initial;\n  --radius-card: 1.25rem;\n  --shadow-*: initial;\n}"
    theme = theme(dir, css)
    assert theme["radius"] == ["card"]
    assert theme["shadow"] == []

    assert_merges(
      load("custom_configs")["theme_css_reset"],
      merger(css: Path.join(dir, "theme.css"))
    )
  end

  test "a reset drops the names declared before it, imported ones included", %{tmp_dir: dir} do
    write(dir, %{"partial.css" => "@theme {\n  --radius-old: 1px;\n}"})

    theme =
      theme(dir, """
      @import "./partial.css";
      @theme {
        --radius-early: 2px;
        --radius-*: initial;
        --radius-card: 1.25rem;
        --shadow-early: 0 1px 2px #000;
      }
      @theme {
        --shadow-*: initial;
        --shadow-late: 0 2px 4px #000;
      }
      """)

    assert theme["radius"] == ["card"]
    assert theme["shadow"] == ["late"]
  end

  test "a single name can be reset", %{tmp_dir: dir} do
    css = "@theme {\n  --radius-card: 1px;\n  --radius-pill: 1px;\n  --radius-card: initial;\n}"
    assert List.last(theme(dir, css)["radius"]) == "pill"
    refute "card" in theme(dir, css)["radius"]
  end

  test "declarations after a nested block are read", %{tmp_dir: dir} do
    theme =
      theme(dir, """
      @theme inline {
        --animate-in: enter 0.15s ease;
        @keyframes enter {
          from {
            opacity: 0;
          }
        }
        --animate-accordion-down: accordion-down 0.2s ease-out;
        --text-hero: 4rem;
      }
      """)

    assert Enum.take(theme["animate"], -2) == ["in", "accordion-down"]
    assert "hero" in theme["text"]
  end

  test "strings can contain comments, braces and semicolons", %{tmp_dir: dir} do
    css = ~S"""
    @theme {
      --animate-a: "/* } ; \" ";
      --animate-b: '{ */ \' ;';
      --radius-*: 1px;
      --unrelated: 1px;
    }
    .card { --radius-nope: 1px; }
    """

    assert Enum.take(theme(dir, css)["animate"], -2) == ["a", "b"]
    refute "nope" in theme(dir, css)["radius"]
  end

  test "imports resolve the way Tailwind resolves packages", %{tmp_dir: dir} do
    write(dir, %{
      "node_modules/tailwindcss/package.json" => ~S({"style": "index.css"}),
      "node_modules/tailwindcss/index.css" => "@theme default {\n  --radius-tailwind: 1px;\n}",
      "node_modules/tw-anim/package.json" => ~S({"exports": {
        ".": {"style": "./dist/anim.css"},
        "./themes/*.css": {"style": "./dist/themes/*.css"},
        "./*": ["./dist/other/*.css"]
      }}),
      "node_modules/tw-anim/dist/anim.css" =>
        "@theme inline {\n  --animate-in: enter 0.15s ease;\n  --animate-accordion-down: x;\n}",
      "node_modules/tw-anim/dist/themes/dense.css" => "@theme {\n  --spacing-dense: 0.125rem;\n}",
      "node_modules/tw-anim/dist/other/extra.css" => "@theme {\n  --blur-extra: 1px;\n}",
      "node_modules/one-export/package.json" => ~S({"exports": {"default": "./one.css"}}),
      "node_modules/one-export/one.css" => "@theme {\n  --blur-one: 1px;\n}",
      "node_modules/root-only/package.json" => ~S({"exports": {".": "./missing.css"}}),
      "node_modules/@acme/ui/package.json" => ~S({"style": "styles.css"}),
      "node_modules/@acme/ui/styles.css" => "@theme {\n  --radius-kit: 0.5rem;\n}",
      "node_modules/@acme/ui/tokens/type.css" => "@theme {\n  --text-kit: 0.8rem;\n}",
      "app/packages.css" => """
      @import "tailwindcss";
      @import "tw-anim";
      @import "tw-anim/themes/dense.css";
      @import "tw-anim/extra";
      @import "one-export";
      @import "one-export/missing.css";
      @import "root-only";
      @import "root-only/missing.css";
      @import "@acme/ui";
      @import "@acme/ui/tokens/type";
      @import "@acme/ui/missing";
      @import "@/styles/type.css";
      @import "not-installed";
      @source "../dist/*.js";

      @theme {
        --text-after-source: 1rem;
      }
      """
    })

    css = Path.join(dir, "app/packages.css")
    {_options, files} = ThemeCss.read([css])

    assert relative(files, dir) == [
             "app/packages.css",
             "node_modules/tw-anim/dist/anim.css",
             "node_modules/tw-anim/dist/themes/dense.css",
             "node_modules/tw-anim/dist/other/extra.css",
             "node_modules/one-export/one.css",
             "node_modules/@acme/ui/styles.css",
             "node_modules/@acme/ui/tokens/type.css"
           ]

    theme = theme(css)
    assert Enum.take(theme["animate"], -2) == ["in", "accordion-down"]
    assert "dense" in theme["spacing"]
    assert "kit" in theme["radius"]
    refute "tailwind" in theme["radius"]
    assert Enum.take(theme["text"], -2) == ["kit", "after-source"]

    cn = merger(css: css)
    assert cn.("animate-accordion-down animate-spin") == "animate-spin"
    assert cn.("rounded-kit rounded-lg") == "rounded-lg"
    assert cn.("text-kit text-sm") == "text-sm"
  end

  test "`--*: initial` resets every scale but colors", %{tmp_dir: dir} do
    theme = theme(dir, "@theme {\n  --text-gone: 1rem;\n  --*: initial;\n  --text-body: 1rem;\n}")

    assert theme["text"] == ["body"]
    assert theme["radius"] == []
    assert theme["spacing"] == ["px"]
    assert theme["color"] == Map.new(Config.default().theme)["color"]
  end

  test "`--spacing` after a reset brings back numeric spacing", %{tmp_dir: dir} do
    write(dir, %{
      "custom.css" => "@theme {\n  --*: initial;\n  --spacing: 4px;\n  --spacing-gutter: 2rem;\n}"
    })

    cn = merger(css: Path.join(dir, "custom.css"))
    assert cn.("p-2 p-4") == "p-4"
    assert cn.("w-8 w-gutter") == "w-gutter"
    assert cn.("m-px m-3") == "m-3"

    assert theme(dir, "@theme {\n  --spacing: 4px;\n  --spacing-*: initial;\n}")["spacing"] ==
             ["px"]
  end

  test "explicit options are applied after the stylesheet", %{tmp_dir: dir} do
    cn = merger(css: write_globals(dir), override: [theme: [radius: ["only"]]])

    assert cn.("rounded-only rounded-card") == "rounded-only rounded-card"
    assert cn.("shadow-panel shadow-sm") == "shadow-sm"
  end

  test "a partial listed next to its importer counts in the importer's cascade", %{tmp_dir: dir} do
    write(dir, %{
      "a/radius.css" => "@theme {\n  --radius-old: 1px;\n  --shadow-kept: 0 1px 2px #000;\n}",
      "z.css" =>
        "@import \"./a/radius.css\";\n@theme {\n  --radius-*: initial;\n  --radius-card: 1rem;\n}"
    })

    theme = theme([Path.join(dir, "a/radius.css"), Path.join(dir, "z.css")])
    assert theme["radius"] == ["card"]
    assert "kept" in theme["shadow"]
  end

  test "stylesheets that import each other are read once", %{tmp_dir: dir} do
    write(dir, %{
      "a.css" => "@import \"./b.css\";\n@theme {\n  --radius-a: 1px;\n}",
      "b.css" => "@import \"./a.css\";\n@theme {\n  --radius-b: 1px;\n}"
    })

    assert Enum.take(theme(Path.join(dir, "a.css"))["radius"], -2) == ["b", "a"]
  end

  test "a missing stylesheet is named, with the file that imported it", %{tmp_dir: dir} do
    assert_raise ArgumentError, ~r/cannot read css .*missing\.css: no such file/, fn ->
      ThemeCss.read([Path.join(dir, "missing.css")])
    end

    write(dir, %{"broken.css" => ~S(@import "./nope.css";)})

    assert_raise ArgumentError,
                 ~r/cannot read css .*nope\.css \(imported from .*broken\.css\)/,
                 fn ->
                   ThemeCss.read([Path.join(dir, "broken.css")])
                 end
  end
end
