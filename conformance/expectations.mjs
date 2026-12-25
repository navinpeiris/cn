// Hand-written expectations from the default-config and logical suites of
// https://github.com/shadcn-ui/cn at commit b6a8dbe5ef67bbcafe70bf8548e640ab34a38206
// (MIT, Copyright (c) 2026 shadcn). See NOTICE.md.
//
// Two entries differ from the original. It expected `mask-radial-circle` and
// `mask-radial-ellipse` to conflict, but Tailwind's utilities are `mask-circle` and
// `mask-ellipse`. And it listed every group a trimmed table needs for `@container/panel`,
// where this lists the group the class belongs to.

const defaultConfig = () => {
  const classifications = []
  const merges = []

  function group(id, tokens) {
    for (const token of tokens) classifications.push([token, [id]])
  }

  function replace(first, last) {
    merges.push([`${first} ${last}`, last])
  }

  function coexist(first, last) {
    merges.push([`${first} ${last}`, `${first} ${last}`])
    merges.push([`${last} ${first}`, `${last} ${first}`])
  }

  // Only the default theme animations and arbitrary values share a group. A
  // custom or plugin `animate-*` name is unknown, so it is never dropped.
  const animations = [
    "animate-spin",
    "animate-ping",
    "animate-pulse",
    "animate-bounce",
    "animate-none",
    "animate-[wiggle_1s_ease-in-out_infinite]",
    "animate-(--animation)",
  ]
  group("animate", animations)
  for (const token of animations) {
    replace("animate-spin", token)
    replace(token, "animate-bounce")
  }
  group("animate", ["motion-safe:animate-spin", "hover:animate-pulse!"])
  replace("motion-safe:animate-spin", "motion-safe:animate-pulse")
  replace("!animate-spin", "animate-pulse!")
  coexist("animate-spin", "hover:animate-pulse")
  coexist("animate-spin", "animate-pulse!")
  const customAnimations = [
    "animate-in",
    "animate-out",
    "animate-shimmer",
    "animate-accordion-down",
    "animate-caret-blink",
    "animate-fade-up",
    "animate-once",
    "animate-infinite",
    "animate-ease-out",
    "animate-duration-500",
    "animate-delay-300",
    "animate-fill-both",
  ]
  for (const token of customAnimations) {
    classifications.push([token, []])
    for (const known of animations) {
      coexist(token, known)
    }
    for (const other of customAnimations) {
      if (other !== token) {
        merges.push([`${token} ${other}`, `${token} ${other}`])
      }
    }
  }
  classifications.push(["motion-safe:animate-in", []])
  coexist("motion-safe:animate-in", "motion-safe:animate-pulse")
  coexist("animate-in!", "animate-pulse!")
  merges.push([
    "animate-fade-up animate-once animate-ease-out animate-delay-300",
    "animate-fade-up animate-once animate-ease-out animate-delay-300",
  ])
  merges.push([
    "animate-in fade-in animate-spin animate-duration-500 animate-pulse",
    "animate-in fade-in animate-duration-500 animate-pulse",
  ])

  const containment = [
    "contain-none",
    "contain-content",
    "contain-strict",
    "contain-[layout_paint]",
    "contain-(--containment)",
  ]
  group("contain", containment)
  for (const token of containment) {
    replace("contain-none", token)
    replace(token, "contain-strict")
  }
  group("contain-size", ["contain-size", "contain-inline-size"])
  group("contain-layout", ["contain-layout", "@min-sm:@max-lg:contain-layout!"])
  group("contain-paint", ["contain-paint", "hover:contain-paint"])
  group("contain-style", ["contain-style"])
  const containmentParts = [
    "contain-size",
    "contain-layout",
    "contain-paint",
    "contain-style",
  ]
  for (const token of [...containmentParts, "contain-inline-size"]) {
    replace(token, token)
    for (const reset of containment) {
      replace(reset, token)
      replace(token, reset)
      replace(`hover:${reset}`, `hover:${token}`)
      replace(`hover:${token}`, `hover:${reset}`)
      replace(`${reset}!`, `${token}!`)
      replace(`${token}!`, `${reset}!`)
    }
  }
  replace("contain-size", "contain-inline-size")
  replace("contain-inline-size", "contain-size")
  const composedContainment = containmentParts.join(" ")
  for (const reset of containment) {
    replace(composedContainment, reset)
    merges.push([`${reset} ${composedContainment}`, composedContainment])
  }
  merges.push([composedContainment, composedContainment])
  merges.push([
    "contain-size contain-none contain-layout",
    "contain-size contain-layout",
  ])
  coexist("contain-layout", "contain-paint")
  coexist("contain-inline-size", "contain-style")
  replace("hover:contain-paint", "hover:contain-content")
  replace("!contain-size", "contain-inline-size!")
  replace("!contain-none", "contain-paint!")
  replace("@min-sm:@max-lg:contain-layout!", "@min-sm:@max-lg:contain-content!")
  replace("@min-sm:@max-lg:contain-content!", "@min-sm:@max-lg:contain-layout!")
  coexist("contain-size", "hover:contain-paint")
  coexist("contain-size", "contain-paint!")
  coexist("contain-none", "hover:contain-paint")
  coexist("contain-none", "contain-paint!")
  coexist("contain-layout", "container")

  // Legacy gradient directions fall through to bg-color, as in tailwind-merge.
  for (const direction of ["t", "tr", "r", "br", "b", "bl", "l", "tl"]) {
    const token = `bg-gradient-to-${direction}`
    group("bg-color", [token])
    replace("bg-gradient-to-t", token)
    replace("bg-red-500", token)
    replace(token, "bg-background")
    coexist(token, "bg-linear-to-r")
    coexist(token, "bg-none")
  }
  group("bg-color", ["hover:bg-gradient-to-r", "bg-gradient-to-l!"])
  replace("hover:bg-gradient-to-t", "hover:bg-gradient-to-r")
  replace("hover:bg-red-500", "hover:bg-gradient-to-r")
  coexist("bg-gradient-to-r", "bg-[linear-gradient(red,blue)]")
  coexist("bg-gradient-to-r", "bg-[url(/gradient.svg)]")
  coexist("bg-gradient-to-r", "from-red-500")

  // The audited v4 families must retain their specific groups over broad fallbacks.
  const supported = [
    ["text-shadow", "text-shadow-sm", "text-shadow-lg"],
    ["text-shadow", "text-shadow-none", "text-shadow-[0_1px_2px_black]"],
    [
      "text-shadow-color",
      "text-shadow-red-500",
      "text-shadow-(color:--shadow-color)",
    ],
    ["inset-shadow", "inset-shadow-sm", "inset-shadow-xs"],
    ["inset-shadow", "inset-shadow-none", "inset-shadow-[0_1px_2px_black]"],
    ["inset-shadow-color", "inset-shadow-red-500", "inset-shadow-blue-500"],
    ["wrap", "wrap-break-word", "wrap-anywhere"],
    ["wrap", "wrap-anywhere", "wrap-normal"],
    ["field-sizing", "field-sizing-content", "field-sizing-fixed"],
    ["columns", "columns-3", "columns-auto"],
    ["bg-image", "bg-linear-to-r", "bg-conic"],
    ["max-h", "max-h-8", "max-h-none"],
    ["inline-size", "inline-8", "inline-xs"],
    ["min-inline-size", "min-inline-8", "min-inline-xs"],
    ["max-inline-size", "max-inline-8", "max-inline-xs"],
    ["auto-cols", "auto-cols-fr", "auto-cols-16"],
    ["auto-rows", "auto-rows-fr", "auto-rows-12"],
    ["shadow", "shadow-sm", "shadow-inner"],
    ["mask-clip", "mask-clip-border", "mask-no-clip"],
    ["mask-composite", "mask-add", "mask-intersect"],
    ["mask-image-linear-pos", "mask-linear-45", "mask-linear-90"],
    ["mask-image-radial", "mask-radial-[50%_50%]", "mask-radial-(--mask)"],
    ["mask-image-radial-shape", "mask-circle", "mask-ellipse"],
    [
      "mask-image-radial-size",
      "mask-radial-closest-side",
      "mask-radial-farthest-corner",
    ],
    ["mask-image-radial-pos", "mask-radial-at-center", "mask-radial-at-top"],
    ["mask-image-conic-pos", "mask-conic-45", "mask-conic-90"],
    ["mask-mode", "mask-alpha", "mask-luminance"],
    ["mask-origin", "mask-origin-border", "mask-origin-content"],
    ["mask-position", "mask-center", "mask-position-(--position)"],
    ["mask-repeat", "mask-repeat", "mask-no-repeat"],
    ["mask-size", "mask-cover", "mask-size-(--size)"],
    ["mask-type", "mask-type-alpha", "mask-type-luminance"],
    ["mask-image", "mask-none", "mask-[url(/mask.svg)]"],
    ["container-type", "@container", "@container-size"],
    ["container-type", "@container-size", "@container-normal"],
    ["p", "@sm:p-2", "@sm:p-4"],
    ["p", "@max-md:p-2", "@max-md:p-4"],
    ["p", "@min-sm:@max-lg:p-2", "@min-sm:@max-lg:p-4"],
    ["p", "@lg/panel:p-2", "@lg/panel:p-4"],
    ["p", "@[30rem]:p-2", "@[30rem]:p-4"],
    ["font-features", "font-features-['kern']", "font-features-['ss01']"],
    ["tab-size", "tab-4", "tab-(--tab-size)"],
    ["zoom", "zoom-100", "zoom-125"],
    ["inline-size", "inline-4", "inline-full"],
    ["min-inline-size", "min-inline-4", "min-inline-full"],
    ["max-inline-size", "max-inline-4", "max-inline-full"],
    ["block-size", "block-4", "block-lh"],
    ["min-block-size", "min-block-4", "min-block-lh"],
    ["max-block-size", "max-block-4", "max-block-lh"],
    ["inset-bs", "inset-bs-2", "inset-bs-4"],
    ["inset-be", "inset-be-2", "inset-be-4"],
    ["pbs", "pbs-2", "pbs-4"],
    ["pbe", "pbe-2", "pbe-4"],
    ["mbs", "mbs-2", "mbs-4"],
    ["mbe", "mbe-2", "mbe-4"],
    [
      "scrollbar-thumb-color",
      "scrollbar-thumb-red-500",
      "scrollbar-thumb-blue-500",
    ],
    [
      "scrollbar-track-color",
      "scrollbar-track-red-500",
      "scrollbar-track-blue-500",
    ],
    ["scrollbar-gutter", "scrollbar-gutter-auto", "scrollbar-gutter-stable"],
    ["scrollbar-w", "scrollbar-thin", "scrollbar-none"],
  ]
  for (const direction of [
    "linear",
    "t",
    "r",
    "b",
    "l",
    "x",
    "y",
    "radial",
    "conic",
  ]) {
    for (const stop of ["from", "to"]) {
      supported.push(
        [
          `mask-image-${direction}-${stop}-pos`,
          `mask-${direction}-${stop}-20%`,
          `mask-${direction}-${stop}-50%`,
        ],
        [
          `mask-image-${direction}-${stop}-color`,
          `mask-${direction}-${stop}-black`,
          `mask-${direction}-${stop}-white`,
        ]
      )
      coexist(`mask-${direction}-${stop}-20%`, `mask-${direction}-${stop}-black`)
    }
  }
  for (const [id, first, last] of supported) {
    group(id, [first, last])
    replace(first, last)
  }
  coexist("text-shadow-sm", "text-shadow-red-500")
  coexist("inset-shadow-sm", "inset-shadow-red-500")
  coexist("inset-shadow-sm", "shadow-lg")
  coexist("shadow-inner", "shadow-red-500")
  coexist("bg-conic", "bg-red-500")
  coexist("@sm:p-2", "@lg:p-4")
  coexist("@lg/main:p-2", "@lg/sidebar:p-4")
  merges.push([
    "@container/panel @container-normal",
    "@container/panel @container-normal",
  ])
  replace("@container-normal", "@container/panel")
  replace("@container", "@container/panel")
  replace("@container/first", "@container/second")
  classifications.push([
    "@container/panel",
    ["container-named"],
  ])

  return { classifications, merges }
}

const logical = () => {
  const families = [
    {
      name: "padding",
      all: "p-2",
      x: "px-2",
      y: "py-2",
      inline: ["ps-11", "pe-11"],
      block: ["pbs-11", "pbe-11"],
      left: "pl-11",
      top: "pt-11",
    },
    {
      name: "margin",
      all: "m-2",
      x: "mx-2",
      y: "my-2",
      inline: ["ms-11", "me-11", "-ms-11"],
      block: ["mbs-11", "mbe-11", "-mbe-11"],
      left: "ml-11",
      top: "mt-11",
    },
    {
      name: "inset",
      all: "inset-0",
      x: "inset-x-0",
      y: "inset-y-0",
      inline: ["start-4", "end-4", "inset-s-4", "inset-e-4", "-start-4"],
      block: ["inset-bs-4", "inset-be-4", "-inset-be-4"],
      left: "left-4",
      top: "top-4",
    },
    {
      name: "border width",
      all: "border-2",
      x: "border-x-2",
      y: "border-y-2",
      inline: ["border-s-4", "border-e-4", "border-s", "border-e"],
      block: ["border-bs-4", "border-be-4", "border-bs", "border-be"],
      left: "border-l-4",
      top: "border-t-4",
    },
    {
      name: "border color",
      all: "border-red-500",
      x: "border-x-red-500",
      y: "border-y-red-500",
      inline: ["border-s-blue-500", "border-e-blue-500"],
      block: ["border-bs-blue-500", "border-be-blue-500"],
      left: "border-l-blue-500",
      top: "border-t-blue-500",
    },
    {
      name: "scroll margin",
      all: "scroll-m-2",
      x: "scroll-mx-2",
      y: "scroll-my-2",
      inline: ["scroll-ms-11", "scroll-me-11"],
      block: ["scroll-mbs-11", "scroll-mbe-11"],
      left: "scroll-ml-11",
      top: "scroll-mt-11",
    },
    {
      name: "scroll padding",
      all: "scroll-p-2",
      x: "scroll-px-2",
      y: "scroll-py-2",
      inline: ["scroll-ps-11", "scroll-pe-11"],
      block: ["scroll-pbs-11", "scroll-pbe-11"],
      left: "scroll-pl-11",
      top: "scroll-pt-11",
    },
  ]

  const merges = []

  function replace(first, last) {
    merges.push([`${first} ${last}`, last])
  }

  function coexist(first, last) {
    merges.push([`${first} ${last}`, `${first} ${last}`])
    merges.push([`${last} ${first}`, `${last} ${first}`])
  }

  // A side set after the shorthand refines it, so only this order is kept.
  function refine(shorthand, side) {
    merges.push([`${shorthand} ${side}`, `${shorthand} ${side}`])
  }

  function decorated(first, last, check) {
    check(first, last)
    check(`hover:${first}`, `hover:${last}`)
    check(`rtl:md:${first}`, `rtl:md:${last}`)
    check(`${first}!`, `${last}!`)
  }

  for (const family of families) {
    for (const side of family.inline) {
      decorated(side, family.all, replace)
      decorated(side, family.x, replace)
      refine(family.all, side)
      refine(family.x, side)
      coexist(side, family.y)
      coexist(side, family.left)
      coexist(side, `hover:${family.x}`)
      coexist(side, `${family.x}!`)
    }
    for (const side of family.block) {
      decorated(side, family.all, replace)
      decorated(side, family.y, replace)
      refine(family.all, side)
      refine(family.y, side)
      coexist(side, family.x)
      coexist(side, family.top)
      coexist(side, `hover:${family.y}`)
      coexist(side, `${family.y}!`)
    }
    for (const first of family.inline) {
      for (const last of family.block) {
        coexist(first, last)
      }
    }
    const [start, end] = family.inline
    const [blockStart, blockEnd] = family.block
    coexist(start, end)
    coexist(blockStart, blockEnd)
    merges.push([
      `${start} ${end} ${blockStart} ${blockEnd} ${family.x}`,
      `${blockStart} ${blockEnd} ${family.x}`,
    ])
    merges.push([
      `${start} ${end} ${blockStart} ${blockEnd} ${family.y}`,
      `${start} ${end} ${family.y}`,
    ])
    merges.push([
      `${start} ${end} ${blockStart} ${blockEnd} ${family.all}`,
      family.all,
    ])
  }

  // `start` and `inset-s` are two names for one property.
  replace("start-4", "inset-s-2")
  replace("inset-e-4", "end-2")

  // Logical corners: a side covers its two corners, `rounded` covers all.
  const corners = {
    "rounded-s-md": ["rounded-ss-lg", "rounded-es-lg"],
    "rounded-e-md": ["rounded-se-lg", "rounded-ee-lg"],
  }
  for (const [side, own] of Object.entries(corners)) {
    decorated(side, "rounded-md", replace)
    for (const corner of own) {
      decorated(corner, side, replace)
      decorated(corner, "rounded-md", replace)
      refine(side, corner)
    }
  }
  coexist("rounded-s-md", "rounded-e-md")
  coexist("rounded-ss-lg", "rounded-e-md")
  coexist("rounded-se-lg", "rounded-s-md")
  coexist("rounded-ss-lg", "rounded-es-lg")
  coexist("rounded-s-md", "rounded-l-md")
  coexist("rounded-ss-lg", "rounded-tl-lg")

  // Logical sizes follow upstream: they only replace themselves.
  for (const [first, last] of [
    ["inline-4", "inline-full"],
    ["min-inline-4", "min-inline-full"],
    ["max-inline-4", "max-inline-full"],
    ["block-4", "block-full"],
    ["min-block-4", "min-block-full"],
    ["max-block-4", "max-block-full"],
  ]) {
    decorated(first, last, replace)
  }
  coexist("inline-4", "block-4")
  coexist("inline-4", "w-4")
  coexist("block-4", "h-4")
  coexist("inline-4", "size-4")
  coexist("block-4", "size-4")

  return { merges }
}

export const expectations = { default_config: defaultConfig(), logical: logical() }
