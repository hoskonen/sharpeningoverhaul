# Sharpening Overhaul

Early research project for Kingdom Come: Deliverance II.

## Runtime architecture

The Lua runtime is split by responsibility:

- `SharpeningOverhaul.lua` bootstraps modules and handles gameplay startup.
- `SO_Config.lua` owns versioned thresholds, menu-ready adjustments, and
  localization keys.
- `SO_UI.lua` owns logging and player-facing messages.
- `SO_Condition.lua` reads Craftsmanship and live sharpening condition.
- `SO_Selection.lua` owns rejection policy and feedback.
- `SO_Hooks.lua` installs and migrates the engine wrappers.

The current boilerplate registers a listener for the game's
`System/OnGameplayStarted` event. On gameplay start it installs observational
wrappers around the vanilla `Grindstone.OnUsed` and
`Grindstone.OnInventoryItemUsed` callbacks, plus the `Sharpening` ScriptBind.

```text
[SharpeningOverhaul] initialized on OnGameplayStarted
[SharpeningOverhaul] Sharpening Start, Stop, and GetTotalQuality hooks installed
[SharpeningOverhaul] Grindstone OnUsed and OnInventoryItemUsed hooks installed
[SharpeningOverhaul] weapon selection opened playerId=... grindstoneId=...
[SharpeningOverhaul] weapon selected playerId=... grindstoneId=... itemId=...
[SharpeningOverhaul] Sharpening.Start called playerId=... grindstoneId=... itemId=...
[SharpeningOverhaul] quality poller started ... craftsmanship=...
[SharpeningOverhaul] totalQuality=0.500000 sample=poll itemId=...
[SharpeningOverhaul] selected item resolved itemId=... itemType=...
[SharpeningOverhaul] itemHealth=... itemMaxHealth=... normalized=... sample=poll itemId=...
[SharpeningOverhaul] quality poller stopped reason=...
```

## Research direction

`OnUsed` lets us observe the opening of the weapon-selection screen.
`OnInventoryItemUsed` gives us the selected weapon immediately before vanilla
calls `Sharpening.Start`. The diagnostic poller samples
`Sharpening.GetTotalQuality()` every 250 milliseconds but logs only changes.
The normalized value is kept separate from the item's Quality I/II/III tier.
If the no-argument quality call returns no number, it retries with the player
ID described by the ScriptBind documentation.

The selected WUID is also resolved with `ItemManager.GetItem`. The poller calls
`Item:GetHealth()` and `Item:GetMaxHealth()`, logging the raw values and their
normalized ratio only when either value changes. Both instance-method and
bound zero-argument calling conventions are probed.

## Current selection gate

The gate reads the player's effective `craftsmanship` skill whenever a weapon
is selected. Levels below 1 use the level-1 threshold, levels above 20 use the
level-20 threshold, and fractional values are rounded down.

The authored minimum-condition curve starts at 75% for level 1, reaches 65% at
level 6, 50% at level 11, and ends at 20% for level 20. The complete curve is
stored in `SO_Config.lua`.

`minimumConditionOffsetPercent` is a global percentage-point adjustment. It is
zero by default and is intentionally separate from the authored curve so a
future mod-menu slider or preset can bind to it directly. The effective result
is clamped to 0-100%.

The current proven gate evaluates `Sharpening.GetTotalQuality()` immediately
after native `Sharpening.Start`. If the value is below the effective threshold,
the wrapper calls the captured native `Sharpening.Stop`, closes the item
selection UI, and shows the localized rejection message. Missing skill,
threshold, or live-condition data fails open and leaves vanilla sharpening
untouched.

Persistent item health and sharpening total quality are known to be distinct
systems. Mapping the authored condition curve to a more direct persistent
health signal remains a separate research task.

### Rejection messages

Failed repairs choose one of three localized messages for the evaluated
Craftsmanship band: beginner 1-4, novice 5-9, apprentice 10-14, journeyman
15-19, or master 20. Consecutive failures in the same band do not repeat the
same message. `randomizeRejectionMessages` is enabled by default and is kept
as a direct configuration value for a future mod-menu toggle.
