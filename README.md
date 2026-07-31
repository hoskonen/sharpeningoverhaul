# Sharpening Overhaul

Sharpening Overhaul adds a Craftsmanship-based lower condition limit to the
Kingdom Come: Deliverance II sharpening minigame.

After a selected weapon is initialized by the native sharpening system, the
mod reads `Sharpening.GetTotalQuality()`. Testing shows that this is the
weapon's displayed condition during sharpening regardless of its quality tier.
If Henry's skill is insufficient for that condition, the mod immediately stops
sharpening, releases the grindstone, and displays a localized failure message.

The mod does not write internal item health.

## Runtime architecture

- `SharpeningOverhaul.lua` owns module loading and gameplay startup.
- `SO_Config.lua` owns defaults, authored curves, localization bands, and pure
  threshold calculations.
- `SO_UI.lua` owns player messages and logging levels.
- `SO_Settings.lua` owns runtime settings, validation, and optional LuaDB
  persistence.
- `SO_ModMenu.lua` is an optional Mod Configuration Menu adapter.
- `SO_Condition.lua` reads Craftsmanship and live sharpening condition.
- `SO_Selection.lua` owns rejection messages.
- `SO_Hooks.lua` installs and migrates the engine wrappers.

The initializer is the sole owner of loading the bootstrap. Hook metadata,
runtime settings, and ModMenu listener closures survive script reloads to
avoid stacked wrappers, lost session settings, or duplicate callbacks.

## Craftsmanship progression

The authored minimum-condition curve is:

| Craftsmanship | Minimum condition |
|---:|---:|
| 1 | 75% |
| 2 | 73% |
| 3 | 71% |
| 4 | 69% |
| 5 | 67% |
| 6 | 65% |
| 7 | 62% |
| 8 | 59% |
| 9 | 56% |
| 10 | 53% |
| 11 | 50% |
| 12 | 47% |
| 13 | 44% |
| 14 | 41% |
| 15 | 38% |
| 16 | 34% |
| 17 | 30% |
| 18 | 26% |
| 19 | 23% |
| 20 | 20% |
| 21 | 17% |
| 22 | 14% |
| 23 | 11% |
| 24 | 8% |
| 25 | 5% |
| 26 | 5% |
| 27 | 5% |
| 28 | 5% |
| 29 | 5% |
| 30 | 5% |

Skill values are rounded down and clamped to levels 1-30. Missing skill,
threshold, or live-condition data fails open and leaves vanilla sharpening
untouched.

## Configuration

Sharpening Overhaul always works from defaults in `SO_Config.lua`. Optional
integrations add a graphical menu and persistence without becoming gameplay
requirements.

### General

- **Enable**: enables the condition gate. When disabled, installed wrappers
  delegate directly to vanilla behavior.
- **Randomize Failure Messages**: chooses among three localized lines for the
  current Craftsmanship band while preventing immediate repetition.

### Repair Difficulty

- **Overall Difficulty** ranges from -20 to +20 percentage points. Positive
  values require a healthier weapon; negative values allow more damaged
  weapons.
- **Craftsmanship Influence** ranges from 50% to 150%. The default 100% uses
  the authored curve. Lower values compress the curve toward a 50% condition
  requirement; higher values make beginners less capable and masters more
  capable.

The effective minimum is:

```text
shaped = 50 + (authored minimum - 50) * Craftsmanship Influence
effective = clamp(shaped + Overall Difficulty, 0, 100)
```

### Debug

Detailed hook, condition, settings, message, and UI diagnostics are disabled
by default. Initialization and critical errors are always logged.

## Optional integrations

- KCDUtils with LuaDB provides persistent global settings.
- Mod Configuration Menu provides the in-game controls.
- KCSE may be required by the installed Mod Configuration Menu version.

Capability detection produces the following behavior:

| Available integration | Behavior |
|---|---|
| None | Lua defaults; full gameplay functionality |
| ModMenu only | In-game settings for the current session |
| KCDUtils/LuaDB only | Persisted settings without a graphical menu |
| Full stack | In-game settings with persistence |

LuaUtils is an optional native condition adapter. When its read API is
available, the mod evaluates the selected weapon before native sharpening
starts and rejects an unsuitable weapon directly from the item-selection
screen. Without LuaUtils, the existing `Sharpening.GetTotalQuality()` check
runs immediately after `Sharpening.Start`, preserving standalone behavior.

Settings use the KCDUtils LuaDB namespace `sharpeningoverhaul` and global key
`settings:v1`. Writes are read back and verified. Invalid or missing fields
fall back independently to their Lua defaults. Slider changes apply
immediately and use a short delayed save to avoid repeated LuaDB writes while
dragging. The ModMenu reset action restores the authored Lua defaults.

## Rejection messages

Failure lines are grouped by evaluated Craftsmanship:

- Beginner: levels 1-4
- Novice: levels 5-9
- Apprentice: levels 10-14
- Journeyman: levels 15-19
- Master: levels 20-30

Each band contains three localized messages.
