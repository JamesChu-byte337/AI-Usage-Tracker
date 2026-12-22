# AI Usage Tracker

A macOS menu-bar app for checking remaining usage in Codex and Claude Code. It does not track general ChatGPT or Claude app usage, API billing, or token totals.

<img src="AI%20Usage%20Tracker%20panel%20light.png" alt="AI Usage Tracker panel" width="300" align="left">

## What it shows

The panel shows the remaining percentage, a bar, reset time, and last update for each available limit window (usually 5-hour and weekly). Remaining usage is calculated as 100% minus the reported percentage used. The menu-bar icon changes color with the available data and turns gray when a source is missing or stale.

Optional notifications warn when a window reaches 20% remaining. Enable alerts in the panel and allow notifications in macOS.

From the panel, use **Refresh** to request a new Codex reading or **Disconnect** to stop the connection. Claude Code sends updates while it runs; the last-update timestamp helps identify stale values. The Claude Code bridge can also be removed from the panel.

**Menu-bar colors:** The icon uses each service's lowest reported window. It is green when their average is above 60%, yellow at 60% or below, and red when both are at or below 20%. Gray means a source is missing or Claude data is stale.


<br clear="left">

## Setup

Build with macOS and Xcode. Open `AI Usage Tracker.xcodeproj`, select the AI Usage Tracker scheme, and run it.

Install the [Codex CLI](https://learn.chatgpt.com/docs/codex/cli) and sign in with ChatGPT to use the Codex section. The tracker starts the CLI when you click Connect; it does not install or sign in to Codex for you. If it cannot start, check that `codex` is installed and signed in.

Install and sign in to [Claude Code](https://code.claude.com/docs/en/setup) for the Claude section. In the tracker panel, install the Claude Code bridge, then use Claude Code to generate a status update. The tracker does not install Claude Code itself.

## Data flow

**Codex:** The app launches `codex app-server` and communicates over standard input and output using JSON-RPC. It requests `account/rateLimits/read` on connection and every 60 seconds, and reads rate-limit updates from the server. The CLI uses its existing sign-in; the tracker does not ask for an API key.

**Claude Code:** The bridge adds a status-line command to `~/.claude/settings.json` only if there is no existing status line. It writes the `rate_limits` supplied by Claude Code to `~/.ai-usage-tracker/claude.json`. The tracker reads that local file every 5 seconds and marks the data stale after 150 seconds without an update. Claude Code must be running and sending status updates for the values to change. The bridge can be removed from the panel.

The tracker reads limits through these local integrations; it does not make a separate direct API request for usage. Availability and window names depend on what the two tools report.

## Troubleshooting

- **Codex does not connect:** Check that `codex` is installed and signed in, then use Connect in the panel.
- **Claude data is stale:** Run Claude Code after installing the bridge so it can send a status update. Snapshots are marked stale after 150 seconds without an update.
- **Bridge not installed:** The tracker does not overwrite an existing status line. Check `~/.claude/settings.json` before changing that configuration.
