#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/coucou-qol.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
APP=NotchBuddy/Sources/App
# The pills' order reads the notch glance's items, hence the glance's own types.
swiftc -swift-version 6 -strict-concurrency=complete \
    "$APP/GrokBotReader.swift" \
    "$APP/ClaudePlanGauge.swift" \
    "$APP/DevFlow/DevFlowPills.swift" \
    "$APP/DevFlow/JiraIssue.swift" \
    "$APP/DevFlow/PullRequests.swift" \
    "$APP/Agents/AgentPills.swift" \
    "$APP/Agents/UsageReset.swift" \
    "$APP/Day/DayPills.swift" \
    "$APP/Day/Meetings.swift" \
    "$APP/Badges/DockBadge.swift" \
    "$APP/Glance/GlanceItems.swift" \
    "$APP/SessionBoard.swift" \
    "$APP/QoL/QoLSettings.swift" \
    "$APP/QoL/PillOrder.swift" \
    "$APP/EdgeLight/EdgeLightColors.swift" \
    tests/QolTests.swift -o "$TEST_DIR/qol-tests"
"$TEST_DIR/qol-tests"
