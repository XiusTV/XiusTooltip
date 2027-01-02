# Changelog

## v1.2.4 (2027-01-02)

- Added optional compact stat-line shortening and gathering node required-skill tooltip lines in `ItemTooltip.lua` and `Options.lua`.
- Refined `UnitTooltip.lua`, `GearRating.lua`, and `Core.lua` for WoW Forever 1.60.1 and XiusCore theme alignment.

## 1.2.3

### Added
- Kills-to-level estimate and improved player zone resolution (instance, raid, guild, and map fallbacks) on unit tooltips.

### Fixed
- Combat-safe inspect event handling in GearRating and tooltip formatting polish.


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
- **Classic dark tooltip styling** â€” Dark slate background and clean borders via `NineSlice`, with automatic bottom breathing room above docked bars
- **Class & rarity borders** â€” Player class-colored and NPC reaction-colored borders on unit tooltips, plus item-quality colored borders on item tooltips
- **Unit identity & guild ranks** â€” Class-colored names and race/class text, player titles (`UnitPVPName`), `<Guild Name>` in classic green, and detailed `RankName [Rank X]` rank formatting
- **Target of Target (`Target:`)** â€” Displays who any hovered unit (including yourself) is targeting, highlighting `You` in bright yellow
- **Talents & dual-spec** â€” Displays active and secondary specializations with tree point splits via a throttled, combat-safe inspect cache
- **Gear Rating & average iLvl** â€” Calculates equipped player Gear Rating and average item level on unit tooltips, plus Gear Rating and item level on equippable item tooltips
- **Zone / location** â€” Shows current zone or subzone for yourself and group members
- **Docked health & power bars** â€” Green health bar and class-appropriate Mana/Rage/Energy/Focus bar directly beneath `GameTooltip` with optional `cur / max (pct%)` bar text
- **Positioning & layout** â€” Supports Default Corner, Follow Cursor, and draggable Custom Anchor (`Move Tooltip`), with automatic line wrapping at your configured max width
- **Xius Core integration** â€” Registers cleanly under `Xius Core` with two settings tabs (**Tooltip Content** and **Bars & Position**), `/xtt`, `/xtooltip`, and `/xius tooltip`
- **Dedicated `XiusTooltip_Forever.toc`** â€” Built for **World of Warcraft: Forever** with strict secret-value guards
