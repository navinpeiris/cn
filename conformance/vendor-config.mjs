import { writeFileSync } from "node:fs"
import { getDefaultConfig, validators } from "tailwind-merge"

const validatorNames = new Map(Object.entries(validators).map(([name, fn]) => [fn, name]))

const scaleOf = (themeGetter) => {
  let scale
  themeGetter(new Proxy({}, { get: (_, key) => ((scale = key), []) }))
  return scale
}

const serialize = (definition) => {
  if (typeof definition === "string") return definition
  if (typeof definition === "object") return serializeAll(definition)
  if (definition.isThemeGetter) return { $t: scaleOf(definition) }
  const name = validatorNames.get(definition)
  if (!name) throw new Error(`unknown validator ${definition}`)
  return { $v: name }
}

const serializeAll = (groups) =>
  Object.fromEntries(Object.entries(groups).map(([name, group]) => [name, group.map(serialize)]))

const { cacheSize: _, theme, classGroups, ...rest } = getDefaultConfig()

writeFileSync(
  new URL("../lib/cn/default_config.json", import.meta.url),
  JSON.stringify(
    { theme: serializeAll(theme), classGroups: serializeAll(classGroups), ...rest },
    null,
    1
  ) + "\n"
)
