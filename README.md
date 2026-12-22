# AI Usage Tracker

A macOS menu-bar app for checking remaining usage in Codex and Claude Code. It does not track general ChatGPT or Claude app usage, API billing, or token totals.

<img src="AI%20Usage%20Tracker%20panel%20light.png" alt="AI Usage Tracker panel" width="300" align="left">

## Interface

Each section shows remaining allowance, reset time and last update for the windows reported by the tools, usually 5-hour and weekly. The bars are calculated as 100% minus the reported percentage used.

Codex has **Refresh** and **Disconnect** controls. Claude Code must be running to update its numbers; old readings are marked stale. The Claude bridge can be removed from the panel.

20% alerts are optional. Enable them in the panel and allow notifications in macOS.

**Menu-bar icon:** The app uses the lowest window from each service. Red means both are at or below 20%. Otherwise, yellow means their average is at or below 60%, and green is above that. Gray means a source is missing or Claude data is stale.

<br clear="left">

## Setup

Open `AI Usage Tracker.xcodeproj` in Xcode, select the AI Usage Tracker scheme and run it on macOS.

Install the [Codex CLI](https://learn.chatgpt.com/docs/codex/cli) and sign in with ChatGPT. Click Connect in the tracker. The app starts the CLI; it doesn't install or sign in to Codex for you.

Install and sign in to [Claude Code](https://code.claude.com/docs/en/setup). In the panel, install the Claude Code bridge, then run Claude Code to send a status update. The tracker doesn't install Claude Code.

## How it gets the data

**Codex:** Connect starts `codex app-server`. The tracker talks to it over standard input and output using JSON-RPC, calls `account/rateLimits/read` on connection and every 60 seconds, and listens for updates. It uses the CLI's existing sign-in; the tracker doesn't ask for an API key.

**Claude Code:** The bridge adds a status-line command to `~/.claude/settings.json` only if there isn't one already. It writes Claude Code's `rate_limits` to `~/.ai-usage-tracker/claude.json`. The tracker reads that file every 5 seconds and marks it stale after 150 seconds without an update. You can remove the bridge from the panel.

Neither integration makes a separate direct API request for usage. The available windows depend on what Codex and Claude Code report.

## Troubleshooting

**Codex won't connect:** Make sure `codex` is installed and signed in, then try Connect again.

**Claude numbers are stale:** Run Claude Code after installing the bridge and wait for a status update.

**Bridge won't install:** Check for an existing status line in `~/.claude/settings.json`. The tracker won't overwrite it.
