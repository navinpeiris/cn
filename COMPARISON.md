# Comparison

How Cn relates to the other class mergers for Elixir and Erlang, and to the JavaScript libraries it
follows. Checked in December 2026. Corrections are welcome.

The [README](README.md#benchmarks) has the speed and accuracy results.

## Libraries on Hex

| Library | Tailwind | Custom configuration | Cache | Last release |
|---|---|---|---|---|
| **cn** | v4 | Stylesheet, theme, groups, validators, prefix | ETS, up to 8,192 results | December 2026 |
| [tw_merge](https://hex.pm/packages/tw_merge) | v3 | Prefix | ETS, never evicted | December 2024 |
| [tailwind_combine](https://hex.pm/packages/tailwind_combine) | v4 | Groups, prefix | None | July 2026 |
| [tailwind_merge](https://hex.pm/packages/tailwind_merge) | v3 | Groups | None | June 2024, retired |
| [gg_cn](https://hex.pm/packages/gg_cn) (Gleam) | v4 | None yet | None on the BEAM | June 2026 |
| [twm](https://hex.pm/packages/twm) | v4 | Theme, groups, validators, prefix | LRU in a single process | July 2025 |
| [turboprop](https://hex.pm/packages/turboprop) | v3 | None | ETS, never evicted | June 2024, archived |
| [tails](https://hex.pm/packages/tails) | v3 | Colors | None | May 2024, retired |
| [twix](https://hex.pm/packages/twix) | v3 | None | None | December 2022 |

They aren't all trying to do the same job. turboprop also has component hooks and variants, tails has
helpers for themes and colors, gg_cn is part of a Gleam component library, and tw_merge, tails and twix
were written for Tailwind CSS v3, where they do well.

### Some differences in practice

Every library was given the same string. ✗ means the result differs from tailwind-merge 3.7.3, and
"raises" means there was no result.

| Classes | Expected | tw_merge | tailwind_combine | tailwind_merge | gg_cn | twm | turboprop | tails | twix |
|---|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| `h-4! h-6!` | `h-6!` | ✗ | ✓ | ✗ | ✓ | ✓ | ✗ | ✓ | raises |
| `w-(--a) w-full` | `w-full` | ✗ | ✓ | ✗ | ✓ | ✓ | ✗ | ✓ | raises |
| `bg-linear-to-r bg-none` | `bg-none` | ✗ | ✓ | ✗ | ✓ | ✓ | ✗ | ✗ | raises |
| `inset-shadow-sm inset-shadow-lg` | `inset-shadow-lg` | ✗ | ✗ | ✗ | ✓ | ✗ | ✗ | ✓ | raises |
| `mask-cover mask-contain` | `mask-contain` | ✗ | ✓ | ✗ | ✓ | ✓ | ✗ | ✗ | raises |
| `hover:focus:p-2 focus:hover:p-4` | `focus:hover:p-4` | ✓ | ✓ | ✗ | ✓ | ✓ | ✓ | ✗ | ✗ |
| `[color:red] [color:blue]` | `[color:blue]` | ✓ | ✓ | ✗ | ✓ | ✓ | ✓ | ✗ | raises |
| `p-2 no-scrollbar` | `p-2 no-scrollbar` | raises | ✓ | ✓ | ✓ | ✓ | raises | ✓ | raises |

## tailwind-merge

[tailwind-merge](https://github.com/dcastil/tailwind-merge) is the reference. Cn uses its configuration
unchanged and is tested against its output. The differences are in the API:

- `cn/1` takes one value or a list, and accepts `{class, condition}` tuples as clsx does with objects.
- Configuration happens at compile time with `use Cn`, instead of at runtime with
  `extendTailwindMerge`.
- `experimentalParseClassName` and `cacheSize` aren't supported.

## shadcn-ui/cn

[cn](https://github.com/shadcn-ui/cn) replaces tailwind-merge in JavaScript with a much faster engine.
Its ideas shaped this library, but the BEAM isn't V8, and some of them don't carry over.

| Idea | Here |
|---|---|
| Compile the rules ahead of time | Adopted. They're literals in the compiled module, which every process reads without copying |
| Check values by scanning characters instead of running regexes | Adopted for the common checks. Regexes remain for lengths, colors, shadows and images in square brackets |
| Read theme names from your stylesheet | Adopted, at compile time |
| Test against tailwind-merge's real output | Adopted, suites included |
| Cache by argument identity | Adapted. Terms have no identity on the BEAM, so results are stored under the whole argument list |
| Encode the rules in typed arrays | Skipped. Tuples and maps are already compact, and there are no mutable arrays to scan |
| Predict the next call from the last one | Skipped. It relies on one thread rendering in a steady order, and here every process renders at once |
| Admit results to the cache only once they've been seen twice | Skipped. Merging costs a few microseconds, so an unneeded entry is cheap |
| Trim the rules to the classes a project uses | Skipped. It saves download size, which a server doesn't have |

Cn follows tailwind-merge 3.7.3, which is newer than the version cn 0.5.2 follows. They disagree on a
few things, such as `mask-circle mask-ellipse` and `place-content-*` after `justify-*`.
