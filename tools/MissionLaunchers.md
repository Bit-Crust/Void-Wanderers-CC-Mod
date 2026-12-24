# Mission launchers

Console commands that start any kind of mission directly, for testing. Start the Void Wanderers activity, open the console and paste one whole line.

Each command replaces the campaign in memory with a throwaway one, so save first if you want to keep yours. It picks random factions and lands the four clones a new campaign starts with, without a brain.

## Changing a command

Every command begins with the three values to edit, `local m,l,d="Assault","Alezer Canyon Bunker",6;`:

| Value | Meaning |
|---|---|
| `m` | The mission's ID. |
| `l` | The location: the scene's preset name, case sensitive. |
| `d` | The difficulty, 1 to 6. |

- **Other locations:** a contract needs a scene with its points. The `AddMission` lines in the scene's file, `Support/<module>/Scenes/<scene>.lua`, says which ones it has.
- **Factions:** you play `f[1]`, which is also the contractor, and the enemy of a contract is `f[2]`. To choose them, insert `f[1],f[2]="<your faction ID>","<enemy faction ID>";` just before `a:startCampaign`.
- **Campaign difficulty:** `d` is the mission's only. AI skill, fog of war and starting gear come from the activity's own settings.
- **Length:** the console cuts lines at 1023 characters.

## Contracts

These are the missions offered on the ship's mission board. `Alezer Canyon Bunker` has the points for all of them.

### Assault

Kill every enemy on the scene.

```lua
local m,l,d="Assault","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Assassinate

Kill the enemy commander before it escapes to orbit.

```lua
local m,l,d="Assassinate","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Establish Mining (`Mine`)

Keep enough allied miners alive until the time is up.

```lua
local m,l,d="Mine","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Disrupt Mining (`Dropships`)

Destroy the enemy's miners and dropships before they gather enough gold.

```lua
local m,l,d="Dropships","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Zombie onslaught (`Zombies`)

Destroy the zombie generators.

```lua
local m,l,d="Zombies","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Hold position (`Defend`)

Hold the base alongside its allied garrison until the attack is spent.

```lua
local m,l,d="Defend","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Destroy

Destroy the data relays.

```lua
local m,l,d="Destroy","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Wipe squad (`Squad`)

Kill the enemy squad's commander.

```lua
local m,l,d="Squad","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Evacuate

Get the allied commander into orbit alive.

```lua
local m,l,d="Evacuate","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts={{contractor=1,target=2,mission=m,location=l,difficulty=1}};a.locationSecurity[l]=d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

## Missions without a contract

These run because of where you deploy, not because of a contract. The command also makes `m` the only mission of location `l` until the activity is restarted.

### Skirmish

What a site runs when no contract is taken there: roaming factions and periodic dropships, with no objective.

```lua
local m,l,d="Skirmish","Alezer Canyon Bunker",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts,p.Location[l].Missions,a.locationSecurity[l]={},{m},d*10;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Boarding

Boarding the ship of a faction that ambushed yours. Kill its commander.

```lua
local m,l,d="Boarding","Vessel Lynx",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts,p.Location[l].Missions,a.locationDifficulty,a.locationInhabitants={},{m},d,2;a.selection=dofile("VoidWanderers.rte/Activities/Utility/Selection.lua");a.spawning.createAIUnitPresets(a,2,a.factions.getTechLevelFromDifficulty(a,f[2],d));a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Abandoned vessel: Stragglers

One faction's units, some of them allied, are aboard the derelict.

```lua
local m,l,d="Stragglers","Abandoned Lynx Vessel",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts,p.Location[l].Missions,a.locationDifficulty={},{m},d;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Abandoned vessel: Infestation

Zombies keep spawning aboard the derelict.

```lua
local m,l,d="Infestation","Abandoned Lynx Vessel",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts,p.Location[l].Missions,a.locationDifficulty={},{m},d;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```

### Abandoned vessel: Standoff

Two factions fight each other aboard the derelict. Ignores `d`: the script picks a difficulty from 4 to 6 itself.

```lua
local m,l,d="Standoff","Abandoned Lynx Vessel",6;local a,f=VoidWanderers,{};local p=a.registry.presets;for _,i in ipairs(p.Faction) do if i.Playable then table.insert(f,math.random(#f+1),i.id) end end;a:startCampaign(f,a.Difficulty,a:GetTeamAISkill(0),a:GetTeamAISkill(1));a.contracts,p.Location[l].Missions,a.locationDifficulty={},{m},d;a.location,a.planet,a.isOnMission=l,p.Location[l].Planet or a.planet,true;a.deployedActors={};for _,u in ipairs(a.arrivals.clones) do table.insert(a.deployedActors,a.storage.makeClone(a,u)) end;a.arrivals,a.offSceneHolder,a.sceneToLaunch,a.modeToLaunch=nil,nil,l,"Tactics"
```
