// Records which theme classes Tailwind creates from a stylesheet, so that reading one can be compared
// with it. Each class is paired with one of Tailwind's own from the same group, whatever the theme.
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs"
import { delimiter, dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

const radius = (name) => `@theme { --radius-${name}: 1px; }`
const rounded = (...names) => names.map((name) => [`rounded-${name}`, "rounded-full"])
const packageJson = (contents) => JSON.stringify(contents)

const cases = {
  "relative imports": {
    "assets/css/app.css": `
      @import "./exact.css";
      @import "./no-extension";
      @import "./both";
      @import "./folder";
      @import "../shared/up";
      @import './layered' layer(theme);
      @import url("./url.css");`,
    "assets/css/exact.css": radius("exact"),
    "assets/css/no-extension.css": radius("no-extension"),
    "assets/css/both": radius("both-bare"),
    "assets/css/both.css": radius("both-css"),
    "assets/css/folder/index.css": radius("folder"),
    "assets/shared/up.css": `@import "./sibling"; ${radius("up")}`,
    "assets/shared/sibling.css": radius("sibling"),
    "assets/css/layered.css": radius("layered"),
    "assets/css/url.css": radius("url"),
    classes: rounded(
      "exact",
      "no-extension",
      "both-bare",
      "both-css",
      "folder",
      "up",
      "sibling",
      "layered",
      "url"
    ),
  },
  packages: {
    "assets/css/app.css": `
      @import "conditions";
      @import "conditions/themes/dense.css";
      @import "conditions/extra";
      @import "one-export";
      @import "style-field";
      @import "style-field/tokens/type";
      @import "@acme/ui";
      @import "@acme/ui/tokens/type.css";
      @import "index-only";
      @import "bare";
      @import "bare/theme";
      @import "above";
      @import "split/moved.css";`,
    "assets/node_modules/conditions/package.json": packageJson({
      exports: {
        ".": { import: "./dist/main.js", style: "./dist/main.css" },
        "./themes/*.css": { style: "./dist/themes/*.css" },
        "./*": ["./dist/other/*.css"],
      },
    }),
    "assets/node_modules/conditions/dist/main.css": radius("conditions"),
    "assets/node_modules/conditions/dist/themes/dense.css": radius("conditions-dense"),
    "assets/node_modules/conditions/dist/other/extra.css": radius("conditions-extra"),
    "assets/node_modules/one-export/package.json": packageJson({ exports: "./one.css" }),
    "assets/node_modules/one-export/one.css": radius("one-export"),
    "assets/node_modules/style-field/package.json": packageJson({ style: "main.css" }),
    "assets/node_modules/style-field/main.css": radius("style-field"),
    "assets/node_modules/style-field/tokens/type.css": radius("style-field-type"),
    "assets/node_modules/@acme/ui/package.json": packageJson({ style: "./styles" }),
    "assets/node_modules/@acme/ui/styles.css": radius("scoped"),
    "assets/node_modules/@acme/ui/tokens/type.css": radius("scoped-type"),
    "assets/node_modules/index-only/package.json": packageJson({ main: "index.js" }),
    "assets/node_modules/index-only/index.css": radius("index-only"),
    "assets/node_modules/bare/index.css": radius("bare"),
    "assets/node_modules/bare/theme.css": radius("bare-theme"),
    "node_modules/above/index.css": radius("above"),
    "assets/node_modules/split/package.json": packageJson({}),
    "node_modules/split/moved.css": radius("split"),
    classes: rounded(
      "conditions",
      "conditions-dense",
      "conditions-extra",
      "one-export",
      "style-field",
      "style-field-type",
      "scoped",
      "scoped-type",
      "index-only",
      "bare",
      "bare-theme",
      "above",
      "split"
    ),
  },
  "names with a decimal point": {
    "assets/css/app.css": String.raw`
      @theme {
        --spacing-*: initial;
        --spacing-1_5: 6px;
        --spacing-2\.5: 10px;
        --text-1_5: 1rem;
        --text-a_b: 1rem;
        --radius-3\.5: 1px;
      }`,
    classes: [
      ["p-1.5", "p-px"],
      ["p-1_5", "p-px"],
      ["p-2.5", "p-px"],
      ["p-3.5", "p-px"],
      ["text-1.5", "text-[1px]"],
      ["text-a_b", "text-[1px]"],
      ["text-a.b", "text-[1px]"],
      ["rounded-3.5", "rounded-full"],
      ["rounded-3_5", "rounded-full"],
    ],
  },
  resets: {
    "assets/css/app.css": String.raw`
      @theme { --radius-early: 1px; --text-early: 1rem; --blur-early: 1px; --shadow-kept: 0 0 red; }
      @theme {
        --radius-*: initial;
        --text-\*: initial;
        --blur-early: initial;
        --radius-late: 1px;
      }`,
    classes: [
      ["rounded-early", "rounded-full"],
      ["rounded-lg", "rounded-full"],
      ["rounded-late", "rounded-full"],
      ["text-early", "text-[1px]"],
      ["text-lg", "text-[1px]"],
      ["blur-early", "blur-none"],
      ["blur-lg", "blur-none"],
      ["shadow-kept", "shadow-none"],
    ],
  },
  "Elixir dependencies": {
    "assets/css/app.css": `
      @import "my_ui/assets/theme.css";
      @import "my_ui/assets/extra";
      @import "both_places/theme.css";`,
    "deps/my_ui/assets/theme.css": radius("dep"),
    "deps/my_ui/assets/extra.css": radius("dep-extra"),
    "deps/both_places/theme.css": radius("from-deps"),
    "node_modules/both_places/theme.css": radius("from-node-modules"),
    classes: rounded("dep", "dep-extra", "from-deps", "from-node-modules"),
  },
}

const root = mkdtempSync(fileURLToPath(new URL("node_modules/.theme-", import.meta.url)))
const directories = Object.keys(cases).map((_, i) => join(root, `${i}`))

// Phoenix points NODE_PATH at an app's dependencies. Tailwind reads it as it loads.
process.env.NODE_PATH = directories.map((directory) => join(directory, "deps")).join(delimiter)
const { compile } = await import("@tailwindcss/node")

const recordCase = async ([name, { classes, ...files }], i) => {
  files["assets/css/app.css"] = `@import "tailwindcss";\n${files["assets/css/app.css"]}`
  for (const [path, contents] of Object.entries(files)) {
    const file = join(directories[i], path)
    mkdirSync(dirname(file), { recursive: true })
    writeFileSync(file, contents)
  }

  const build = async (candidates) => {
    const options = { base: join(directories[i], "assets/css"), onDependency() {} }
    return (await compile(files["assets/css/app.css"], options)).build(candidates)
  }
  const nothing = await build([])
  const exists = async (name) => (await build([name])) !== nothing

  for (const [, other] of classes)
    if (!(await exists(other))) throw new Error(`${name}: Tailwind has no ${other}`)

  const recorded = classes.map(async ([name, other]) => [name, other, await exists(name)])
  return [name, { files, classes: await Promise.all(recorded) }]
}

export const themes = async () => {
  try {
    return Object.fromEntries(await Promise.all(Object.entries(cases).map(recordCase)))
  } finally {
    rmSync(root, { recursive: true })
  }
}
