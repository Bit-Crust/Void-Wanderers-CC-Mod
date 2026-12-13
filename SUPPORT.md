# Void Wanderers — Supporting Modules

Void Wanderers lists presets in five places: faction rosters, bombs, the black market, quantum items and artifacts. A module can list its own presets from INI, and give data for any module's presets from Lua. Both do nothing when Void Wanderers is absent. Void Wanderers reads them each time it starts and never writes anything onto a preset.

## Precedence

- A preset's values come from its owner's INI first, then from the earliest module in load order that supplies a table, then from the old scripts, then from defaults.
- Whether a preset is listed is decided the same way: the first source with an opinion wins.
- An entry naming a preset that isn't loaded is skipped, and so is a faction that isn't loaded. One data file can therefore cover mods that may be absent.

## INI, on your own presets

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
- **Faction rosters:** a faction already lists its own items and actors, from its faction file or from guesses over its module. These values correct that listing wherever the preset appears. `Void Wanderers Factions` adds a preset to other factions' rosters.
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

## Lua, for anyone's presets

`Support/VoidWanderers.lua` is found in every loaded module. It returns a table. The table's numbered entries are scripts to run. Its named entries are listings, each keyed by module and preset name, and every part is optional:

```lua
return {
	"MyMod.rte/Support/Encounters_Mine.lua",
	rosters = {
		["MyMod.rte/My Rifle"] = { factions = { "Coalition" }, unlockData = 900, type = "RIFLE", power = 4 },
		["Base.rte/Light Digger"] = false,
	},
	bombs = { ["MyMod.rte/My Bomb"] = { price = 60, description = "...", unlockData = 500, factions = { "Coalition" } } },
	blackMarket = { ["MyMod.rte/My Gun"] = { price = 400, type = "HEAVY" } },
	quantum = { ["Base.rte/Medikit"] = { price = 20 } },
	artifacts = { ["MyMod.rte/My Relic"] = true },
};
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
| `power` | decided by the unlock data |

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

Void Wanderers' scene editor places these points on any scene. It saves them to `VoidWanderers.rte/Support/<Module>.rte/Scenes/<Scene>.ini`, ready to paste into the scene's definition. A scene's own areas come first, then those of that file.

## Old scripts

Scripts that write to `CF`, such as faction files, encounters, locations and the parallel arrays of the listings above, still run as before. Any script Void Wanderers runs that returns a table supplies data the same way `Support/VoidWanderers.lua` does.

Void Wanderers' own support for other modules is in `VoidWanderers.rte/Support/<Module>.rte/`. Its files run only when that module is loaded, and they rank as supplied by `VoidWanderers.rte`.
