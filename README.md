# Xius Tooltip

> Classic unit and item tooltips with Gear Rating, average item level, talents, guild ranks, class/rarity borders, and docked bars.

## Overview

**Xius Tooltip** replaces default unit and item tooltips with a clean, classic dark tooltip tailored for **World of Warcraft: Forever**. See class-colored names and borders, player titles, guild names with full rank indices, Target of Target, dual-spec talents, Gear Rating, average item level, zone location, and docked health/power bars directly under `GameTooltip`.

Settings live inside **Xius Core**. Open them with `/xtt`, `/xtooltip`, or `/xius tooltip`.

## Features

- **Classic dark theme & colored borders** — Dark slate tooltip frame with class/reaction-colored unit borders and rarity-colored item borders
- **Unit identity & guild ranks** — Class-colored names and race/class text, player titles (`UnitPVPName`), `<Guild Name>` in classic green, and `RankName [Rank X]` rank format
- **Target of Target (`Target:`)** — Shows who the hovered unit (including yourself) is targeting, highlighting `You` in bright yellow
- **Talents & dual-spec** — Displays active and secondary specializations with tree point splits via a throttled, combat-safe inspect cache
- **Gear Rating & average iLvl** — Calculates equipped player Gear Rating and average item level on unit tooltips, plus Gear Rating and item level on equippable item tooltips
- **Zone / location** — Shows current zone or subzone for yourself and group members
- **Docked health & power bars** — Green health bar and class-appropriate Mana/Rage/Energy/Focus bar directly beneath `GameTooltip` with optional `cur / max (pct%)` bar text
- **Positioning & line wrapping** — Choose Default Corner, Follow Cursor, or a draggable Custom Anchor (`Move Tooltip`), with automatic wrapping at your configured max width
- **Secret-safe handling** — Guards WoW Forever protected values cleanly in and out of combat

## Slash Commands

Primary command: `/xtt` (alias: `/xtooltip`)

| Command | Action |
| :--- | :--- |
| `/xtt` | Open Xius Tooltip settings in Xius Core |
| `/xtt move` | Toggle the draggable custom tooltip anchor |
| `/xtt lock` | Lock the custom tooltip anchor |
| `/xtt reset` | Reset tooltip position to default |
| `/xtt reset all` | Restore all settings to defaults |

## Dependencies

Requires **[Xius Core](https://www.curseforge.com/wow/addons/xius-core)** (`/xius`).

## Compatibility

Built for **World of Warcraft: Forever**.

## More from Xius

- **[Xius Core](https://www.curseforge.com/wow/addons/xius-core):** Central configuration hub and QoL suite.
- **[Xius Threat Meter](https://www.curseforge.com/wow/addons/xius-threat-meter):** Lightweight aggro tracking.
- **[Xius XP & Rep Tracker](https://www.curseforge.com/wow/addons/xius-xp-and-reputation-tracker):** Session progress monitoring.
- **[Xius Marks Bar](https://www.curseforge.com/wow/addons/xius-marks-bar):** Compact raid marking.
- **[Xius Max Graphics](https://www.curseforge.com/wow/addons/xius-max-graphics):** Engine optimization tool.
- **[Xius Kill Streak](https://www.curseforge.com/wow/addons/xius-kill-streak):** Combat performance announcements.
- **[Xius It's Dead](https://www.curseforge.com/wow/addons/xius-its-dead):** DoT lethality and TTK tracker.
- **[Xius Gear Set](https://www.curseforge.com/wow/addons/xius-gear-set):** Quick equipment set manager.
- **[Xius Spell Upgrade](https://www.curseforge.com/wow/addons/xius-spell-upgrade):** Action bar spell rank upgrade alerts.
- **[Xius Debug](https://www.curseforge.com/wow/addons/xius-debug):** Developer diagnostic utility.

## Author

**Xius** ([Twitch](https://www.twitch.tv/xiustv) | [GitHub](https://github.com/XiusTV))
