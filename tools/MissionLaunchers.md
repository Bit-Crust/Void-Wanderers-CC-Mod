# Mission launchers

Console commands that start any kind of mission directly, for testing. Start the Void Wanderers activity, open the console and paste one whole line.

Each command replaces the campaign in memory with a throwaway one, so save first if you want to keep yours. It picks random factions and lands the four clones a new campaign starts with, without a brain.

## Changing a command

Every command begins with the three values to edit, `local m,l,d="Assault","Alezer Canyon Bunker",6;`:

| Value | Meaning |
|---|---|
| `m` | The mission: its ID for a contract, its script's file name for a location script. |
| `l` | The location: the scene's preset name, case sensitive. |
| `d` | The difficulty, 1 to 6. |

- **Other locations:** a contract needs a scene with its points. The `missions` list in the scene's file, `Support/<module>/Scenes/<scene>.lua`, says which ones it has.
- **Factions:** you play `f[1]`, which is also the contractor, and the enemy of a contract is `f[2]`. To choose them, insert `f[1],f[2]="<your faction ID>","<enemy faction ID>";` just before `local g=`.
- **Campaign difficulty:** `d` is the mission's only. AI skill, fog of war and starting gear come from the activity's own settings.
- **Length:** the console cuts lines at 1023 characters.

## Contracts

These are the missions offered on the ship's mission board. `Alezer Canyon Bunker` has the points for all of them.

### Assault

Kill every enemy on the scene.

```lua
local m,l,d="Assault","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Assassinate

Kill the enemy commander before it escapes to orbit.

```lua
local m,l,d="Assassinate","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Establish Mining (`Mine`)

Keep enough allied miners alive until the time is up.

```lua
local m,l,d="Mine","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Disrupt Mining (`Dropships`)

Destroy the enemy's miners and dropships before they gather enough gold.

```lua
local m,l,d="Dropships","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Zombie onslaught (`Zombies`)

Destroy the zombie generators.

```lua
local m,l,d="Zombies","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Hold position (`Defend`)

Hold the base alongside its allied garrison until the attack is spent.

```lua
local m,l,d="Defend","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Destroy

Destroy the data relays.

```lua
local m,l,d="Destroy","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Wipe squad (`Squad`)

Kill the enemy squad's commander.

```lua
local m,l,d="Squad","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Evacuate

Get the allied commander into orbit alive.

```lua
local m,l,d="Evacuate","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;g.Mission1SourcePlayer,g.Mission1TargetPlayer,g.Mission1Type,g.Mission1Location,g.Mission1Difficulty=1,2,m,l,1;g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

## Location scripts

These run because of where you deploy, not because of a contract. The command also makes `m` the only script of location `l` until the activity is restarted.

### No contract (`Generic`)

What a location runs when no mission is assigned to it: roaming factions and periodic dropships, with no objective.

```lua
local m,l,d="Generic","Alezer Canyon Bunker",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;a.registry.locations[l].scripts={"VoidWanderers.rte/Activities/Tactics/Missions/"..m..".lua"};g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Counterattack

Boarding the ship of a faction that ambushed yours. Kill its commander.

```lua
local m,l,d="Counterattack","Vessel Lynx",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;a.registry.locations[l].scripts={"VoidWanderers.rte/Activities/Tactics/Missions/"..m..".lua"};g.LocationInhabitants=2;a.spawning.createAIUnitPresets(a,2,a.factions.getTechLevelFromDifficulty(a,f[2],d));g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Abandoned vessel: faction

One faction's units, some of them allied, are aboard the derelict.

```lua
local m,l,d="AbandonedVessel_Faction","Abandoned Lynx Vessel",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;a.registry.locations[l].scripts={"VoidWanderers.rte/Activities/Tactics/Missions/"..m..".lua"};g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Abandoned vessel: zombies

Zombies keep spawning aboard the derelict.

```lua
local m,l,d="AbandonedVessel_Zombies","Abandoned Lynx Vessel",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;a.registry.locations[l].scripts={"VoidWanderers.rte/Activities/Tactics/Missions/"..m..".lua"};g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```

### Abandoned vessel: firefight

Two factions fight each other aboard the derelict. Ignores `d`: the script picks a difficulty from 4 to 6 itself.

```lua
local m,l,d="AbandonedVessel_Firefight","Abandoned Lynx Vessel",6;local a,f,t=VoidWanderers,{},{};for _,i in ipairs(a.registry.factionIds) do if a.registry.factions[i].playable then table.insert(f,math.random(#f+1),i) end end;local g=a:makeFreshGameState(f[1],f);g.Location=l;a.missionBoard.generateRandomMissions(a);for k,v in pairs(g) do local s=k:match("^ClonesStorage(%d.*)") or k:match("^Actor(%d.*)");if s then t["Deployed"..s]=v;g[k]=nil end end;for k,v in pairs(t) do g[k]=v end;a.registry.locations[l].scripts={"VoidWanderers.rte/Activities/Tactics/Missions/"..m..".lua"};g["Security_"..l]=d*10;g.Planet,g.Scene,g.Mode,g.BrainsOnMission=a.registry.locations[l].planet,l,"Mission","False";a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,l,"Tactics"
```
