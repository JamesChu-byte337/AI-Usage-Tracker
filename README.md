# AI Usage Tracker

A macOS menu-bar app for viewing remaining Codex and Claude Code usage limits.

## Features

See remaining percentages, progress bars, reset times, and freshness for available usage windows. The menu-bar indicator changes color with remaining usage and turns gray when data is missing or stale.

Optional notifications alert you when a usage window reaches 20% remaining. Codex data comes from the signed-in Codex CLI; Claude Code data comes through a local status-line bridge.

## Requirements

To build the app, use macOS and Xcode. Codex usage requires a signed-in Codex CLI. Claude Code usage requires Claude Code and the app's status-line bridge.

## Build and run

Open `AI Usage Tracker.xcodeproj` in Xcode, select the AI Usage Tracker scheme, and run the app.

Open the menu-bar item to connect Codex and install the Claude Code bridge. Use Claude Code to produce a status update. Allow notifications if you want low-usage alerts.

## Notes

The app tracks Codex and Claude Code limits, not general ChatGPT or Claude consumer-app usage. Displayed values depend on the data provided by those tools. Claude Code data can become stale when no new status updates are received.
