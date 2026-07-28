# Sharpening Overhaul

Early research project for Kingdom Come: Deliverance II.

## Runtime architecture

The Lua runtime is split by responsibility:

- `SharpeningOverhaul.lua` bootstraps modules and handles gameplay startup.
- `SO_Config.lua` owns versioned thresholds and localization keys.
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

## Current selection-gate experiment

The temporary research table gives craftsmanship level 6 a repairable window
of normalized item health `0.25` through `0.50`.

- Below `0.25`, selection is rejected as too damaged.
- At or above `0.50`, selection is rejected because the player cannot improve
  it further.
- Between those values, vanilla sharpening is allowed to start.

Rejected selections probe `Minigame.CloseInventory()` and show a temporary
English HUD message. The proven close mechanism is returning `false` from
`Grindstone.OnInventoryItemUsed`; the mod also attempts the XML-exposed
`ItemSelection.Close(true)` function through `UIAction.CallFunction`.

`ItemManager.GetItem` exposes persistent weapon condition directly as the
normalized `item.health` field. It does not expose `GetHealth`, `GetMaxHealth`,
or a maximum-health field, so the normalized maximum is treated as `1.0`.
Missing condition data fails open and is logged.

`Sharpening.GetTotalQuality()` remains observational. Tests showed item health
changing from about `0.235` to `0.246` while total quality changed from about
`0.712` to `0.759`, proving these values are not directly interchangeable.
Mapping total quality to weapon quality tiers and condition is future research.

The poller captures the player's `craftsmanship` skill at startup. It stops when
the wrapped `Sharpening.Stop` returns, when an occupied grindstone becomes
unoccupied, or after a two-minute safety timeout. These stop paths are
diagnostic hypotheses to validate in the game. No sharpening behavior is
changed by the current version.
