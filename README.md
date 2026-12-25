# Cn

Joins conditional class names and resolves Tailwind CSS conflicts, so the last class wins.

```elixir
Cn.cn(["px-2 py-1 bg-red-500 hover:bg-red-700", "p-3 bg-blue-500"])
#=> "hover:bg-red-700 p-3 bg-blue-500"
```

- **Correct for Tailwind CSS v4.** Output matches
  [tailwind-merge](https://github.com/dcastil/tailwind-merge) 3.7.3 on every one of 117,040
  distinct `cn()` calls recorded from 58 open source projects.
- **Fast.** About 0.10 µs for a call it has seen before and 4 µs for one it hasn't. See the
  [benchmarks](#benchmarks).
- **Knows your theme.** Point it at your stylesheet and it reads the names in your `@theme` blocks.
- **No runtime dependencies**, no configuration needed, nothing to add to your supervision tree.

## Installation

```elixir
def deps do
  [
    {:cn, "~> 0.1"}
  ]
end
```

Requires Elixir 1.18 or later.

## Usage

Import `cn/1` once and call it everywhere. In a Phoenix app, add it to `html_helpers/0` in `MyAppWeb`,
which every component, LiveView and template already uses:

```elixir
defp html_helpers do
  quote do
    import Cn, only: [cn: 1]
    # ...
  end
end
```

`CoreComponents` doesn't use those helpers, so add the same import there.

Then let callers override a component's classes:

```elixir
attr :class, :any, default: nil
attr :active, :boolean, default: false
slot :inner_block, required: true

def badge(assigns) do
  ~H"""
  <span class={cn(["rounded-md px-2 py-1 text-sm", @active && "bg-primary", @class])}>
    {render_slot(@inner_block)}
  </span>
  """
end
```

`cn/1` takes a string, or a list of any of these:

| Value | Result |
|---|---|
| `"px-2 py-1"` | Added |
| `nil`, `false`, `true`, `""` | Skipped |
| `["px-2", ["py-1"]]` | Flattened |
| `{"hidden", @closed}` or `hidden: @closed` | Added when the condition is truthy |

`Cn.join/1` takes the same values and joins them without resolving conflicts.

### Custom themes

Tailwind's own names work without any setup, and so do custom colors and fonts. For other names your
theme adds, such as `--shadow-panel` or `--text-hero`, define a module that reads your stylesheet, and
import that instead of `Cn`:

```elixir
defmodule MyAppWeb.ClassNames do
  use Cn, css: "assets/css/app.css"
end
```

```elixir
import MyAppWeb.ClassNames, only: [cn: 1]

cn("shadow-panel shadow-sm")
#=> "shadow-sm"
```

The stylesheet is read at compile time, along with everything it imports. When any of those files
change, only this one module recompiles, not the modules that import it. Nothing is read at runtime. If
you build in Docker, copy your stylesheets and install your npm packages before running `mix compile`.

It reads `--animate-*`, `--aspect-*`, `--blur-*`, `--breakpoint-*`, `--container-*`, `--drop-shadow-*`,
`--ease-*`, `--font-weight-*`, `--inset-shadow-*`, `--leading-*`, `--perspective-*`, `--radius-*`,
`--shadow-*`, `--spacing-*`, `--text-*`, `--text-shadow-*` and `--tracking-*`. Tailwind makes classes from
a few others that tailwind-merge has no scale for, such as `--zoom-*`, `--tab-size-*` and `--columns-*`.
Add those names yourself:

```elixir
use Cn,
  css: "assets/css/app.css",
  extend: [class_groups: [columns: [columns: ["news"]]]]
```

You can also set a Tailwind prefix, or add and replace class groups:

```elixir
use Cn,
  css: "assets/css/app.css",
  prefix: "tw",
  extend: [
    class_groups: [card: ["card-sm", "card-lg"]],
    conflicting_class_groups: [card: ["shadow", "rounded"]]
  ]
```

See `Cn.Config` for every option.

## How it works

1. The class rules are compiled into your module as literal data: a tree of class name parts, and a
   map of which groups override which. Merging reads them in place, without copying or building
   anything.
2. Classes are read from last to first. Each is split into modifiers and a base, the tree finds its
   group, and it's dropped if a later class already claimed that group for the same modifiers.
3. Results are cached in ETS under the joined classes, so a repeated call only has to join them. The
   cache holds 8,192 results, takes a few megabytes at most for typical classes, and is emptied when
   it fills up. The conditions you pass are never stored.

## Benchmarks

These use the `cn()` calls that [shadcn-ui/cn](https://github.com/shadcn-ui/cn) recorded from 58
open source projects, on an Apple M4 Max with Elixir 1.20.5 and OTP 29.

| Library | New call | Repeated call | Calls per second, 16 processes | Wrong of 5,000 |
|---|--:|--:|--:|--:|
| **cn 0.1.0** | **4.2 µs** | **0.10 µs** | **16,600,000** | **0** |
| [tw_merge] 0.1.1 | 313 µs | 16.1 µs | 516,000 | 30 (10 raise) |
| [tailwind_combine] 0.4.0 | 18.0 µs | 14.2 µs | 670,000 | 87 |
| [tailwind_merge] 0.1.0 | 13.0 µs | 11.1 µs | 869,000 | 221 |
| [gg_cn] 1.0.0 | 39.6 µs | 33.8 µs | 252,000 | 3 |
| [twm] 0.1.0 | 208 µs | 4.3 µs | 848,000 | 15 |
| [turboprop] 0.4.2 | 401 µs | 19.1 µs | 467,000 | 30 (10 raise) |
| [tails] 0.1.11 | 26.3 µs | 22.5 µs | 464,000 | 686 |
| [twix] 0.3.0 | – | – | – | 2,778 (2,768 raise) |

"Wrong" means the classes differ from what tailwind-merge 3.7.3 returns, ignoring their order, or the
call raises. Several of these libraries were written for Tailwind CSS v3, so v4 classes account for
much of it. Only about 7% of these calls contain a conflict, so a small count here can still matter in an
app that overrides classes often. twix isn't timed, because raising is quicker than merging.

[COMPARISON.md](COMPARISON.md) covers how the libraries differ. To run the benchmark yourself:

```sh
(cd conformance && npm ci)
cd bench && node prepare.mjs && mix deps.get && mix compile
mix run run.exs 2>/dev/null
```

The last line hides the deprecation warnings twix prints on every call.

## Conformance

The test suite carries over the acceptance tests of
[shadcn-ui/cn](https://github.com/shadcn-ui/cn/tree/main/packages/conformance). Expected results come
from running the JavaScript libraries and Tailwind's own compiler, and CI regenerates them on every push.

| Suite | What it checks | Cases |
|---|---|--:|
| correctness | Important, postfix, negative and arbitrary values, every pair from a pool of 126 classes, variants, orderings, random lists, and the inputs of the hardening suite | 56,417 |
| fuzz | Random classes built from Tailwind's grammar | 20,000 (300,000 in CI) |
| logical, default-config | Hand-written expectations of which utilities replace, refine or sit alongside each other | 1,909 |
| custom-config | Extending, overriding, prefixes and custom validators | 5,057 |
| theme-css | Reading `@theme` blocks, imports, packages, resets and errors | 36 merges and 15 tests |
| join | Conditional joining, against clsx | 20,000 |
| bounds | Very long lists, a group with 100 conflicts, every order of eight variants | 40,323 |
| *added here:* numbers, arbitrary values, adversarial | JavaScript number parsing, every arbitrary value type on every utility that has to tell them apart, malformed classes with quotes, escapes and unbalanced brackets | 39,528 |
| *added here:* themes | Which classes Tailwind 4.3.5 creates from a stylesheet: imports, packages, decimal names and resets | 43 |

Four parts of the original don't apply here, because they test things this library doesn't have: the
command line tool, the bundler plugins, the encoding of its generated tables, and stylesheet discovery.
Its hardening suite guards against a 32-bit counter overflowing. There's no counter to overflow here, so
only that suite's inputs are used.

Where cn 0.5.2 and tailwind-merge 3.7.3 disagree, this library follows tailwind-merge, which is newer.
For example, `mask-circle mask-ellipse` becomes `mask-ellipse`.

## Credits

This library stands on other people's work:

- [tailwind-merge](https://github.com/dcastil/tailwind-merge) by Dany Castillo worked out how to do
  this in the first place. The algorithm, the default configuration and the validators are its.
- [cn](https://github.com/shadcn-ui/cn) by shadcn and Aiden Bai, and
  [cnfast](https://github.com/aidenybai/cnfast) by Aiden Bai, showed how much faster it could be. The
  precompiled rules, reading themes from CSS and the conformance suite come from there.
- [clsx](https://github.com/lukeed/clsx) by Luke Edwards set the convention for conditional classes.
- The libraries that brought this to the BEAM first: [tw_merge] by bluzky, [tailwind_combine] by
  levibuzolic, [tailwind_merge] by cozy-elixir, [twix] by bratsche, [twm] by meldui, [turboprop] by
  leuchtturm-dev, [tails] by Zach Daniel and [gg_cn] by gg-gleam.

Licences for the code and data used here are in [NOTICE.md](NOTICE.md).

## Development

```sh
mix deps.get
mix verify
```

To update to a new tailwind-merge release:

```sh
cd conformance
npm install --save-exact tailwind-merge@latest
npm run generate
```

This rewrites `lib/cn/default_config.json` and the fixtures in `test/fixtures`. Then run `mix verify`.

## License

MIT. See [LICENSE](LICENSE).

[tw_merge]: https://github.com/bluzky/tw_merge
[tailwind_combine]: https://github.com/levibuzolic/tailwind_combine
[tailwind_merge]: https://hex.pm/packages/tailwind_merge
[gg_cn]: https://github.com/gg-gleam/gg_ui
[twm]: https://github.com/meldui/twm
[turboprop]: https://github.com/leuchtturm-dev/turboprop
[tails]: https://github.com/zachdaniel/tails
[twix]: https://github.com/bratsche/twix
