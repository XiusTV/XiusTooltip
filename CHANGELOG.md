# Changelog

## 1.2.2

### Added
- Disenchant value and material breakdown on eligible equipment tooltips, with Always On or Shift / Alt / Ctrl display.

### Fixed
- Docked health and power bars no longer cover the tooltip border, and bar values no longer spill past short unit tooltips.

## 1.2.0

### Changed
- Replaced `GearScore.lua` with `GearRating.lua` and updated tooltip item/unit rating display and options.
- Cleaned up TOC metadata and documentation.

## 1.0.1
### Fixed
- Tooltip SetPoint / anchor-family connection error when Blizzard re-anchors GameTooltip after custom addon tooltip positioning (clears leftover points on hide and relies on Xius Core's default-anchor guard).

## 1.0.0
### Added
- **Classic dark tooltip styling** — Dark slate background and clean borders via `NineSlice`, with automatic bottom breathing room above docked bars
- **Class & rarity borders** — Player class-colored and NPC reaction-colored borders on unit tooltips, plus item-quality colored borders on item tooltips
- **Unit identity & guild ranks** — Class-colored names and race/class text, player titles (`UnitPVPName`), `<Guild Name>` in classic green, and detailed `RankName [Rank X]` rank formatting
- **Target of Target (`Target:`)** — Displays who any hovered unit (including yourself) is targeting, highlighting `You` in bright yellow
- **Talents & dual-spec** — Displays active and secondary specializations with tree point splits via a throttled, combat-safe inspect cache
- **Gear Rating & average iLvl** — Calculates equipped player Gear Rating and average item level on unit tooltips, plus Gear Rating and item level on equippable item tooltips
- **Zone / location** — Shows current zone or subzone for yourself and group members
- **Docked health & power bars** — Green health bar and class-appropriate Mana/Rage/Energy/Focus bar directly beneath `GameTooltip` with optional `cur / max (pct%)` bar text
- **Positioning & layout** — Supports Default Corner, Follow Cursor, and draggable Custom Anchor (`Move Tooltip`), with automatic line wrapping at your configured max width
- **Xius Core integration** — Registers cleanly under `Xius Core` with two settings tabs (**Tooltip Content** and **Bars & Position**), `/xtt`, `/xtooltip`, and `/xius tooltip`
- **Dedicated `XiusTooltip_Forever.toc`** — Built for **World of Warcraft: Forever** with strict secret-value guards
