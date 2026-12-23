# Void Wanderers — Supporting Modules

A module supports Void Wanderers in three ways, and needs none of them:

- **Nothing at all.** A module marked `IsFaction` is a faction already. Its roster is what it sells, priced and typed from its presets, with Base's tools added.
- **INI on its own objects.** Groups and custom values list its presets in Void Wanderers' shops. Areas on its scenes can give their mission points.
- **One index file.** It declares factions, any number of them, and data for any module's presets. It also declares places, vessels, missions, encounters, pirate bands and music.

All of this does nothing when Void Wanderers is absent. Void Wanderers reads it each time it starts, and never writes anything onto a preset or a scene.

## The index

A module's index is `<Module>.rte/Support/VoidWanderers/Index.lua`. It returns a table, and every part of the table is optional:

```lua
return {
	"MyMod.rte/Support/VoidWanderers/Planets.lua",
	factions = {
		["My Faction"] = { modules = { "Base.rte", "MyMod.rte" } },
	},
	rosters = { ["Base.rte/Light Digger"] = false },
	blackMarket = { ["MyMod.rte/My Gun"] = { price = 400, type = "HEAVY" } },
};
```

- **Numbered entries** are files to run, in order, like `IncludeFile`. A file that returns a table supplies data as the index does.
- **An index or a file it lists can also define objects**, as described below.
- **Named entries** are data: `factions`; the listings `rosters`, `bombs`, `blackMarket`, `quantum` and `artifacts`; and `planets`, `locationKinds`, `locations`, `vessels`, `pointGroups`, `missions`, `encounters`, `pirateBands` and `music`.
- **Void Wanderers' own support** for a module is `VoidWanderers.rte/Support/<Module>/Index.lua`, without the `.rte`. It is read only when the module has no index of its own, and only when the module is loaded. It ranks as supplied by `VoidWanderers.rte`.
- **Void Wanderers' own content** is listed by `VoidWanderers.rte/Support/VoidWanderers/Index.lua`. Both rules name that same file.

## Precedence

- Data supplied for the same thing is merged field by field. The earliest module in load order gives a field first.
- A table's entries are taken in the order of their ids, since Lua doesn't keep the order of a table's keys.
- A preset's listing values come first from its owner's INI, then from supplied tables, then from old scripts, then from defaults.
- An entry naming a preset that isn't loaded is skipped. A faction is skipped when any of its modules isn't loaded. One index can therefore cover mods that may be absent.

## Definitions

A faction and what it sells are two things. A `Faction` is defined once, by the module it belongs to. A `Catalog` offers actors and devices on a faction's behalf, and any module can define any number of them for any faction. So a module that expands a faction never touches it: it defines a catalog.

A support file defines an object by calling its class with a list of properties, each a name and a value. A value can be another object, or anything of the game's own, such as a `Vector`:

```lua
Faction {
	{ "PresetName", "My Faction" },
	{ "Description", "..." },
	{ "Brain", "MyMod.rte/My Brain" },
};

Catalog {
	{ "PresetName", "My Arms" },
	{ "Faction", "MyMod.rte/My Faction" },
	{ "AddOffer", Offer {
		{ "Device", "MyMod.rte/My Rifle" },
		{ "Price", 60 },
		{ "MinReputation", 900 },
	} },
};

IncludeFile("MyMod.rte/Support/VoidWanderers/Music.lua");
```

An index can hold definitions, and so can any file it includes. `Faction`, `Catalog`, `Offer` and `IncludeFile` exist only in those files. `IncludeFile` runs a file where it stands, so an index needn't return a list of files. Only factions and catalogs are defined this way so far. Everything else is still supplied by the tables described below, returned from an index or an included file.

| Object | Properties |
|---|---|
| `Faction` | `PresetName`; `Description`; `Playable`; `Nature`; `Brain` and `Craft`, each the name of an actor; `BrainHuntRatio`; `AddPreferredBrainWeapon` |
| `Catalog` | `PresetName`; `Faction`, the name of the faction it supplies; `AddOffer` |
| `Offer` | either `Actor` or `Device`, the name of what is offered; `Price`; `Description`; `MinReputation`, which the tables below call `unlockData`; `Type`; `Power`; for actors, `Offset`, a `Vector` |

Their meanings and defaults are those of the fields of the same name under Factions, below.

- **A definition belongs to the module it supports.** Void Wanderers' own support for `Dummy.rte` defines `Dummy.rte/Dummy`.
- **A later definition replaces an earlier one** of the same class and name in the same module, whole. Nothing is merged. Factions of the same name in different modules are different factions.
- **Names are looked up once every module has been read**, so load order doesn't matter to them. Without a module, a name is looked for in the definition's own module and then in the others in load order.
- **What isn't loaded is no error.** An offer from a module that isn't loaded is left out, and so is a catalog for a faction that doesn't exist. A name that is missing from a module that is loaded is an error.
- **A mistake leaves out the object it is in**, and is reported with its file and line.
- **A faction is supplied by its own module's catalogs first**, then by others in load order. If it already offers something, a later offer of it is passed over. A catalog can't remove or change what others offer.
- **A faction with no catalog of its own module's** has a derived roster, to which other modules' catalogs add.
- **A module marked `IsFaction`** gets no faction by default if it defines a faction or a catalog.
- **`rosters` and INI values** can add a preset to a defined faction, but they don't change or unlist what its catalogs offer.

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
| `preEquipped` | whether its actors come armed, so the AI picks them by their `equipment` rather than arming them | `false` |

- **A roster entry** is a preset, alone or first in a table of the values that differ from its defaults. Those values are `price`, `description`, `unlockData`, `type`, `power` and, for actors, `offset`. Their defaults are the listings' defaults below.
- **A pre-equipped actor** can also give `equipment`, the weapon type it counts as; `itemsToRemove`, the preset names of what it carries that is taken away once it's deployed; and `discardableItems`, those of what isn't kept when it's stored.
- **A derived roster** belongs to a faction that lists neither `actors` nor `items`. It holds Base's tools and everything buyable in its other modules, or only the presets in its `groups`.
- **A module's own faction.** A module marked `IsFaction` is given a faction of its friendly name, with a derived roster, unless some declared faction already lists the module among its modules. That covers `factions` in an index, and the required modules of an old faction file.
- **Adjusting a faction.** A record without `modules` doesn't make a faction. It adds its fields to another record of that id, such as a module's own faction or one from an old faction file:

  ```lua
  factions = { ["Miranda Zone Reavers"] = { nature = "ORGANIC", brainHuntRatio = 60 } },
  ```

- **Old faction files.** A record with `modules` replaces a faction of the same id from an old faction file.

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
- **`factions` gathers.** Where every other field is given by the first supplier to give it, `factions` takes the names every supplier gives, so each faction's support can add it to a bomb or a roster on its own.
- **Artifacts by default:** a module not marked `IsFaction` gives artifacts of its buyable actors and devices, and of whatever is in the group `Artifact`. Those in the group `Payloads` are bombs instead, sold by anyone at an unlock data of ten times their price.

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

A scene's mission points are areas, kept in a file of their own: `VoidWanderers.rte/Support/<Module>/Scenes/<Scene>.ini`. Void Wanderers' scene editor reads and writes that file, and all of Void Wanderers' own support is kept this way. Each area is named `Void Wanderers`, then the point group, its set and the point type: `Void Wanderers Garrison 2 Commander`. A point is the center of its box, and the boxes are in the order of the points. A scene can have any number of points of a type, unless it is `single`. A point type made of boxes, such as `Base`, uses the boxes themselves.

```ini
	AddArea = Area
		AddBox = Box
			Corner = Vector
				X = 1656
				Y = 1632
			Width = 24
			Height = 24
		Name = Void Wanderers Garrison 2 Commander
```

| Group | Its points | Required by |
|---|---|---|
| `Deployment` | the `Beam Target`, the box the player's units are beamed down into and are beamed back up from around, where crates go, and where ambient enemies appear and land | every mission, for `Beam Target`; Destroy, Skirmish, Stragglers and Infestation also need `Ambient Enemy`, and Skirmish `Enemy LZ` |
| `Garrison` | the units defending the place, their `Commander`, the `Base` boxes they defend, and where their enemies or reinforcements land | Assault, Assassinate, Defend, Dropships, Evacuate, Boarding |
| `Mining` | miners, their sentries and their landing zones | Mine, Dropships |
| `Devices` | where the objects to be destroyed are placed | Zombies, Destroy |
| `Squad` | a commander and its troopers | Squad |
| `Firefight` | two fighting teams and their waypoints | Standoff |
| `Vessel` | a vessel's `Interior`, its `Space Deck` outside where nobody suffocates, its `Left Gates` and `Right Gates`, and where a holorecord may be found | the kinds `Vessel` and `Abandoned Vessel`, for `Interior`; Stragglers, Infestation and Standoff also need `Explore` |
| `Systems` | what makes a vessel work: its control panels, engines and inputs, the `Beam Box` its crew leaves from and returns to, where its brains appear, and where stored clones come out | the kind `Vessel`; Infestation also needs `Clones Deploy` |

A scene can have any number of sets of a group, one for each distinct base, vessel or other such place, or for another layout of the same one. A mission picks one at random from the sets that have every point type it requires.

Void Wanderers' scene editor places these points on any scene. It shows only the groups that the location's kind and chosen missions require, and keeps any other points the scene has. A saved file is used the next time the scene is read.

A module that ships its own points can instead have the same areas in its scene's definition, where the file's contents can be pasted whole. A scene's own areas come before those of the same name in its file, so each later change from the editor has to be pasted again.

The order of an `ordered` point type's points matters, and only they are numbered in the editor. The first `Commander` is the head of command, and stands at the first point. There is an enemy commander for each player, on the points in order and again from the first if they run out. If the points are also a `path`, such as `Waypoint 1`, they are gone along in that order, and the editor draws arrows from each to the next.

Scene files made before 12/2026 name points by mission, such as `Enemy 1 Rifle`, and run words together, such as `PlayerLZ`. `tools/convert_scene_points.py` renames them. Their `Player LZ` and `Player Unit` points are read as one `Beam Target` spanning them all.

## Places

`planets` are keyed by id. A ship flies between the locations of the planet it orbits. A vessel is on no planet, and is found only by an encounter.

**A location is a scene.** Its id is the scene's preset name, or `Module.rte/Scene` if an earlier module has a scene of that name. Void Wanderers' scene editor makes any scene a location. It saves it to `VoidWanderers.rte/Support/<Module>/Scenes/<Scene>.lua`, beside the scene's points:

```lua
return {
	kind = "Site",
	planet = "Miranda",
	position = Vector(10, -15),
	security = 35,
	missions = { "Assault", "Assassinate", "Dropships", "Mine", "Skirmish" },
};
```

An index can declare locations too, under `locations`, by the same ids. If a scene has its own file, that file replaces the index's entry for it. A place without a scene, such as a trading pier, can only be declared in an index, and no team can be deployed there.

```lua
planets = {
	["Miranda"] = { glow = "VoidWanderers.rte/GUIs/Planets/Miranda.png", position = Vector(-43, 10) },
},
locations = {
	["Grasslands Garrison"] = {
		kind = "Site",
		planet = "Miranda",
		position = Vector(10, -15),
		security = 35,
		missions = { "Assault", "Assassinate", "Dropships", "Mine", "Skirmish" },
	},
},
```

| Field | Meaning | Default |
|---|---|---|
| `name` | the planet's or location's display name | the id |
| `position` | its place on the planet's map | `Vector()` |
| `glow` | a planet's map image | none |
| `scale` | a factor on the distances shown in a planet's orbit, for small bodies such as stations | `1` |
| `kind` | what a location is, one of `locationKinds` | `"Site"` |
| `planet` | the planet a location is on; a vessel has none | none |
| `description` | a location's description | none |
| `security` | how contested a location is to begin with, from 0 to 100, which sets how hard its missions are. A vessel has none: the encounter that leads to it decides | `0` |
| `missions` | the missions that can happen there, all of them for its kind; the scene should have the points each one requires | none |
| `playable` | whether a team can be deployed there | `true` |
| `bombable` | whether a team there can call in bombs; never, for a vessel | `true` |
| `class` | a vessel's class: `"scout"`, `"corvette"`, `"frigate"`, `"destroyer"`, `"cruiser"` or `"battleship"` | `"scout"`, with an error |
| `sceneScript` | a script run alongside any mission there | its kind's |

A planet several modules need can be declared by each of them. The first declaration gives each field.

### When a team can deploy

Some missions are contracts, offered on the ship's mission board. The others happen without one.

- **A site** with a mission without a contract is open at any time. One with only contracts is listed and open only while a contract is offered there.
- **A vessel** is found only by an encounter, so it has no contracts.

At a site, the mission without a contract is `Skirmish`. Leave it out of `missions` to make a location that is only for contracts. When a location has several missions without a contract, one is picked at random.

### Kinds of location

`locationKinds` is keyed by id. Every mission is for one kind of location, so the kind decides which missions a location can have, and they decide which points its scene needs.

| Kind | What it is | Its missions |
|---|---|---|
| `Site` | anywhere on the ground or in a station that a team fights over | every contract, and `Skirmish` |
| `Abandoned Vessel` | a wreck, which the abandoned vessel encounter leads to | `Stragglers`, `Infestation`, `Standoff` |
| `Vessel` | a faction's ship, boarded after it ambushes the player's | `Boarding` |
| `Trade Star`, `Black Market`, `Shipyard` | stations, which have no scene | none |

```lua
locationKinds = {
	["Abandoned Vessel"] = {
		adrift = true,
		classed = true,
		requires = { Garrison = { "Base" } },
		sceneScript = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua",
	},
},
```

| Field | Meaning | Default |
|---|---|---|
| `name` | its display name | the id |
| `adrift` | whether its locations are on no planet, and so can't be flown to or bombed | `false` |
| `classed` | whether its locations have a `class` | `false` |
| `requires` | the point groups every location of the kind needs, as a mission's `requires` | none |
| `sceneScript` | a script run alongside any mission at its locations | none |

- **A vessel's class** is its size. There is a class for each difficulty of an ambush, and the ship to board afterwards is of the smallest class that is up to it, or else of the largest there is.
- **A vessel's `Interior`** is also where boarders appear, at any spot free of terrain and of other objects. In a wreck, so do skeletons, smoke and explosions.
- **A vessel with no missions** is never boarded. That suits one only the player can own, such as the Mule.

## Vessels

`vessels` is keyed by id. Each upgradeable value is a range from where a new vessel starts to the most it can be upgraded to.

```lua
vessels = {
	["Mule"] = {
		scene = "Vessel Mule",
		price = 10000,
		clonesCapacity = { start = 0, max = 0 },
		storageCapacity = { start = 60, max = 120 },
		lifeSupport = { start = 4, max = 8 },
		communication = { start = 4, max = 6 },
		speed = { start = 30, max = 50 },
		turrets = { start = 0, max = 2 },
		turretStorage = { start = 0, max = 8 },
		bombBays = { start = 0, max = 1 },
		bombStorage = { start = 0, max = 20 },
	},
},
```

A vessel's `scene` is designed in the scene editor, as a location of the kind `Vessel`. Its points are the groups `Vessel` and `Systems`.

A vessel's `name` is its id by default, and any range left out is `{ start = 0, max = 0 }`.

## Missions

`missions` is keyed by id. A mission takes place at points from the point groups it requires, which a scene supplies as areas.

```lua
missions = {
	["Assassinate"] = {
		script = "VoidWanderers.rte/Support/VoidWanderers/Missions/Assassinate.lua",
		briefing = "Locate and assassinate enemy commander.",
		goldRewardPerDifficulty = 600,
		reputationRewardPerDifficulty = 70,
		requires = { Deployment = { "Beam Target" }, Garrison = { "Commander" } },
	},
},
```

| Field | Meaning | Default |
|---|---|---|
| `name` | its display name | the id |
| `script` | the mission's script; required | none |
| `locationKind` | the kind of location it is for | `"Site"` |
| `contract` | whether it is offered on the mission board; if `false`, it happens when a team deploys without a contract | `true` |
| `minReputation` | the reputation a contractor needs to offer it | `0` |
| `briefing` | its briefing | none |
| `goldRewardPerDifficulty`, `reputationRewardPerDifficulty` | its rewards | `0` |
| `requires` | the point groups it uses, each with the point types a set must have to be picked. `{}` accepts any set of the group | none |

The mission's script finds the sets picked in `self.pointSets`, which maps each group to its set's number. A mission requiring a group or point type that isn't declared is skipped with an error.

### Point groups

`pointGroups` is keyed by id. A mission can require the groups Void Wanderers declares, or ones of its own.

```lua
pointGroups = {
	["Mining"] = {
		pointTypes = {
			{ name = "Miner", type = "Vector" },
			{ name = "Miner Sentry", type = "Vector" },
			{ name = "Miner LZ", type = "Vector" },
		},
	},
},
```

| Field | Meaning | Default |
|---|---|---|
| `pointTypes` | its point types: a `name`, a `type` of `"Vector"` or `"Box"`, and whether there is only a `single` one of it or they are `ordered`, and if so whether they are a `path` | none |

## Encounters

`encounters` is keyed by id, and names each encounter's script. While the ship flies, an encounter may happen when its script's `isEligible` gives `true`, or always when the script has none. The ship gets no closer to its destination until the encounter sets `self.encounterConcluded`.

```lua
encounters = {
	["REAVERS"] = { script = "MirandaZoneReavers.rte/Support/VoidWanderers/Encounters/Reavers.lua" },
},
```

```lua
local encounter = {};

function encounter.isEligible(activity)
	return activity.GS["Planet"] ~= "TradeStar";
end

function encounter:create(activity)
	activity.vessel.flightDisabled = true;
	activity.panels.ship:Transmit(self, "They are hailing us.", { "Answer.", "Ignore them." });
	activity.panels.ship:CallToBridge();
end

function encounter:update(activity)
	if self.transmission.chosen == 2 then
		self.encounterConcluded = true;
	end
end

return encounter;
```

- **`Transmit`** shows a message on the bridge with any answers to choose from. The number of the one chosen is in `self.transmission.chosen`, which is `0` until then, and the last is chosen if the crew takes too long.
- **`activity.vessel`** is the ship. An encounter can set its `flightDisabled` and `throttle`, and turn off its `lifeSupportEnabled`, `beamEnabled`, `itemStorageEnabled` and `cloneStorageEnabled`. `activity.vessel:deployTurrets(activity)` mans the turrets the crew has mounted, for a fight aboard. All of them are put back when the encounter concludes, and turrets that survived go back onto their mounts.

## Pirate bands

`pirateBands` is keyed by the band's organization, and Void Wanderers' pirates encounter picks one at random.

```lua
pirateBands = {
	["The Free Galactic Brotherhood"] = {
		captain = "Apone",
		ship = "Sulako",
		fee = 400,
		actors = { "Ronin.rte/Raider", "Coalition.rte/Soldier Light" },
		items = { "Coalition.rte/Assault Rifle", "Coalition.rte/Auto Shotgun" },
		thrown = { "Coalition.rte/Timed Explosive" },
		units = 12,
		burst = 3,
		interval = 14,
		messages = { bribe = "Pleasure doing business." },
	},
},
```

- **`fee`** is what the band asks first, and how much its asking grows each time.
- **`units`, `burst` and `interval`** are how many troops it sends in all, how many at a time, and how many seconds apart.
- **`messages`** may give a `greeting`, and replies on a `bribe`, a `debt`, a refusal while `broke`, a `hostile` attack and the band's `defeat`. Void Wanderers says something of its own for any left out.
- A band whose actors aren't loaded is left out, and so are any of its presets that aren't loaded.

## Music

`music` lists tracks by keys of `MusicTypes`: `SHIP_CALM`, `SHIP_INTENSE`, `MISSION_CALM`, `MISSION_INTENSE`, `VICTORY`, `DEFEAT` and `COMMERCE`. Every supplier's tracks are played, and a track whose file doesn't exist is left out.

```lua
music = {
	MISSION_CALM = { "MyMod.rte/Music/Quiet.ogg" },
	MISSION_INTENSE = { "MyMod.rte/Music/Loud.ogg" },
},
```

## Old scripts

Scripts that write to `CF` still run: faction files, extensions, and anything an index lists. A module's `FactionFiles/<Module>.lua` still runs when the module has no index of its own.

- **What they write** is read as the data above, supplied after every module's own.
- **Scripts that read `CF`** while Void Wanderers runs, such as an old encounter's, find everything Void Wanderers holds there, in the arrays they know.
