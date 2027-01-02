# Sidebars

Both come and go as the windows do (`WindowMotion`): Motion's Window animation and
Window speed, the slides from the edge they hang on, None at once.

## Notification sidebar

Built 2026-10-25 (the bell, `sidebar/NotificationSidebar.qml`). The
notification history as a panel down the right edge like the Claude
sidebar (the two take turns): out until the bell, its ×, Escape, a click
off it (the bars excepted) or opening a notification from it. Clear all on
the heading. Newest first under a subhead per day (Today, Yesterday, the
date), each notification a few lines: the app's icon, the title and its
age (× on hover), two lines of
its text. A click opens it in place, the icon staying put: the title
larger, an accent rail down from the icon, and under the title the app and
age, the text, the picture and the buttons as links (Open · the app's own
· More). Do Not Disturb and Settings at the foot. While it's out nothing
pops up; it all arrives in the list.
The AI assistants never pile up: the sidebar's, the terminal CLIs' and
Claude's app share one card, the next replacing it
(`Notifications.isAssistant`).

## Claude sidebar

Built 2026-10-24 (SUPER+I, `sidebar/`, `services/ai/Ai.qml`). Not a flyout: a
panel down the right edge of the focused screen, under the bar, in the
panel's frame with sections. It stays out until SUPER+I, its ×, Escape or
a click off it, the bars included, unless pinned. Pin releases the focus grab
so other windows can be used while it stays open; explicit close still works.
Opening the scratchpad or activating another window hands it keyboard focus,
leaving the sidebar open. Clicking inside the sidebar takes the keyboard back.
It runs in its own Quickshell process
(`AiHost.qml`), so a shell reload leaves a conversation running and the
grab can't take the shell's bars in.

The header's Center button (Ctrl+D) moves the sidebar into a centered window; Dock
returns it to the right edge. The choice is remembered. The centered panel
uses a 1040px base width, stays within the screen's usable area,
and fades with a short vertical motion. Both placements keep the same
conversation, keyboard shortcuts, pin and click-away behavior.

- **Codex** (`services/ai/CodexSession.qml`, `codex app-server`): Chat and
  Code can run on Codex instead, the Claude/Codex heading with its icon
  switching the tab (each engine keeps its own conversation, model and
  past sessions). The same transcript, attachments and prompt cards: its
  command and file-change approvals are Allow / Allow for this session /
  Deny. Code's mode picks its sandbox (Ask first and Plan read-only,
  Accept edits and Auto writing in the folder, its git directory and the
  network, so they can commit and push; Auto never asking); Chat's
  Codex only reads. The heading reads CODEX while it's on.
- **Ollama** runs Claude Code on a local model (`scripts/ollama-claude.py`), with a Claude
  folder of its own and no sign-in there, so it never uses the Claude account or its limits.
  It gets the file and command tools only, to fit the 32768-token context. The model picker
  lists the installed models, gemma4:12b and qwen3.5:9b first (the best measured on a 12 GB
  GPU). Chat and Code keep separate conversations and past sessions, apart from Claude's;
  Code has the same prompt cards, with Ask first and Accept edits: Auto's safety check runs
  only on Anthropic's servers. A model that repeats the same
  command three times is told to stop.
- **Antigravity** (`services/ai/AntigravitySession.qml`, Google's `agy acp` through
  `scripts/antigravity.py`) has the same transcript, attachments, cards, model, reasoning, plan
  mode, usage and past conversations. It runs with settings of its own that ask before every
  edit (`agy` in a terminal keeps the user's); Accept edits and Auto accept the ones inside
  the folder, except files that run or unlock things (`.git`, `.ssh`, shell startup files).
  A plan shows as a reply. `sudo` in its commands asks for the password in a window
  (`scripts/sudo/sudo`, then `sudo-askpass`), except in Auto, whose sandbox rules sudo out.
- **Hermes** (`services/ai/HermesSession.qml`, `hermes acp`): its model menu lists what Hermes offers
  (`scripts/hermes-models.py`), with the provider; the chip shows the model alone.
- **Heading** CLAUDE, CODEX, OLLAMA, HERMES or ANTIGRAVITY, with Reload, Pin, Center/Dock and × as bare glyphs, each with its name and key on hover (`HoverTip`). Chat
  and Code follow as a segmented strip, a ● on a tab with something unread.
  Provider, model and reasoning choices open in floating, styled menus by their controls,
  left edge to left edge (the provider's with the heading's icon).
  New and History sit above the composer. Reload saves state and reloads the
  sidebar when all sessions are idle.
- **Usage** under the tabs: a meter each for the
  five-hour and weekly windows of the tab's engine (Claude's, Codex's or Antigravity's), used % and when it
  resets (the time today, the weekday this week, else the date); alert
  colour from 90%. Read by `ai.py usage` (Claude's usage endpoint with
  Claude Code's token; Codex's app server; `agy usage`) every two minutes while
  the sidebar shows, for the engines a tab is on, and after each reply's rate-limit event.
- **Code's folder** as a row (a click lists the folders in its place,
  with a field for any other). Remove, on a listed folder's hover, takes it off the
  list until it's opened again; the folder and its conversations stay.
- **The conversation** takes the rest (redrawn 2026-12-28): what you sent in an accent-tinted
  bubble at the right, its screenshots small under it. A rule with the prompt's time separates
  turns. Reasoning, when the engine provides it, is dim italics under a THINKING caption and
  quiet rail. A turn's notes and tool calls share one box (`services/ai/AiSteps.js`), open while it
  works and folded to "3 steps · the last one" once the reply is in; a stopped turn's stays
  open. The reply sits under its engine's icon and name with a rule, brighter than the notes.
  Replies are markdown you can select
  (`services/Markdown.js`: inline code tinted, tables ruled), each fenced
  block in a darker box of its own with its language and Copy; each
  tool call a quiet line (spinner, tick, ✗; a multi-line command shows
  its first line), a run of them close together, that opens in place to
  its diff or command and its output. Scrolling up reveals a Latest chip to
  return to the end and resume following replies.
  Edit, on the last message sent, puts it and its screenshots back in the box to go out
  as a new message; Copy reply sits under a finished reply.
- **Shortcuts** (`AiKeys.qml`): Ctrl+/ or /keys lists them in the conversation's place.
- **History** (`AiPast.qml`) takes the conversation's place: a search over the latest 100, the
  matches by day, ↑↓ and Enter to open. Delete, on hover, takes two clicks and moves the file to
  the trash: Claude's and Ollama's only, and not one open in a tab.
- **Files dropped** anywhere on the panel (from a file manager) attach to
  the next message: an image scaled like a screenshot, text as text,
  anything else as its path; the panel shows "Drop to attach" while one
  hovers.
- **While it's away**, a finished reply or a prompt waiting is a
  notification ("Claude · Code: done") with Open, which brings it out on
  that tab.
- **A prompt waiting** sits in its own section over the composer:
  what it wants, the command or plan in full, then Allow, the CLI's own
  "don't ask again" and Deny (Approve / Keep planning for a plan), numbered for
  Alt+1 to 3; Alt+Enter is the first. A question's options are boxes with what
  each means, picked by a click or Alt+number, over a field for another answer.
  It names the tab's provider, and reads "1 of 3" when more wait behind it.
- **Composer:** attachments as chips (hover reads Remove), the slash
  commands matching a / typed at the start (↑↓ pick, Tab or Enter take:
  /clear, /new, /model, /mode, /past, /keys and /compact, then the CLI's own),
  the box (Enter sends, Shift+Enter a new line, Ctrl+L, Ctrl+N or /clear
  start over), then 󰐕 (Area, Window, Screen, Paste, Selected), the model
  (the one running when left on Default), reasoning and Code's mode as menus
  (↑↓ move, Enter takes; Shift+Tab steps the mode without its menu), what it's doing (pulsing) or the context used, Send or
  Stop. The controls wrap onto another line when space is tight; Send and
  Stop stay at the right, and long model and attachment names elide.
- **Mockups:** both engines receive the same instruction to return self-contained
  interactive HTML artifacts; the transcript shows a card that opens a standalone
  window, opens the browser or copies the source.
- **Shell commands:** a message starting with `!` runs in the tab's folder
  without an AI turn, for either engine. Its command, output and exit status
  appear in an expanded tool row; a click can collapse it and Stop cancels it. Results accompany the next AI message.
  Typing `!` offers recent and common commands; ↑↓ selects and Tab or a click
  fills the box, while Enter runs the text in it. Recent commands persist across
  sidebar reloads. Attachments stay queued for that message. Commands run as the user, independently
  of the AI's permission mode, and each starts a fresh shell.
- **Bar module** (key `claude`, the old module's, so a saved hide holds): the
  robot glyph, a spinner while it works, accent while a prompt waits or a
  reply is unread.
