# Sharpening Overhaul

Sharpening Overhaul adds Craftsmanship-based lower and upper condition limits
to the Kingdom Come: Deliverance II sharpening minigame.

LuaUtils exposes the selected weapon's displayed condition before sharpening
starts. A weapon below Henry's lower limit is rejected without playing the
minigame animation. A weapon already at or above his upper limit is rejected
with separate feedback.

During accepted sharpening, the mod reads `Sharpening.GetTotalQuality()`.
Testing shows that this is the live displayed condition regardless of quality
tier. At Henry's upper limit, LuaUtils invokes the same native exit route as
ESC/back; KCD2 then commits the result and releases the grindstone normally.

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
- `SO_Minigame.lua` adapts LuaUtils' native minigame-exit API.
- `SO_Selection.lua` owns rejection messages.
- `SO_Session.lua` owns the active upper-limit poller and exit lifecycle.
- `SO_Hooks.lua` installs and migrates the engine wrappers.

The initializer is the sole owner of loading the bootstrap. Hook metadata,
runtime settings, and ModMenu listener closures survive script reloads to
avoid stacked wrappers, lost session settings, or duplicate callbacks.

## Craftsmanship progression

The authored minimum-condition curve is:

| Craftsmanship | Minimum condition |
|---:|---:|
| 1 | 50% |
| 2 | 49% |
| 3 | 48% |
| 4 | 47% |
| 5 | 46% |
| 6 | 45% |
| 7 | 44% |
| 8 | 43% |
| 9 | 42% |
| 10 | 41% |
| 11 | 40% |
| 12 | 39% |
| 13 | 38% |
| 14 | 37% |
| 15 | 36% |
| 16 | 34% |
| 17 | 33% |
| 18 | 32% |
| 19 | 31% |
| 20 | 30% |
| 21 | 29% |
| 22 | 28% |
| 23 | 27% |
| 24 | 26% |
| 25 | 25% |
| 26 | 24% |
| 27 | 23% |
| 28 | 22% |
| 29 | 21% |
| 30 | 20% |

The authored maximum-condition curve is:

| Craftsmanship | Maximum condition |
|---:|---:|
| 1-2 | 76% |
| 3-4 | 77% |
| 5-6 | 78% |
| 7-8 | 79% |
| 9-10 | 80% |
| 11 | 81% |
| 12 | 82% |
| 13 | 83% |
| 14 | 84% |
| 15 | 85% |
| 16 | 86% |
| 17 | 87% |
| 18 | 88% |
| 19 | 89% |
| 20 | 90% |
| 21 | 92% |
| 22 | 94% |
| 23 | 96% |
| 24 | 98% |
| 25-30 | 100% |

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

### Lower Sharpening Limit

- **Enable Lower Limit** independently enables damaged-weapon rejection.
- **Minimum Condition Offset** shifts the lower curve by -20 to +20
  percentage points.
- **Lower Skill Influence** ranges from 50% to 150% and scales the authored
  lower curve around a 50% condition pivot.

### Upper Sharpening Limit

- **Enable Upper Limit** independently enables maximum-condition enforcement.
- **Maximum Condition Offset** shifts the upper curve by -20 to +20
  percentage points. Positive values make sharpening easier.
- **Upper Skill Influence** ranges from 50% to 150%. Lower values move
  non-master caps toward 100%; higher values make them more restrictive.

With both limits enabled, the final maximum remains at least one percentage
point above the final minimum wherever possible.

The effective minimum is:

```text
shaped = 50 + (authored minimum - 50) * Craftsmanship Influence
effective minimum = clamp(shaped + Minimum Condition Offset, 0, 100)

shaped maximum = 100 - (100 - authored maximum) * Upper Skill Influence
effective maximum = clamp(shaped maximum + Maximum Condition Offset, 0, 100)
```

### Debug

Detailed hook, condition, settings, message, and UI diagnostics are disabled
by default. Initialization and critical errors are always logged.

## Dependencies and optional integrations

- KCSE and LuaUtils provide the intended pre-start condition checks and native
  upper-limit exit.

- KCDUtils with LuaDB provides persistent global settings.
- Mod Configuration Menu provides the in-game controls.

Capability detection produces the following behavior:

| Available integration | Behavior |
|---|---|
| KCSE + LuaUtils | Full gameplay using Lua defaults |
| KCSE + LuaUtils + ModMenu | Full gameplay with session controls |
| KCSE + LuaUtils + KCDUtils/LuaDB | Full gameplay with persisted settings |
| Full stack | Full gameplay, in-game controls, and persistence |
| No native dependencies | Lower-limit fallback after native start; upper limit unavailable |

The dependency-free fallback is retained deliberately: it fails open instead
of breaking grindstones. It is not the intended full experience.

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
