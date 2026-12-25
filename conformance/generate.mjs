// Records what the JavaScript libraries return, for the Elixir suite to compare against.
// FUZZ_ITERS sets the number of grammar-fuzzed inputs (default 20000).
import { mkdirSync, writeFileSync } from "node:fs"
import { gzipSync } from "node:zlib"
import assert from "node:assert/strict"
import { clsx } from "clsx"
import { extendTailwindMerge, twMerge, validators } from "tailwind-merge"
import {
  batteries,
  caseAt,
  fuzzPool,
  mkToken,
  permute,
  pool,
  prefixes,
  randomFrom,
  themeMerges,
  trios,
} from "./cases.mjs"
import { expectations } from "./expectations.mjs"
import { themes } from "./theme.mjs"

const fixtures = new URL("../test/fixtures/", import.meta.url)
mkdirSync(fixtures, { recursive: true })
const write = (name, data) =>
  writeFileSync(new URL(`${name}.json.gz`, fixtures), gzipSync(JSON.stringify(data), { level: 9 }))
const record = (merge, inputs) => inputs.map((input) => [input, merge(input)])
const times = (n, make) => Array.from({ length: n }, (_, i) => make(i))

const correctness = () => {
  const inputs = Object.values(batteries).flat()
  for (const a of pool) for (const b of pool) inputs.push(`${a} ${b}`)
  for (const prefix of prefixes)
    for (let i = 0; i < pool.length; i += 7)
      for (let j = 0; j < pool.length; j += 11) inputs.push(`${prefix}${pool[i]} ${prefix}${pool[j]}`)
  for (const trio of trios) inputs.push(...permute(trio).map((classes) => classes.join(" ")))
  inputs.push(...times(64, caseAt))
  const rnd = randomFrom(0xdecafbad)
  const token = () => fuzzPool[Math.floor(rnd() * fuzzPool.length)]
  inputs.push(...times(30000, () => times(1 + Math.floor(rnd() * 10), token).join(" ")))
  return record(twMerge, inputs)
}

const fuzz = (iterations) => {
  const rnd = randomFrom(0x5eed1234)
  const unusual = ["\u00a0", "\u3000", "\u2028", "\ufeff", "\u2003", "\u205f", "\u1680"]
  const separator = () => {
    if (rnd() < 0.03) return "  "
    if (rnd() < 0.02) return "\t"
    return rnd() < 0.01 ? unusual[Math.floor(rnd() * unusual.length)] : " "
  }
  const inputs = times(iterations, () => {
    const classes = times(1 + Math.floor(rnd() * 9), () => mkToken(rnd)).join(separator())
    return (rnd() < 0.02 ? " " : "") + classes + (rnd() < 0.02 ? "\n" : "")
  })
  return record(twMerge, inputs)
}

// JavaScript's Number() accepts more than Tailwind ever writes, and tailwind-merge relies on it.
const numbers = () => {
  const values =
    "0 7 1.5 .5 5. . 1e3 1e+3 1E-1 1.5e1 15e-1 1e 1e400 1e-400 0x1f 0x+1 0xg 0X1F 0b101 0b2 0o17 0o8 +4 -4 --4 +0x1 Infinity -Infinity infinity NaN 1_000 1/2 1.5/2.5 .5/2 1/ /2 1/2/3 50% 1.5% % x% 2xl 2.5xl .5xl 1.xl xl2 4.0 0.0"
  const inputs = []
  for (const value of values.split(" "))
    for (const prefix of ["p", "z", "from", "aspect", "text", "rounded", "order", "line-clamp"])
      inputs.push(
        `${prefix}-${value} ${prefix}-1 ${prefix}-lg ${prefix}-20%`,
        `${prefix}-1 ${prefix}-lg ${prefix}-20% ${prefix}-${value}`,
        `${prefix}-[${value}] ${prefix}-[2px]`,
        `font-[${value}] font-bold font-[number:${value}]`
      )
  return record(twMerge, inputs)
}

const adversarial = () => {
  const rnd = randomFrom(0xbadc0de)
  const pick = (values) => values[Math.floor(rnd() * values.length)]
  const parts =
    `p m -m text lg sm 2 4 1/2 [ ] ( ) [ ] ( ) : : : / / ! ! - - " ' \\ hover focus dark md after
     [&>a] [&_a:hover] [color:red] [color:blue] [content:"a:b"] ['x'] before * ** group/a peer-hover/b
     [1rem] [#fff] (--a) (color:--a) @container @container/a -normal -size é 日 _ . , = data-[a=b]`.split(
      /\s+/
    )
  const glue = ["", "", "", "-", ":", "/"]
  const token = () =>
    times(1 + Math.floor(rnd() * 7), () => pick(parts) + pick(glue)).join("")
  const inputs = times(30000, () => times(2 + Math.floor(rnd() * 5), token).join(" "))
  return record(twMerge, inputs)
}

const arbitraryValues = () => {
  const values = `1rem 1.5em 10% 3Q 2ic 2ric 1rcap 1rch 1rex 1ric2 0 7 -4px +4px 1e3ic calc(1px+2px) min(1px,2px)
    -1*--spacing(4) --spacing(4) clamp(1rem,2vw,3rem) rgb(0_0_0/50%) RGB(0_0_0/50%) hsl(0_0%_0%) oklch(50%_0_0) lab(50%_0_0)
    color(display-p3_1_0_0) light-dark(#000,10%) --alpha(red/50%) color-mix(in_srgb,red,10%) contrast-color(red)
    device-cmyk(0_0_0_50%) red #fff url(x.png) URL(x) linear-gradient(red,blue) repeating-conic-gradient(red,blue)
    image-set(x) cross-fade(x) 0_1px_2px inset_0_1px_2px_red 0_0 1px_1px .5px_1px x_y inherit _unset_ revert-layer
    initial var(--a) theme(x) 45deg .5turn length:1rem length:x color:red color:1rem number:4 weight:4 position:x
    percentage:x size:x bg-size:x image:x url:x shadow:x family-name:x foo:1rem foo-bar:x Length:1rem é:x :x x: a:b:c`
    .split(/\s+/)
    .filter(Boolean)
  const utilities =
    "text bg border from via mask mask-t-from mask-radial-to mask-linear-from shadow inset-shadow text-shadow drop-shadow font stroke outline ring decoration divide line-clamp p size flex auto-cols content underline-offset rounded".split(
      " "
    )
  const anchors = {
    text: "text-lg text-red-500",
    bg: "bg-red-500 bg-cover bg-center bg-none",
    border: "border-2 border-red-500",
    font: "font-bold font-sans",
    stroke: "stroke-2 stroke-red-500",
    outline: "outline-2 outline-red-500",
    ring: "ring-2 ring-red-500",
    decoration: "decoration-2 decoration-red-500",
    divide: "divide-x-2 divide-red-500",
    mask: "mask-cover mask-center mask-none",
  }
  const inputs = []
  for (const utility of utilities) {
    const anchor =
      anchors[utility] ?? `${utility}-2 ${utility}-lg ${utility}-red-500 ${utility}-20%`
    for (const value of values)
      for (const form of [`${utility}-[${value}]`, `${utility}-(${value})`])
        inputs.push(`${anchor} ${form}`, `${form} ${anchor}`)
  }
  return record(twMerge, inputs)
}

const bounds = () => {
  const variants = permute(["hover", "focus", "dark", "md", "lg", "sm", "first", "last"]).map(
    (order) => order.join(":")
  )
  return record(twMerge, [
    times(9000, (i) => `hover:[p${i}:x] focus:[p${i}:x]`).join(" "),
    ...variants.map((variant) => `${variant}:p-1 ${variant}:p-2`),
    variants
      .slice(0, 20)
      .map((variant, i) => `${variant}:p-${i} ${variant}:p-2 text-red-500 hover:m-${i}`)
      .join(" "),
  ])
}

const explicit = () => {
  for (const { merges } of Object.values(expectations))
    for (const [input, expected] of merges) assert.equal(twMerge(input), expected)
  return expectations
}

const customConfigs = () => {
  const isVw = (value) => value.endsWith("vw")
  const hero = { "font-size": [{ text: ["hero", "tiny"] }] }
  const extended = extendTailwindMerge({
    extend: {
      classGroups: { ...hero, foo: ["foo-a", "foo-b"] },
      conflictingClassGroups: { foo: ["bar"] },
      theme: { text: ["huge"] },
    },
  })
  const extendedPool =
    "text-hero text-tiny text-huge text-lg text-sm text-[22px] foo-a foo-b p-2 px-4 hover:text-hero md:text-huge text-hero/7 leading-6 !text-hero text-hero! unknown-x".split(
      " "
    )
  const rnd = randomFrom(0xabcdef)
  const token = () => extendedPool[Math.floor(rnd() * extendedPool.length)]

  return {
    extend_literals: record(extendTailwindMerge({ extend: { classGroups: hero } }), [
      "text-hero text-lg",
      "text-lg text-hero",
      "text-tiny text-hero",
      "text-hero text-red-500",
      "text-red-500 text-hero leading-6",
      "text-hero/7 text-lg",
      "hover:text-hero hover:text-sm",
      "text-hero text-hero",
    ]),
    extend_theme: record(extendTailwindMerge({ extend: { theme: { text: ["huge"] } } }), [
      "text-huge text-lg",
      "text-lg text-huge",
      "text-huge text-[#333]",
      "md:text-huge md:text-sm",
      "text-huge/8 leading-4",
    ]),
    custom_validator: record(
      extendTailwindMerge({ extend: { classGroups: { "font-size": [{ text: [isVw] }] } } }),
      [
        "text-12vw text-lg",
        "text-lg text-12vw",
        "text-12vw text-14vw",
        "text-12vw text-red-500",
        "text-vw text-lg",
      ]
    ),
    built_in_validator: record(
      extendTailwindMerge({ extend: { classGroups: { shadow: [{ shadow: [validators.isNumber] }] } } }),
      [
        "shadow-99 shadow-lg",
        "shadow-lg shadow-99",
        "shadow-99 shadow-3.5",
        "shadow-99 shadow-red-500",
        "shadow-x shadow-99",
      ]
    ),
    extend_conflicts: record(
      extendTailwindMerge({
        extend: {
          classGroups: { foo: ["foo-a", "foo-b"], bar: ["bar-x", "bar-y"] },
          conflictingClassGroups: { foo: ["bar"] },
        },
      }),
      [
        "bar-x foo-a",
        "foo-a bar-x",
        "foo-a foo-b",
        "bar-x bar-y foo-b",
        "hover:bar-x hover:foo-a",
        "foo-a p-2 bar-y",
      ]
    ),
    override: record(
      extendTailwindMerge({ override: { classGroups: { shadow: ["shadow-custom"] } } }),
      [
        "shadow-custom shadow-lg",
        "shadow-lg shadow-custom",
        "shadow-custom shadow-custom",
        "shadow-sm shadow",
        "shadow-custom text-lg",
      ]
    ),
    prefix: record(extendTailwindMerge({ prefix: "tw" }), [
      "tw:p-2 tw:p-4",
      "p-2 tw:p-4",
      "tw:p-2 p-4",
      "tw:hover:p-2 tw:hover:p-4",
      "tw:p-2! tw:!p-4",
      "tw:hover:md:p-2 tw:md:hover:p-4",
      "tw: tw:p-2",
      "tww:p-2 tw:p-4",
      "tw:foo tw:bar",
      "tw:-mt-2 tw:mt-4",
      "tw:text-lg/7 tw:text-xl",
      "tw:[color:red] tw:[color:blue]",
    ]),
    complete_config: record(extendTailwindMerge((config) => config), [
      "p-2 px-4 p-6",
      "text-lg/7 leading-6",
      "hover:md:p-2 md:hover:p-4",
    ]),
    merged_config: record(
      extendTailwindMerge({ extend: { classGroups: { display: ["zzz"] } } }),
      ["zzz block"]
    ),
    single_definition: record(
      extendTailwindMerge({
        extend: { classGroups: { "border-w": { border: ["hairline"] } }, theme: { text: "huge" } },
      }),
      [
        "border-hairline border-2",
        "border-2 border-hairline",
        "border-hairline border-hairline",
        "border-hairline border-x-2",
        "text-huge text-lg",
        "text-lg text-huge",
        "text-huge text-[#333]",
      ]
    ),
    extended_fuzz: record(
      extended,
      times(5000, () => times(1 + Math.floor(rnd() * 6), token).join(" "))
    ),
    theme_css: record(
      extendTailwindMerge({
        extend: {
          theme: {
            radius: ["card", "pill"],
            shadow: ["panel"],
            text: ["display", "eyebrow"],
            "font-weight": ["heavy"],
            tracking: ["display"],
            leading: ["display"],
            spacing: ["gutter"],
            breakpoint: ["wide"],
            container: ["prose"],
            animate: ["shimmer"],
            ease: ["snappy"],
            blur: ["glass"],
            "drop-shadow": ["lift"],
            "inset-shadow": ["well"],
            "text-shadow": ["crisp"],
            perspective: ["stage"],
            aspect: ["poster"],
          },
        },
      }),
      themeMerges
    ),
    theme_css_reset: record(
      extendTailwindMerge({ override: { theme: { radius: ["card"], shadow: [] } } }),
      [
        "rounded-card rounded-lg",
        "rounded-lg rounded-card",
        "rounded-card rounded-none",
        "shadow-sm shadow-md",
        "shadow shadow-none",
      ]
    ),
  }
}

// Only the shapes Elixir shares with JavaScript: strings, null, booleans, nested lists and
// {class: condition} objects. Those are written as {pairs: [[class, condition]]} to keep their order.
const joins = () => {
  const rnd = randomFrom(0x5eed1234)
  const pick = (values) => values[Math.floor(rnd() * values.length)]
  const value = (depth) => {
    const r = rnd()
    if (r < 0.45) return pick(["p-2", "px-4", "text-sm", "hover:p-1", "", "a b", " "])
    if (r < 0.6) return pick([null, false, true, ""])
    if (r < 0.85 && depth < 3) return times(Math.floor(rnd() * 4), () => value(depth + 1))
    const object = {}
    for (let i = Math.floor(rnd() * 4); i > 0; i--)
      object[pick(["p-2", "flex", "block", "x"])] = pick([true, false, "y", null])
    return object
  }
  const ordered = (value) => {
    if (Array.isArray(value)) return value.map(ordered)
    return value && typeof value === "object" ? { pairs: Object.entries(value) } : value
  }
  return times(20000, () => times(Math.floor(rnd() * 6), () => value(0))).map((args) => [
    ordered(args),
    clsx(...args),
  ])
}

write("correctness", correctness())
write("fuzz", fuzz(Number(process.env.FUZZ_ITERS ?? 20000)))
write("numbers", numbers())
write("arbitrary_values", arbitraryValues())
write("adversarial", adversarial())
write("bounds", bounds())
write("expectations", explicit())
write("custom_configs", customConfigs())
write("joins", joins())
write("themes", await themes())
