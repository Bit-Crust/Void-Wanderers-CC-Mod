# Void Wanderers — Supporting Modules

A module supports Void Wanderers by defining presets for it, as it defines presets for the game. It needs none of this: a module marked `IsFaction` is a faction already, which sells what the module does, priced and typed from its presets, with Base's tools added.

Void Wanderers reads these definitions each time it starts, and never writes anything onto a preset or a scene of the game's. They do nothing when Void Wanderers is absent.

## Definitions

A definition calls its class with a list of properties, in order, each a table of one name and its value. A value can be another object, or anything of the game's own, such as a `Vector`:

```lua
Faction {
	{ PresetName = "My Faction" },
	{ Description = "..." },
	{ Brain = "MyMod.rte/My Brain" },
};

Catalog {
	{ PresetName = "My Arms" },
	{ Faction = "My Faction" },
	{ AddOffer = Offer {
		{ Device = "MyMod.rte/My Rifle" },
		{ Price = 60 },
		{ MinReputation = 900 },
	} },
};

IncludeFile("MyMod.rte/Support/VoidWanderers/Music.lua");
```

These classes define presets: `Faction`, `Catalog`, `Planet`, `Location`, `LocationKind`, `PointSetKind`, `Mission`, `Vessel`, `Encounter`, `PirateBand` and `Soundtrack`. `Offer`, `Requirement`, `PointType` and `Track` are only ever parts of those. The classes and `IncludeFile` exist only in the files Void Wanderers reads.

### Files

- **A module's index** is `<Module>.rte/Support/VoidWanderers/Index.lua`. `IncludeFile` reads another file where it stands.
- **Void Wanderers' own support** for a module is `VoidWanderers.rte/Support/<Module>/Index.lua`, without the `.rte`. It is read only when the module is loaded and has no index of its own.
- **A scene's location** can have a file of its own, read after the index. See Locations.

### Rules

These are the rules of the game's own INI wherever it has one.

- **A definition belongs to the module it supports.** Void Wanderers' own support for `Dummy.rte` defines `Dummy.rte/Dummy`.
- **Modules are read in load order**, with Void Wanderers first. Presets are listed in the order they are read.
- **A later definition replaces an earlier one** of the same class and name in the same module, whole. Nothing is merged. Presets of the same name in different modules are different presets.
- **`CopyOf`** copies a preset of the same class that has already been read. Give the copy its own `PresetName` after it, and then whatever differs. `CopyOf = "None"` does nothing.
- **A property whose name starts with `Add`** can be given any number of times, and each adds one more.
- **A module's name before a preset's**, as in `MyMod.rte/My Rifle`, says which module it is in. Without one, a name is looked for in the definition's own module and then in the others in load order.

There are a few differences:

- **Names are looked up once every module has been read**, so load order doesn't matter to them. Only `CopyOf` needs its preset read already.
- **What isn't loaded is no error.** An offer from a module that isn't loaded is left out, and so is a catalog for a faction of one. A name that is missing from a module that is loaded is an error.
- **A mistake doesn't stop the game.** It leaves out the preset it is in, and is reported in the console with its file and line. A mistake in an `Offer` or a `Track` leaves out only that.

A preset is known in saved games by its name, or by `Module.rte/Name` if an earlier module has a preset of that class and name. Renaming one breaks the games that have it.

Every preset has a `PresetName`. Those with a `FriendlyName` are shown by it, and it is the `PresetName` unless given.

## Factions

```lua
Faction {
	{ PresetName = "UAC" },
	{ Description = "Having had a drastic decrease in stock value..." },
	{ Nature = "ORGANIC" },
	{ Craft = "UniTec.rte/UAC Drop Pod" },
	{ AddPreferredBrainWeapon = "HEAVY" },
	{ AddPreferredBrainWeapon = "RIFLE" },
};
```

| Property | Meaning | Default |
|---|---|---|
| `FriendlyName` | its display name | its `PresetName` |
| `Description` | its description | none |
| `Playable` | whether a player or the AI can take it | `true` |
| `Nature` | `"ORGANIC"`, `"SYNTHETIC"` or `"NONE"` | `"SYNTHETIC"`; with a derived catalog, `"ORGANIC"` if its cheapest infantry has a flesh head |
| `Brain` | the actor its commanders are | `Base.rte/Brain Robot`; with a derived catalog, a buyable actor of the group `Brains` |
| `Craft` | the craft its troops come in | `Base.rte/Dropship MK1` |
| `BrainHuntRatio` | the percentage of troops sent hunting the player's brain | Void Wanderers' default |
| `AddPreferredBrainWeapon` | a weapon type its commanders are given | `"DIGGER"` and `"RIFLE"` |
| `PreEquipped` | whether its actors come armed, so the AI picks them by their offers' `Equipment` rather than arming them | `false` |
| `AddUnassignableUnit` | the preset name of an actor the AI doesn't send at the enemy in a `Skirmish` | none |

A module marked `IsFaction` is given a faction of its friendly name, unless it defines a faction or a catalog.

## Catalogs

What a faction sells isn't part of the faction. A `Catalog` offers things on its behalf, and any module can define any number of them for any faction. So a module that expands a faction never touches it: it defines a catalog. A catalog can instead be for one of the markets that belong to no faction.

```lua
Catalog {
	{ PresetName = "My Relics" },
	{ Market = "BLACK_MARKET" },
	{ AddOffer = Offer {
		{ Device = "MyMod.rte/My Relic" },
		{ Price = 400 },
		{ Type = "HEAVY" },
	} },
};
```

| `Catalog` property | Meaning |
|---|---|
| `Faction` | the faction it supplies |
| `Market` | the market it supplies, if not a faction |
| `AddOffer` | an `Offer` |

| Market | What it is | It can be offered |
|---|---|---|
| `TRADE_STAR` | devices and bombs that anyone sells | `Device`, `Bomb` |
| `BLACK_MARKET` | the black market's own stock | `Device` |
| `QUANTUM` | what a brain can make with its quantum storage, at a `Price` in quanta | `Device` |
| `ARTIFACTS` | what is found in crates and cases, and now and then on the black market | `Actor`, `Device` |

| `Offer` property | Meaning | Default |
|---|---|---|
| `Actor`, `Device` or `Bomb` | the preset offered; exactly one of them. A `Bomb` is a device that is dropped from the ship | none |
| `Price` | its price | the preset's gold value |
| `Description` | its description | the preset's description |
| `MinReputation` | the reputation with the faction it takes to buy it | the price times 18 for devices, times 14 for actors; 0 for bombs |
| `Type` | for a device, a key of `WeaponTypes`: `PISTOL`, `RIFLE`, `SHOTGUN`, `SNIPER`, `HEAVY`, `SHIELD`, `DIGGER`, `GRENADE` or `TOOL`; for an actor, a key of `ActorTypes`: `LIGHT`, `HEAVY`, `ARMOR` or `TURRET` | decided by the preset's groups |
| `Power` | how much the AI favours it; at 0, it is never used | the reputation plus 1, over 250 for devices and 400 for actors, rounded up |
| `Offset` | for an actor, a `Vector` it is placed off its spawn point by | `Vector(0, 12)` for an `ACrab`, or else none |
| `Equipment` | for an actor that comes armed, the weapon type it counts as | none |
| `AddRemovedItem` | for an actor, the preset name of something it carries that is taken away once it's deployed | none |
| `AddDiscardedItem` | for an actor, the preset name of something it carries that isn't kept when it's stored | none |

- **A faction is supplied by its own module's catalogs first**, then by others in load order. If something is already offered there, a later offer of it is passed over. A catalog can't remove or change what others offer.
- **A faction with no catalog of its own module's** has a derived one, of Base's tools and everything buyable in its module. Other modules' catalogs add to it.
- **A module not marked `IsFaction`** gives the artifacts market its buyable actors and devices, and whatever is in the group `Artifact`. Those in the group `Payloads` go to the Trade Star instead, as bombs.

## Scenes

A scene's mission points are areas, kept in a file of their own: `VoidWanderers.rte/Support/<Module>/Scenes/<Scene>.ini`. Void Wanderers' scene editor reads and writes that file, and all of Void Wanderers' own support is kept this way. Each area is named `Void Wanderers`, then the kind of point set, the set's number and the point type: `Void Wanderers Garrison 2 Commander`. A point is the center of its box, and the boxes are in the order of the points. A scene can have any number of points of a type, unless its type is `IsSingle`. A point type made of boxes, such as `Base`, uses the boxes themselves.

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

| Kind of set | Its points | Required by |
|---|---|---|
| `Deployment` | the `Beam Target`, the box the player's units are beamed down into and are beamed back up from around, where crates go, and where ambient enemies appear and land | every mission, for `Beam Target`; Destroy, Skirmish, Stragglers and Infestation also need `Ambient Enemy`, and Skirmish `Enemy LZ` |
| `Garrison` | the units defending the place, their `Commander`, the `Base` boxes they defend, and where their enemies or reinforcements land | Assault, Assassinate, Defend, Dropships, Evacuate, Boarding |
| `Mining` | miners, their sentries and their landing zones | Mine, Dropships |
| `Devices` | where the objects to be destroyed are placed | Zombies, Destroy |
| `Squad` | a commander and its troopers | Squad |
| `Firefight` | two fighting teams and their waypoints | Standoff |
| `Vessel` | a vessel's `Interior`, its `Space Deck` outside where nobody suffocates, its `Left Gates` and `Right Gates`, and where a holorecord may be found | the kinds `Vessel` and `Abandoned Vessel`, for `Interior`; `Abandoned Vessel` also needs `Explore` |
| `Systems` | what makes a vessel work: its control panels, engines and inputs, the `Beam Box` its crew leaves from and returns to, where its brains appear, and where stored clones come out | the kind `Vessel`; Infestation also needs `Clones Deploy` |

A scene can have any number of sets of a kind, one for each distinct base, vessel or other such place, or for another layout of the same one. A mission picks one at random from the sets that have every point type it requires.

Void Wanderers' scene editor places these points on any scene. It shows only the kinds of set that the location's kind and chosen missions require, and keeps any other points the scene has. A saved file is used the next time the scene is read.

A module that ships its own points can instead have the same areas in its scene's definition, where the file's contents can be pasted whole. A scene's own areas come before those of the same name in its file, so each later change from the editor has to be pasted again.

The order of the points of an `IsOrdered` type matters, and only they are numbered in the editor. The first `Commander` is the head of command, and stands at the first point. There is an enemy commander for each player, on the points in order and again from the first if they run out. If the type is also `IsPath`, such as `Waypoint 1`, they are gone along in that order, and the editor draws arrows from each to the next.

Scene files made before 12/2026 name points by mission, such as `Enemy 1 Rifle`, and run words together, such as `PlayerLZ`. `tools/convert_scene_points.py` renames them. Their `Player LZ` and `Player Unit` points are read as one `Beam Target` spanning them all.

## Planets

A ship flies between the locations of the planet it orbits. A vessel is on no planet, and is found only by an encounter.

```lua
Planet {
	{ PresetName = "Miranda" },
	{ GlowPath = "VoidWanderers.rte/GUIs/Planets/Miranda.png" },
	{ Position = Vector(-43, 10) },
};
```

| Property | Meaning | Default |
|---|---|---|
| `FriendlyName` | its display name | its `PresetName` |
| `GlowPath` | its map image | none |
| `Position` | its place among the planets | `Vector()` |
| `Scale` | a factor on the distances shown in its orbit, for small bodies such as stations | `1` |

## Locations

**A location is a scene**, and its `PresetName` is the scene's. Void Wanderers' scene editor makes any scene a location. It saves it to `VoidWanderers.rte/Support/<Module>/Scenes/<Scene>.lua`, beside the scene's points:

```lua
Location {
	{ PresetName = "Grasslands Garrison" },
	{ Kind = "Site" },
	{ Planet = "Miranda" },
	{ Position = Vector(10, -15) },
	{ AddMission = "Assault" },
	{ AddMission = "Skirmish" },
};
```

An index can define locations too. A scene's own file is read after it, so what that file defines replaces the index's. A place without a scene, such as a trading pier, can only be defined in an index, and must not be `Playable`.

| Property | Meaning | Default |
|---|---|---|
| `FriendlyName` | its display name | its `PresetName` |
| `Kind` | the `LocationKind` it is | `"Site"` |
| `Planet` | the planet it is on; a vessel has none | none |
| `Position` | its place on the planet's map | `Vector()` |
| `Description` | its description | none |
| `AddMission` | a mission that can happen there, which must be for its kind; the scene should have the points it requires | none |
| `AddGarrison` | the size of one of its garrisons, as `Garrison { { Set = 1 }, { Rooms = 40.7 }, { Posts = 56 } }`: the set's number, how much is built there in small rooms, and how many units have somewhere to stand. The editor measures it on saving. A contract whose enemies are a garrison pays by it, or without it pays the plain reward | none |
| `Playable` | whether a team can be deployed there | `true` |
| `Bombable` | whether a team there can call in bombs; never, for a vessel | `true` |
| `Class` | a vessel's class, which it must have: `"scout"`, `"corvette"`, `"frigate"`, `"destroyer"`, `"cruiser"` or `"battleship"` | none |
| `SceneScriptPath` | a script run alongside any mission there | its kind's |

### When a team can deploy

Some missions are contracts, offered on the ship's mission board. The others happen without one.

- **A site** with a mission without a contract is open at any time. One with only contracts is listed and open only while a contract is offered there.
- **A vessel** is found only by an encounter, so it has no contracts.

At a site, the mission without a contract is `Skirmish`. Leave it out to make a location that is only for contracts. When a location has several missions without a contract, one is picked at random.

### Kinds of location

Every mission is for one kind of location, so the kind decides which missions a location can have, and they decide which points its scene needs.

| Kind | What it is | Its missions |
|---|---|---|
| `Site` | anywhere on the ground or in a station that a team fights over | every contract, and `Skirmish` |
| `Abandoned Vessel` | a wreck, which the abandoned vessel encounter leads to | `Stragglers`, `Infestation`, `Standoff` |
| `Vessel` | a faction's ship, boarded after it ambushes the player's | `Boarding` |
| `Trade Star`, `Black Market`, `Shipyard` | stations, which have no scene | none |

```lua
LocationKind {
	{ PresetName = "Abandoned Vessel" },
	{ Adrift = true },
	{ Classed = true },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Base" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Vessel" }, { AddPointType = "Explore" } } },
	{ SceneScriptPath = "VoidWanderers.rte/Activities/Tactics/SceneScripts/AbandonedVessel.lua" },
};
```

| Property | Meaning | Default |
|---|---|---|
| `FriendlyName` | its display name | its `PresetName` |
| `Adrift` | whether its locations are on no planet, and so can't be flown to or bombed | `false` |
| `Classed` | whether its locations have a `Class` | `false` |
| `AddRequirement` | a `Requirement` that every location of the kind has, as a mission does | none |
| `SceneScriptPath` | a script run alongside any mission at its locations | none |

- **A vessel's class** is its size. There is a class for each difficulty of an ambush up to the sixth, and the ship to board afterwards is of the smallest class that is up to it, or else of the largest there is.
- **A vessel's `Interior`** is also where boarders appear, at any spot free of terrain and of other objects. In a wreck, so do skeletons, smoke and explosions, and its holorecord is at an `Explore` point.
- **A vessel with no missions** is never boarded. That suits one only the player can own, such as the Mule.

## Vessels

```lua
Vessel {
	{ PresetName = "Mule" },
	{ Scene = "Vessel Mule" },
	{ Price = 10000 },
	{ StartStorageCapacity = 60 },
	{ MaxStorageCapacity = 120 },
	{ StartSpeed = 30 },
	{ MaxSpeed = 50 },
};
```

| Property | Meaning | Default |
|---|---|---|
| `FriendlyName` | its display name | its `PresetName` |
| `Scene` | the name of its scene | none |
| `Price` | its price | `0` |
| `Start...`, `Max...` | where a new vessel starts, and the most it can be upgraded to, in each of `ClonesCapacity`, `StorageCapacity`, `LifeSupport`, `Communication`, `Speed`, `Turrets`, `TurretStorage`, `BombBays` and `BombStorage` | `0` |

A vessel's scene is designed in the scene editor, as a location of the kind `Vessel`. Its points are of the kinds of set `Vessel` and `Systems`.

## Missions

A mission takes place at points from the sets it requires, which a scene supplies as areas.

```lua
Mission {
	{ PresetName = "Assassinate" },
	{ ScriptPath = "VoidWanderers.rte/Support/VoidWanderers/Missions/Assassinate.lua" },
	{ Briefing = "Locate and assassinate enemy commander." },
	{ GoldRewardPerDifficulty = 600 },
	{ ReputationRewardPerDifficulty = 70 },
	{ AddRequirement = Requirement { { PointSetKind = "Deployment" }, { AddPointType = "Beam Target" } } },
	{ AddRequirement = Requirement { { PointSetKind = "Garrison" }, { AddPointType = "Commander" } } },
};
```

| Property | Meaning | Default |
|---|---|---|
| `FriendlyName` | its display name | its `PresetName` |
| `ScriptPath` | the mission's script; required | none |
| `LocationKind` | the kind of location it is for | `"Site"` |
| `Contract` | whether it is offered on the mission board; if `false`, it happens when a team deploys without a contract | `true` |
| `MinReputation` | the reputation a contractor needs to offer it | `0` |
| `Briefing` | its briefing | none |
| `GoldRewardPerDifficulty`, `ReputationRewardPerDifficulty` | its rewards | `0` |
| `GarrisonDensityPerDifficulty` | for a mission whose enemies are a garrison, how many there are to a small room for each difficulty, which its script passes on as `self.garrisonDensity`. Half its gold is then for how many there are | `0` |
| `AddRequirement` | a `Requirement`: a `PointSetKind` it uses, and an `AddPointType` for each type of point a set must have to be picked. With none, any set of the kind will do | none |

A mission's difficulty is a whole number from 1, in `self.difficulty`, and **has no highest**. A contract's comes from its factions' reputations and the campaign's difficulty, and a visit's without a contract from how angry the angriest faction is. Either is one harder for every 20 alert at the location, which rises by 2 each time a team deploys there, or by 7 for a contract. On a vessel, the encounter that leads to it decides instead. What can't grow forever, such as how short an interval is or how many units there is room for, should go through `activity.scaling.approach(value, limit)`, which follows a small value closely and never reaches the limit.

Players are shown security in words instead, for how much of the garrison is present: minimum is about a sixth of the units it has room for, or of 80 if there is room for more, and maximum is all of them. Where the enemies aren't a garrison, it goes by the difficulty alone.

The mission's script finds the sets picked in `self.pointSets`, which maps the name of each kind to its set's number. A mission requiring a kind of set or a type of point that doesn't exist is left out.

The script gives a table of functions, each called with the activity:

- **`create`** sets up the scene when the team deploys.
- **`update`** runs every frame for as long as the team is there, whether or not the mission is over. A mission that is only a setup leaves it out.
- **`objective`** runs after `update` until the mission is over. It sets `self.status`, shows any markers, and returns `activity.constants.MissionStages.COMPLETED` or `FAILED` once that is decided. A mission without an objective leaves it out.
- **`craftEnteredOrbit`**, if there is one, is also given a craft that has just reached orbit.

### Kinds of point set

A mission can require the kinds of set Void Wanderers defines, or ones of its own.

```lua
PointSetKind {
	{ PresetName = "Mining" },
	{ AddPointType = PointType { { Name = "Miner" } } },
	{ AddPointType = PointType { { Name = "Miner Sentry" } } },
	{ AddPointType = PointType { { Name = "Miner LZ" } } },
};
```

| `PointType` property | Meaning | Default |
|---|---|---|
| `Name` | its name; required | none |
| `IsBox` | whether it is made of boxes rather than points | `false` |
| `IsSingle` | whether a set has only one of it | `false` |
| `IsOrdered` | whether its order matters | `false` |
| `IsPath` | whether, being ordered, its points are gone along | `false` |

## Encounters

An `Encounter` has only a `ScriptPath`. While the ship flies, an encounter may happen when its script's `isEligible` gives `true`, or always when the script has none. The ship gets no closer to its destination until the encounter sets `self.encounterConcluded`.

```lua
Encounter {
	{ PresetName = "REAVERS" },
	{ ScriptPath = "MirandaZoneReavers.rte/Support/VoidWanderers/Encounters/Reavers.lua" },
};
```

```lua
local encounter = {};

function encounter.isEligible(activity)
	return activity.planet ~= "TradeStar";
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
- **`activity.vessel`** is the ship. It has what the ship's upgrades raise, such as `speed`, `storageCapacity` and `lifeSupport`. An encounter can set its `flightDisabled` and `throttle`, and turn off its `lifeSupportEnabled`, `beamEnabled`, `itemStorageEnabled` and `cloneStorageEnabled`. `activity.vessel:deployTurrets(activity)` mans the turrets the crew has mounted, for a fight aboard. All of them are put back when the encounter concludes, and turrets that survived go back onto their mounts.

## Pirate bands

Void Wanderers' pirates encounter picks a band at random. A band's `PresetName` is the organization it speaks for.

```lua
PirateBand {
	{ PresetName = "The Free Galactic Brotherhood" },
	{ Captain = "Apone" },
	{ Ship = "Sulako" },
	{ Fee = 400 },
	{ AddActor = "Ronin.rte/Raider" },
	{ AddActor = "Coalition.rte/Soldier Light" },
	{ AddDevice = "Coalition.rte/Assault Rifle" },
	{ AddGrenade = "Coalition.rte/Timed Explosive" },
	{ Units = 12 },
	{ Burst = 3 },
	{ Interval = 14 },
	{ BribeMessage = "Pleasure doing business." },
};
```

- **`Fee`** is what the band asks first, and how much its asking grows each time.
- **`Units`, `Burst` and `Interval`** are how many troops it sends in all, how many at a time, and how many seconds apart.
- **`AddActor`, `AddDevice` and `AddGrenade`** are what its troops are picked from.
- **`GreetingMessage`, `BribeMessage`, `DebtMessage`, `BrokeMessage`, `HostileMessage` and `DefeatMessage`** are what it says when met, when paid, when paid short, when the player can't pay, when it is defied and when it is beaten. Void Wanderers says something of its own for any left out.
- A band whose actors aren't loaded is left out, and so are any of its presets that aren't loaded.

## Music

A `Soundtrack` adds tracks, each a `Song`, the name of a DynamicSong, of a type: `SHIP_CALM`, `SHIP_INTENSE`, `MISSION_CALM`, `MISSION_INTENSE`, `VICTORY`, `DEFEAT` or `COMMERCE`. The songs of every soundtrack are played, one at a time, and a name that isn't a DynamicSong is left out.

```lua
Soundtrack {
	{ PresetName = "My Music" },
	{ AddTrack = Track { { Type = "MISSION_CALM" }, { Song = "MyMod.rte/My Quiet Song" } } },
	{ AddTrack = Track { { Type = "MISSION_INTENSE" }, { Song = "MyMod.rte/My Loud Song" } } },
};
```

## Old scripts

Scripts that write to `CF` still run: faction files, extensions, and anything an index includes. A module's `FactionFiles/<Module>.lua` still runs when the module has no index of its own.

- **What they write** becomes presets of the module that wrote it, defined once every module has been read. It never replaces a preset that is defined as above.
- **Scripts that read `CF`** while Void Wanderers runs, such as an old encounter's, find everything Void Wanderers holds there, in the arrays they know.
