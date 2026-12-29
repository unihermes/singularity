// Claude Code's theme. See Common.js.

.pragma library
.import "Common.js" as C

// A Claude Code theme: the look's ramp for text and chrome, the accent
// for Claude's marks, good/alert for success/error. Diff and subagent
// colours stay Claude's.
function json(theme) {
    var rgb = c => "rgb(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + ","
        + Math.round(c.b * 255) + ")"
    var a = rgb(theme.accent)
    var shimmer = rgb(C.mixColor(theme.accent, theme.bright, 0.4))
    var o = {
        text: rgb(theme.text), inverseText: rgb(theme.base),
        inactive: rgb(theme.subtext), inactiveShimmer: rgb(theme.text),
        subtle: rgb(theme.border),
        promptBorder: rgb(theme.muted), promptBorderShimmer: rgb(theme.subtext),
        bashBorder: rgb(theme.bright),
        planMode: rgb(theme.subtext), ide: rgb(theme.subtext),
        success: rgb(theme.good), error: rgb(theme.alert),
        userMessageBackground: rgb(theme.surface),
        userMessageBackgroundHover: rgb(theme.overlay),
        composerSidebarBackground: rgb(theme.surface),
        bashMessageBackgroundColor: rgb(theme.overlay),
        memoryBackgroundColor: rgb(theme.overlay),
        selectionBg: a, rate_limit_empty: rgb(theme.border),
        clawd_background: rgb(theme.base),
    }
    var accented = ["claude", "clawd_body", "briefLabelClaude", "briefLabelYou",
        "permission", "suggestion", "remember", "autoAccept", "skill", "merged",
        "effortUltra", "rate_limit_fill", "claudeBlue_FOR_SYSTEM_SPINNER"]
    for (var i = 0; i < accented.length; i++) o[accented[i]] = a
    var shimmers = ["claudeShimmer", "permissionShimmer", "autoAcceptShimmer",
        "claudeBlueShimmer_FOR_SYSTEM_SPINNER"]
    for (i = 0; i < shimmers.length; i++) o[shimmers[i]] = shimmer
    var text = JSON.stringify({ name: "Singularity", base: theme.isLight ? "light" : "dark",
        overrides: o }, null, 2) + "\n"
    return text
}
