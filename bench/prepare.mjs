// Downloads the cn() calls that https://github.com/shadcn-ui/cn recorded from 58 open source
// projects, and what tailwind-merge returns for each distinct one.
import { mkdirSync, writeFileSync } from "node:fs"
import { createRequire } from "node:module"

const { clsx } = createRequire(new URL("../conformance/", import.meta.url))("clsx")
const { twMerge } = createRequire(new URL("../conformance/", import.meta.url))("tailwind-merge")

const corpora =
  "https://raw.githubusercontent.com/shadcn-ui/cn/b6a8dbe5ef67bbcafe70bf8548e640ab34a38206/packages/conformance/bench/corpora"

const fetchJson = async (name) => {
  const response = await fetch(`${corpora}/${name}.json`)
  if (!response.ok) throw new Error(`${response.status} ${response.url}`)
  return response.json()
}

const projects = (await fetchJson("repos")).map(({ name }) => name)
const calls = (await Promise.all(projects.map(fetchJson))).flat()
const distinct = new Map(calls.map((args) => [JSON.stringify(args), args]))
const cases = [...distinct.values()].map((args) => [args, twMerge(clsx(args))])

mkdirSync(new URL("data/", import.meta.url), { recursive: true })
writeFileSync(new URL("data/cases.json", import.meta.url), JSON.stringify(cases))
console.log(`${projects.length} projects, ${calls.length} calls, ${cases.length} distinct`)
