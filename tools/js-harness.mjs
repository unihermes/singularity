// Runs the shell's plain-JS modules in Node, for the tools/test-*.mjs tests.
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

export const repo = path.join(path.dirname(fileURLToPath(import.meta.url)), "..")
export const services = path.join(repo, "dotfiles/quickshell/.config/quickshell/services")
export const hypr = (name) => fs.readFileSync(path.join(repo, "dotfiles/hypr/.config/hypr", name), "utf8")
export const looks = hypr("looks.lua"), input = hypr("input.lua")
export const binds = fs.readFileSync(path.join(repo, "dotfiles/singularity/.config/singularity/binds.defaults.lua"), "utf8")

// a colour as QML's: channels 0..1, and its hex as a string
export const colour = (r, g, b, a = 1) => ({ r, g, b, a, toString: () =>
    "#" + (a < 1 ? [a, r, g, b] : [r, g, b]).map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") })
const Qt = { formatDateTime: (d) => d.toISOString(), rgba: colour,
    lighter: (c, by) => colour(...[c.r, c.g, c.b].map(v => Math.min(1, v * by))),
    darker: (c, by) => colour(...[c.r, c.g, c.b].map(v => v / by)) }
const loaded = {}

// A module as the engine would run it: pragma stripped, imports first, its own
// context, a minimal `Qt`. `name` is its path in services/.
export function load(name) {
    if (loaded[name]) return loaded[name]
    let src = fs.readFileSync(path.join(services, name), "utf8")
    const ctx = { Qt, Math, Number, String, JSON, Date, Array, Object, RegExp, isFinite, parseInt, parseFloat }
    src = src.replace(/^\.pragma library\s*$/m, "")
    src = src.replace(/^\.import "([^"]+)" as (\w+)\s*$/mg, (_, file, as) => {
        ctx[as] = load(path.join(path.dirname(name), file))
        return ""
    })
    vm.createContext(ctx)
    vm.runInContext(src, ctx, { filename: name })
    return (loaded[name] = ctx)
}
