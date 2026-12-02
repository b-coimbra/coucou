# b-coimbra's fork: what this fork adds

This fork (`b-coimbra/coucou`) follows the upstream project (`Louis-CFM/coucou`) and adds the features below. None of them are on the upstream `main` branch. Everything here is in the **GitHub build** of the Mac app (the App Store build leaves these out, `#if !APPSTORE`), unless a line says otherwise.

Each feature has an on/off switch, and most are display-only: they show things on the notch and never act on your behalf.

## Grok Bot

- **Pill** showing the latest Grok Bot message, and waiting approvals and questions. A click opens Grok Bot. Reads Grok Bot's local storage; nothing is sent.
- **Notifications**: a new message, approval or question opens the notch while Grok Bot is not in front. It never opens over an approval, a question or a card you are using. Turn it off in **Settings → Agents → Grok Bot**. Message text stays in memory and is not shared with the phone links.
- Design notes: [`GROK_BOT_INTEGRATION.md`](GROK_BOT_INTEGRATION.md).

## Edge Light

A thin glowing line around the screen that lights up on events. Ported from Minhoca. Design notes: [`EDGE_LIGHT.md`](EDGE_LIGHT.md).

- **Settings → Edge Light**: master switch (off by default), Do not disturb, continuous mode, line thickness, corner radius, glow, and follow-the-notch.
- **Per-source colours** with a **Test** button: CI passed, CI failed, a Cursor agent that finished or needs you, and the next meeting. **Reset to defaults** restores the original colours.

## Dev flow

Four pills for a developer's day, in **Settings → Integrations → Dev flow**. Display only; a click opens a web page or an app.

- **Jira**: the `POC-123`-style key of the active repository's branch, with its status and summary when a Jira email and API token are saved. The token is stored in the Keychain. Site and project key are configurable.
- **My PRs**: your open pull requests with their checks, plus reviews and comments from others. Read every 3 minutes with the GitHub CLI. A dot marks what is new since you last looked.
- **Reviews**: pull requests waiting for your review, oldest first.
- **Branch**: the active repository's branch, changed files, and distance to its upstream. Picks the pinned repository, else the one in your editor or terminal (only if Accessibility is already allowed), else the one changed last under `~/dev`.
- **CI alert**: the Edge Light flashes green or red when a pull request's running checks finish (needs Edge Light on).

## Agents

- **Claude plan usage reset countdown**: shows when your 5-hour or weekly Claude limit resets.
- **Headless Claude jobs**: tracks `claude -p` runs on this Mac in the agents activity view. It only reads process information; it starts nothing.
- **Cursor Edge Light ping**: the Edge Light lights up when a Cursor agent finishes or needs your input.

## Day

In **Settings → Integrations → Day**.

- **Next meeting countdown** from your calendar (EventKit), with an allowlisted **Join** button.
- **Do not disturb filter**: hides pills that are not relevant while Do not disturb is on.
- **Friday timesheet nudge**: a pill that appears on the chosen weekday and time, and hides once dismissed for the week. Day and time are configurable.

## Glance and badges

- **Glance items** in the closed notch (**Settings → General → Glance**): CI, Jira, next meeting, Claude/Codex usage, Grok Bot, and Slack.
- **Slack and Mail badge pills** (**Settings → Integrations → Badges**): show the unread count from the Dock badge. Read through `lsappinfo`, so no extra permission is needed.

## Quality of life

In **Settings → General → Pills** unless noted.

- **Hover preview**: resting the pointer on a pill in the open island shows its card without choosing it. Showing a preview reads nothing new and marks nothing as seen.
- **Attention first**: approvals, questions, meetings within 10 minutes, failing checks on your newest pull request, and pills with a dot move to the first page. The main pill stays first.
- **Paging instead of a 4-pill cap**: extra pills sit on pages you reach with arrows.
- **Close on click outside** (**Settings → General**, on by default): a click outside Coucou folds the open island.
- **Keep Mac awake** (cup in the island header, not in Settings): click to keep the Mac awake until you click again; right-click for 30 min, 1 h, 2 h, 4 h, or "Let the screen turn off" (system stays awake, screen sleeps on its timer) and "Turn the screen off now". Uses power assertions like `caffeinate`, so it ends when Coucou quits. A cup with the time left shows in the menu bar while it is on.

## Build

- A GitHub Actions workflow (`.github/workflows/build.yml`) builds the macOS app on `macos-latest`.

## Keeping this file current

When a fork-only feature lands or changes, update this file in the same commit. Upstream's own changes are listed in [`CHANGELOG.md`](CHANGELOG.md) and the upstream release notes.
