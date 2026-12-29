.pragma library
// The steps of a turn: from its first note or tool call to its last tool call,
// whatever was thought between them included. What follows the last call may
// be the reply, so it stays out. The user's own ! commands (no toolId) aren't
// steps.
//
// find(get, count) -> for each row its run, or undefined:
//   { start, end, steps, last: the last call's line, done: a reply followed }
function find(get, count) {
    var out = new Array(count), run = null, waiting = null
    for (var i = 0; i < count; i++) {
        var r = get(i)
        var call = r.kind === "tool" && r.toolId !== "", note = r.kind === "assistant" && !r.final
        if (call || note) {
            if (!run) run = { start: i, end: -1, steps: 0, pending: 0, last: "", done: false }
            run.pending++
            if (call) {
                for (var j = run.end < 0 ? run.start : run.end + 1; j <= i; j++) out[j] = run
                run.end = i
                run.steps += run.pending
                run.pending = 0
                run.last = r.detail
                waiting = run
            }
        } else if (r.kind !== "reasoning") {
            if (r.kind === "assistant" && waiting) waiting.done = true
            if (r.kind === "user") waiting = null
            run = null
        }
    }
    return out
}
