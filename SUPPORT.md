# Void Wanderers — Supporting Modules

A module supports Void Wanderers in three ways, and needs none of them:

- **Nothing at all.** A module marked `IsFaction` is a faction already. Its roster is what it sells, priced and typed from its presets, with Base's tools added.
- **INI on its own objects.** Groups and custom values list its presets in Void Wanderers' shops. Areas on its scenes give their mission points.
- **One index file.** It declares factions, any number of them, and data for any module's presets. It also lists any scripts to run, for encounters and the like.

All of this does nothing when Void Wanderers is absent. Void Wanderers reads it each time it starts, and never writes anything onto a preset or a scene.

## The index

A module's index is `<Module>.rte/Support/VoidWanderers/Index.lua`. It returns a table, and every part of the table is optional:

```lua
return {
	"MyMod.rte/Support/VoidWanderers/Encounters_Mine.lua",
	factions = {
		["My Faction"] = { modules = { "Base.rte", "MyMod.rte" } },
	},
	rosters = { ["Base.rte/Light Digger"] = false },
	blackMarket = { ["MyMod.rte/My Gun"] = { price = 400, type = "HEAVY" } },
};
```

- **Numbered entries** are files to run, in order, like `IncludeFile`. A file that returns a table supplies data as the index does.
- **Named entries** are data: `factions`, then the listings `rosters`, `bombs`, `blackMarket`, `quantum` and `artifacts`.
- **Void Wanderers' own support** for a module is `VoidWanderers.rte/Support/<Module>/Index.lua`, without the `.rte`. It is read only when the module has no index of its own, and only when the module is loaded. It ranks as supplied by `VoidWanderers.rte`.
- **Void Wanderers' own content** is listed by `VoidWanderers.rte/Support/VoidWanderers/Index.lua`. Both rules name that same file.

## Precedence

- Data supplied for the same thing is merged field by field. The earliest module in load order gives a field first.
- A preset's listing values come first from its owner's INI, then from supplied tables, then from old scripts, then from defaults.
- An entry naming a preset that isn't loaded is skipped. A faction is skipped when any of its modules isn't loaded. One index can therefore cover mods that may be absent.

## Factions

`factions` is keyed by faction id. A module can declare many factions, and an index can declare factions of other modules.

```lua
factions = {
	["UAC"] = {
		description = "Having had a drastic decrease in stock value...",
		modules = { "Base.rte", "UniTec.rte", "UniTec_UAC.rte" },
		nature = "ORGANIC",
		preferredBrainInventory = { "HEAVY", "RIFLE" },
		brain = { "Base.rte/Brain Robot", price = 500 },
		craft = { "UniTec.rte/UAC Drop Pod", price = 200 },
		actors = {
			{ "UniTec_UAC.rte/Doom", unlockData = 0, power = 4 },
			"UniTec_UAC.rte/Crash",
		},
		items = {
			{ "Base.rte/Light Digger", unlockData = 0 },
		},
	},
},
```

| Field | Meaning | Default |
|---|---|---|
| `modules` | the modules the faction needs; required | none |
| `name` | its display name | the id |
| `description` | its description | none |
| `playable` | whether a player or the AI can take it | `true` |
| `nature` | `ORGANIC`, `SYNTHETIC` or `NONE` | `SYNTHETIC`; for a derived roster, `ORGANIC` if its cheapest infantry has a flesh head |
| `brain`, `craft` | a unit, as `"Module.rte/Preset"` or `{ "Module.rte/Preset", price = 500 }` | `Base.rte/Brain Robot` and `Base.rte/Dropship MK1`, at 500; for a derived roster, a buyable actor of the group `Brains` |
| `brainHuntRatio` | the percentage of troops sent hunting the player's brain | Void Wanderers' default |
| `preferredBrainInventory` | weapon types the brain is given | `{ "DIGGER", "RIFLE" }` |
| `actors`, `items` | the roster | derived, see below |
| `groups` | for a derived roster, the groups its presets must be in | any |

- **A roster entry** is a preset, alone or first in a table of the values that differ from its defaults. Those values are `price`, `description`, `unlockData`, `type`, `power` and, for actors, `offset`. Their defaults are the listings' defaults below.
- **A derived roster** belongs to a faction that lists neither `actors` nor `items`. It holds Base's tools and everything buyable in its other modules, or only the presets in its `groups`.
- **A module's own faction.** A module marked `IsFaction` is given a faction of its friendly name, with a derived roster, unless some declared faction already lists the module among its modules. That covers `factions` in an index, and the required modules of an old faction file.
- **Adjusting a faction.** A record without `modules` doesn't make a faction. It adds its fields to another record of that id, such as a module's own faction. It doesn't change a faction from an old faction file:

  ```lua
  factions = { ["Miranda Zone Reavers"] = { nature = "ORGANIC", brainHuntRatio = 60 } },
  ```

- **Old faction files.** A record replaces a faction of the same id from an old faction file.

## Listings

Void Wanderers lists presets in five places: faction rosters, bombs, the black market, quantum items and artifacts.

### INI, on your own presets

A yes-or-no fact is a group and a value is a custom value. Each listing's values are named `Void Wanderers`, then the listing's prefix, then the field.

| Listing | Listed by | Prefix | Values |
|---|---|---|---|
| Faction rosters | `Void Wanderers Factions` | none | `Price`, `Description`, `Unlock Data`, `Type`, `Power` |
| Bombs | group `Void Wanderers Bomb` | `Bomb ` | `Price`, `Description`, `Unlock Data`, `Factions` |
| Black market | group `Void Wanderers Black Market` | `Black Market ` | `Price`, `Description`, `Type` |
| Quantum items | group `Void Wanderers Quantum` | `Quantum ` | `Price` |
| Artifacts | group `Void Wanderers Artifact` | `Artifact ` | `Price`, `Description` |

- **Value types:**
  - `Price`, `Unlock Data` and `Power` are `NumberValue`s.
  - `Description` and `Type` are `StringValue`s.
  - `Factions` is a `StringValue` of faction names separated by commas.
- **`Type`** is a key of `WeaponTypes` for items (`PISTOL`, `RIFLE`, `SHOTGUN`, `SNIPER`, `HEAVY`, `SHIELD`, `DIGGER`, `GRENADE`, `TOOL`) or a key of `ActorTypes` for actors (`LIGHT`, `HEAVY`, `ARMOR`, `TURRET`).
- **Faction rosters:** these values correct a preset wherever a faction's roster has it. `Void Wanderers Factions` adds the preset to other factions' rosters.
- **Bombs:** a bomb's `Factions` are the factions that sell it. A faction sells it once the player's reputation with that faction reaches the bomb's unlock data. A bomb with no factions is sold by anyone.
- **Unlisting:** the group `Void Wanderers Unlisted` keeps a preset out of every listing except those whose group it is also in.

```ini
AddDevice = HeldDevice
	PresetName = Prosthetic Arm
	GoldValue = 25
	AddToGroup = Void Wanderers Black Market
	AddCustomValue = NumberValue
		Void Wanderers Black Market Price = 250
	AddToGroup = Void Wanderers Quantum
	AddCustomValue = NumberValue
		Void Wanderers Quantum Price = 70
```

### Lua, for anyone's presets

An index's listings are keyed by module and preset name:

```lua
rosters = {
	["MyMod.rte/My Rifle"] = { factions = { "Coalition" }, unlockData = 900, type = "RIFLE", power = 4 },
	["Base.rte/Light Digger"] = false,
},
bombs = { ["MyMod.rte/My Bomb"] = { price = 60, description = "...", unlockData = 500, factions = { "Coalition" } } },
blackMarket = { ["MyMod.rte/My Gun"] = { price = 400, type = "HEAVY" } },
quantum = { ["Base.rte/Medikit"] = { price = 20 } },
artifacts = { ["MyMod.rte/My Relic"] = true },
```

- **Fields:** they are the INI values in lower camel case (`price`, `description`, `unlockData`, `type`, `power`, `factions`). An actor's roster entry can also give an `offset`, which is a `Vector`.
- **`true` and `false`:** `true` lists a preset with its defaults. `false` unlists it.
- **Rosters:** a roster entry lists a preset only in the factions it names. Without `factions`, it corrects values wherever the preset is already listed.

### Defaults

| Field | Default |
|---|---|
| `price` | the preset's gold value |
| `description` | the preset's description |
| `type` | decided by the preset's groups |
| `unlockData` (rosters) | the price times 18 for items, times 14 for actors |
| `unlockData` (bombs) | 0 |
| `power` | the unlock data plus 1, over 250 for items and 400 for actors, rounded up |

## Scenes

A scene's mission points are areas on the scene itself. Each is named `Void Wanderers`, then the mission, its set and the point type: `Void Wanderers Assassinate 2 Commander`. A point is the center of its box, and the boxes are in the order of the points. A point type made of boxes, such as `Base`, uses the boxes themselves.

```ini
AddScene = Scene
	PresetName = My Scene
	AddArea = Area
		AddBox = Box
			Corner = Vector
				X = 1656
				Y = 1632
			Width = 24
			Height = 24
		Name = Void Wanderers Assassinate 2 Commander
```

Void Wanderers' scene editor places these points on any scene. It saves them to `VoidWanderers.rte/Support/<Module>/Scenes/<Scene>.ini`, ready to paste into the scene's definition. A scene's own areas come first, then those of that file.

## Old scripts

Scripts that write to `CF` still run: faction files, encounters, locations, and the parallel arrays of the listings above. An index lists them among its files. A module's `FactionFiles/<Module>.lua` still runs when the module has no index of its own.
