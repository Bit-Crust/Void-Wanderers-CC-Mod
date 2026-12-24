local Spawning = {};

function Spawning.makeBrain(activity, faction, giveWeapons)
	local brain = activity.registry.presets.Faction[faction].Brain;
	local actor = Spawning.makeActor(activity, brain.class, brain.preset, brain.module);

	if actor ~= nil and giveWeapons ~= false then
		for _, weaponType in ipairs(activity.registry.presets.Faction[faction].PreferredBrainWeapons) do
			local weapons = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, weaponType, math.huge);

			if weapons ~= nil then
				local item = activity.registry.factionOffers[weapons[1].Faction].Device[weapons[1].Item];
				local weapon = Spawning.makeItem(item.class, item.preset, item.module);

				if weapon ~= nil then
					actor:AddInventoryItem(weapon);
				end
			end
		end
	end

	return actor;
end

function Spawning.makeCommander(activity, faction, giveWeapons, level)
	local brain = Spawning.makeBrain(activity, faction, giveWeapons ~= false);

	if brain then
		local skillset = {0, 0, 0, 0, 0, 0, 0, 0, 0};
		local availableSkills = {1, 2, 3, 4, 5, 6, 7, 8, 9};
		local pointsAvailable = level;

		while pointsAvailable > 0 do
			local index = math.random(#availableSkills);
			local skillIndex = availableSkills[index];
			local currentLevel = skillset[skillIndex];
			local cost = (currentLevel + 1) * (skillIndex == 1 and 2 or 1);

			if currentLevel < 5 and pointsAvailable >= cost then
				currentLevel = currentLevel + 1;
				skillset[skillIndex] = currentLevel;
				pointsAvailable = pointsAvailable - cost;
				cost = (currentLevel + 1) * (skillIndex == 1 and 2 or 1);
			end

			if currentLevel >= 5 or pointsAvailable < cost then
				table.remove(availableSkills, index);
			end

			if #availableSkills == 0 then
				break;
			end
		end
		
		brain:SetNumberValue("VW_BrainLevel", level);
		brain:SetNumberValue("VW_ToughSkill", skillset[1]);
		brain:SetNumberValue("VW_ShieldSkill", skillset[2]);
		brain:SetNumberValue("VW_TelekinesisSkill", skillset[3]);
		brain:SetNumberValue("VW_RepairSkill", skillset[4]);
		brain:SetNumberValue("VW_HealSkill", skillset[5]);
		brain:SetNumberValue("VW_SelfHealSkill", skillset[6]);
		brain:SetNumberValue("VW_ScannerSkill", skillset[7]);
		brain:SetNumberValue("VW_SplitterSkill", skillset[8]);
		brain:SetNumberValue("VW_QuantumSkill", skillset[9]);
		brain:SetNumberValue("VW_QuantumStorage", (1 + skillset[9]) * activity.constants.QuantumCapacityPerLevel);

		activity.units.setBrain(brain, true);
	end

	return brain;
end

function Spawning.spawnRandomInfantry(activity, team, pos, faction, aimode)
	local offers = activity.registry.factionOffers[faction];
	local candidate;

	for _ = 1, 21 do
		candidate = offers.Actor[math.random(#offers.Actor)];

		if candidate.class == "AHuman" and candidate.Type ~= activity.constants.ActorTypes.ARMOR and candidate.module ~= "Base.rte" then
			break;
		end
	end

	local actor = Spawning.makeActor(activity, candidate.class, candidate.preset, candidate.module);

	if actor == nil then
		return nil;
	end

	if not activity.registry.presets.Faction[faction].PreEquipped then
		local weaponTypes = activity.constants.WeaponTypes;
		local weaponCandidate;

		for _ = 1, 21 do
			weaponCandidate = offers.Device[math.random(#offers.Device)];

			if weaponCandidate.Type == weaponTypes.RIFLE or weaponCandidate.Type == weaponTypes.SHOTGUN or weaponCandidate.Type == weaponTypes.SNIPER then
				break;
			end
		end

		local item = Spawning.makeItem(weaponCandidate.class, weaponCandidate.preset, weaponCandidate.module);

		if item ~= nil then
			actor:AddInventoryItem(item);
		end
	end

	actor.AIMode = aimode;
	actor.Team = team;

	if pos ~= nil then
		actor.Pos = pos;
		MovableMan:AddActor(actor);
	end

	return actor;
end

function Spawning.createAIUnitPresets(activity, participant, maxTech)
	local idealPresetActorTypes = {
		activity.constants.ActorTypes.LIGHT,
		activity.constants.ActorTypes.HEAVY,
		activity.constants.ActorTypes.LIGHT,
		activity.constants.ActorTypes.HEAVY,
		activity.constants.ActorTypes.HEAVY,
		activity.constants.ActorTypes.HEAVY,
		activity.constants.ActorTypes.ARMOR,
		activity.constants.ActorTypes.HEAVY,
		activity.constants.ActorTypes.LIGHT,
		activity.constants.ActorTypes.TURRET,
	};
	local idealPresetWeaponTypes = {
		activity.constants.WeaponTypes.RIFLE,
		activity.constants.WeaponTypes.RIFLE,
		activity.constants.WeaponTypes.SNIPER,
		activity.constants.WeaponTypes.SHOTGUN,
		activity.constants.WeaponTypes.HEAVY,
		activity.constants.WeaponTypes.HEAVY,
		activity.constants.WeaponTypes.HEAVY,
		activity.constants.WeaponTypes.SHIELD,
		activity.constants.WeaponTypes.DIGGER,
		activity.constants.WeaponTypes.SHOTGUN,
	};
	local idealPresetSecondaryTypes = {
		activity.constants.WeaponTypes.PISTOL,
		activity.constants.WeaponTypes.PISTOL,
		activity.constants.WeaponTypes.PISTOL,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.RIFLE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.PISTOL,
		activity.constants.WeaponTypes.PISTOL,
		activity.constants.WeaponTypes.RIFLE,
		activity.constants.WeaponTypes.GRENADE,
	};
	local idealPresetTertiaryTypes = {
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
		activity.constants.WeaponTypes.GRENADE,
	};

	local faction = activity.factions.getPlayerFaction(activity, participant);

	for presetType = 1, 10 do
		activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "Actor"] = nil;
		activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "Faction"] = nil;

		for slot = 1, activity.constants.MaxItemsPerPreset do
			activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "Item" .. slot] = nil;
			activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "ItemFaction" .. slot] = nil;
		end
	end

	if activity.registry.presets.Faction[faction].PreEquipped then
		for presetType = 1, 10 do
			local potentialActorTypes = {};

			potentialActorTypes[1] = idealPresetActorTypes[presetType];
			potentialActorTypes[2] = activity.constants.ActorTypes.HEAVY;
			potentialActorTypes[3] = activity.constants.ActorTypes.LIGHT;
			potentialActorTypes[4] = activity.constants.ActorTypes.ARMOR;
			
			local match = nil;

			for _, actorType in ipairs(potentialActorTypes) do
				local actors = activity.factions.makeListOfMostPowerfulActors(activity, faction, actorType, maxTech);

				if actors ~= nil then
					for _, actor in ipairs(actors) do
						if activity.registry.factionOffers[faction].Actor[actor.Actor].Equipment == idealPresetWeaponTypes[presetType] then
							match = actor;
							break;
						end
					end

					if match ~= nil then
						break;
					end
				end
			end

			if match ~= nil then
				activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "Actor"] = match.Actor;
				activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "Faction"] = match.Faction;

				if idealPresetWeaponTypes[presetType] == activity.constants.WeaponTypes.DIGGER and presetType == activity.constants.PresetTypes.ENGINEER then
					local weapons1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.DIGGER, maxTech);

					if weapons1 ~= nil then
						activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "Item" .. 1] = weapons1[1].Item;
						activity.gameState["Participant" .. participant .. "Preset" .. presetType .. "ItemFaction" .. 1] = weapons1[1].Faction;
					end
				end
			end
		end
	else
		for preset = activity.constants.PresetTypes.INFANTRY1, activity.constants.PresetTypes.TURRET do
			local actors, weights = activity.factions.makeListOfMostPowerfulActors(activity, faction, idealPresetActorTypes[preset], maxTech);

			if not actors then
				actors, weights = activity.factions.makeListOfMostPowerfulActors(activity, faction, activity.constants.ActorTypes.LIGHT, maxTech);
			end

			if not actors then
				actors, weights = activity.factions.makeListOfMostPowerfulActors(activity, faction, activity.constants.ActorTypes.HEAVY, maxTech);
			end

			if not actors then
				actors, weights = activity.factions.makeListOfMostPowerfulActors(activity, faction, activity.constants.ActorTypes.ARMOR, maxTech);
			end

			if actors ~= nil then
				local actor = actors[activity.selection.weightedSelection(weights)];
				activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Actor"] = actor.Actor;
				activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Faction"] = actor.Faction;

				if activity.registry.factionOffers[actor.Faction].Actor[actor.Actor].class ~= "ACrab" then
					local weapons1, weights1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, idealPresetWeaponTypes[preset], maxTech);

					if not weapons1 then
						weapons1, weights1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.RIFLE, maxTech);
					end

					if not weapons1 then
						weapons1, weights1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.SHOTGUN, maxTech);
					end

					if not weapons1 then
						weapons1, weights1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.SNIPER, maxTech);
					end

					if not weapons1 then
						weapons1, weights1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.HEAVY, maxTech);
					end

					if not weapons1 then
						weapons1, weights1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.PISTOL, maxTech);
					end

					local weapons2, weights2 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, idealPresetSecondaryTypes[preset], maxTech);

					if not weapons2 then
						weapons2, weights2 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.PISTOL, maxTech);
					end

					if not weapons2 then
						weapons2, weights2 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.DIGGER, maxTech);
					end

					local weapons3, weights3 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, idealPresetTertiaryTypes[preset], maxTech);
					local weap = 1;

					if weapons1 ~= nil then
						local weapon = weapons1[activity.selection.weightedSelection(weights1)];
						activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Item" .. weap] = weapon.Item;
						activity.gameState["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. weap] = weapon.Faction;
						weap = weap + 1;
					end

					if weapons2 ~= nil then
						local weapon = weapons2[activity.selection.weightedSelection(weights2)];
						activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Item" .. weap] = weapon.Item;
						activity.gameState["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. weap] = weapon.Faction;
						weap = weap + 1;
					end

					if weapons3 ~= nil then
						local weapon = weapons3[activity.selection.weightedSelection(weights3)];
						activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Item" .. weap] = weapon.Item;
						activity.gameState["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. weap] = weapon.Faction;
						weap = weap + 1;
					end
				end
			end
		end
	end
end

function Spawning.makeItem(class, preset, module)
	local item = nil;
	class = class or "HDFirearm";

	if class == "HeldDevice" then
		item = module == nil and CreateHeldDevice(preset) or CreateHeldDevice(preset, module);
	elseif class == "HDFirearm" then
		item = module == nil and CreateHDFirearm(preset) or CreateHDFirearm(preset, module);
	elseif class == "TDExplosive" then
		item = module == nil and CreateTDExplosive(preset) or CreateTDExplosive(preset, module);
	elseif class == "ThrownDevice" then
		item = module == nil and CreateThrownDevice(preset) or CreateThrownDevice(preset, module);
	end

	return item;
end

function Spawning.makeActor(activity, class, preset, module, xp, identity, player, prestige, name, limbs)
	local actor = nil;
	class = class or "AHuman";
	preset = preset or "Skeleton";

	if class == "AHuman" then
		actor = module == nil and CreateAHuman(preset) or CreateAHuman(preset, module);
	elseif class == "ACrab" then
		actor = module == nil and CreateACrab(preset) or CreateACrab(preset, module);
	elseif class == "Actor" then
		actor = module == nil and CreateActor(preset) or CreateActor(preset, module);
	elseif class == "ACDropShip" then
		actor = module == nil and CreateACDropShip(preset) or CreateACDropShip(preset, module);
	elseif class == "ACRocket" then
		actor = module == nil and CreateACRocket(preset) or CreateACRocket(preset, module);
	end

	if not actor then
		return nil;
	end

	if limbs then
		activity.units.replaceLimbs(actor, limbs);
	end

	for item in actor.Inventory do
		if item then
			actor:RemoveInventoryItem(item.PresetName);
		end
	end

	xp = tonumber(xp);

	if actor then
		actor.AngularVel = 0;

		if identity then
			actor:SetNumberValue("Identity", tonumber(identity));
		end

		if player then
			actor:SetNumberValue("VW_BrainOfPlayer", tonumber(player));
		end

		if prestige then
			actor:SetNumberValue("VW_Prestige", tonumber(prestige));
		end

		if name and name ~= "" then
			actor:SetStringValue("VW_Name", name);
		end

		if xp then
			actor:SetNumberValue("VW_XP", xp);
			activity.experienceHandler:SetVeterancy(actor, activity.units.getVeterancyFromXP(xp));
		end
	end

	return actor;
end

function Spawning.createTextEffect(text)
	local effect = CreateMOPixel("Text Effect", "VoidWanderers.rte");
	
	effect:SetStringValue("VW_Text", text);

	local significance = math.max(0.001, math.sqrt(FrameMan:CalculateTextWidth(text, false)));

	effect.Lifetime = effect.Lifetime * significance;
	effect.Vel = Vector(0, -2) / significance;

	return effect;
end
-----------------------------------------------------------------------
-- Creates a blueprint for given <faction>.
-- Returns the blueprint, and whether an unlock could be found.
-----------------------------------------------------------------------
function Spawning.createBluePrint(activity, faction)
	local blueprint = CreateHeldDevice("Blueprint", "VoidWanderers.rte");

	local participant = faction or math.random(tonumber(activity.gameState["ActiveCPUs"]));
	local factionName = activity.gameState["Participant" .. participant .. "Faction"];
	local unlock = nil;

	if factionName ~= nil then
		local itemList;
		local contentIndex;

		local entries;
		local faction = activity.factions.getPlayerFaction(activity, participant);
		if math.random() < 0.25 then
			itemList = activity.factions.makeListOfMostPowerfulActors(activity, faction, activity.constants.ActorTypes.ANY, math.abs(tonumber(activity.gameState["Participant" .. participant .. "Reputation"])));
			contentIndex = "Actor";

			entries = activity.registry.factionOffers[factionName].Actor;
		else
			itemList = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.ANY, math.abs(tonumber(activity.gameState["Participant" .. participant .. "Reputation"])));
			contentIndex = "Item";

			entries = activity.registry.factionOffers[factionName].Device;
		end
					
		-- TODO: Do not excuse leaving out class information in public release.
		if itemList ~= nil then
			for _, potentialUnlock in pairs(itemList) do
				local entry = entries[potentialUnlock[contentIndex]];
				local objectClass = entry.class or (contentIndex == "Item" and "HDFirearm" or "AHuman");
				local objectPreset = entry.preset;
				local objectModule = entry.module;
				
				if objectPreset and objectModule ~= "Base.rte" and not activity.factions.isEntityUnlocked(activity, "Blueprint", objectClass, objectPreset, objectModule) then
					unlock = { objectClass, objectPreset, objectModule };
					break;
				end
			end
		end

		if unlock == nil then
			local entry = entries[math.random(#entries)];
			unlock = { entry.class, entry.preset, entry.module };
		end
	end
				
	if unlock ~= nil then
		blueprint:SetStringValue("VW_Text", unlock[2] .. " blueprint unlocked!\\nThe Trade Star will update their catalog shortly.");
		blueprint:SetStringValue("VW_ClassUnlock", unlock[1]);
		blueprint:SetStringValue("VW_PresetUnlock", unlock[2]);
		blueprint:SetStringValue("VW_ModuleUnlock", unlock[3]);
	end
	
	return blueprint;
end
-----------------------------------------------------------------------
-- Creates a blackprint.
-- Returns the blackprint, and whether an unlock was found.
-----------------------------------------------------------------------
function Spawning.createBlackPrint(activity)
	local blackprint = CreateHeldDevice("Blackprint", "VoidWanderers.rte");
	
	local unlock = nil;
	local artifacts = activity.registry.marketOffers[activity.constants.MarketTypes.ARTIFACTS];
	local entries = math.random() < 0.25 and artifacts.Actor or artifacts.Device;
	local entry = entries[math.random(#entries)];

	unlock = { entry.class, entry.preset, entry.module };
				
	if unlock ~= nil then
		blackprint:SetStringValue("VW_Text", unlock[2] .. " blackprint unlocked!\\nThe Black Market will update their catalog shortly.");
		blackprint:SetStringValue("VW_ClassUnlock", unlock[1]);
		blackprint:SetStringValue("VW_PresetUnlock", unlock[2]);
		blackprint:SetStringValue("VW_ModuleUnlock", unlock[3]);
	end
	
	return blackprint;
end

function Spawning.makeUnitWithPreset(activity, participant, preset)
	local actor = nil;
	local offset = Vector();
	local weapon = nil;

	participant = participant or error("No faction of origin specified in Spawning.makeUnitWithPreset.", 2);
	preset = preset or error("No preset specified in Spawning.makeUnitWithPreset.", 2);

	local a = tonumber(activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Actor"]);
	if a ~= nil then
		local f = activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Faction"];
		local reputation = activity.gameState["Participant" .. participant .. "Reputation"];
		local veterancy = 0;
		if reputation then
			reputation = math.abs(tonumber(reputation));
			veterancy = math.min(#activity.units.veterancyThresholds, math.random(0, math.floor(#activity.units.veterancyThresholds * reputation / (#activity.units.veterancyThresholds * activity.constants.ReputationPerDifficulty))));
		end

		local entry = activity.registry.factionOffers[f].Actor[a];
		actor = Spawning.makeActor(activity, entry.class, entry.preset, entry.module, activity.units.veterancyThresholds[veterancy]);
		offset = entry.Offset;

		if actor then
			if actor.ClassName == "AHuman" then
				if veterancy ~= 0 then
					if actor.ModuleID < 10 and math.random() + 0.5 < veterancy / #activity.units.veterancyThresholds then
						activity.units.randomizeLimbs(actor);
					end
				end
				for i = 1, math.ceil(activity.constants.MaxItemsPerPreset * RangeRand(0.5, 1.0)) do
					if activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Item" .. i] ~= nil then
						local w = tonumber(activity.gameState["Participant" .. participant .. "Preset" .. preset .. "Item" .. i]);
						local wf = activity.gameState["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. i];

						local item = activity.registry.factionOffers[wf].Device[w];
						weapon = Spawning.makeItem(item.class, item.preset, item.module);

						if weapon ~= nil then
							actor:AddInventoryItem(weapon);
						end
					end
				end
				if math.random() < 0.5 / (1 + actor.InventorySize) then
					actor:AddInventoryItem(CreateHDFirearm("Medikit", "Base.rte"));
				end
			end
			actor.AIMode = Actor.AIMODE_SENTRY;
		end
	else
		error("No preset " .. preset .. " for specified faction " .. participant .. " in Spawning.makeUnitWithPreset", 2);
	end

	actor = actor or error("No actor produced in Spawning.makeUnitWithPreset", 2);
	return actor, offset;
end

function Spawning.makeUnit(activity, participant)
	local preset = math.random(activity.constants.PresetTypes.ENGINEER);
	return Spawning.makeUnitWithPreset(activity, participant, preset);
end

function Spawning.isClearOfTerrain(point, radius)
	if SceneMan:GetTerrMatter(point.X, point.Y) ~= rte.airID then
		return false;
	end

	for i = 1, 8 do
		local edge = point + Vector(radius * 0.9, 0):RadRotate(math.pi * i / 4);

		if SceneMan:GetTerrMatter(edge.X, edge.Y) ~= rte.airID then
			return false;
		end
	end

	return true;
end

--The distance between a circle and the nearest thing that would collide with it, less than 0 if they overlap.
function Spawning.roomAround(point, radius)
	local room = math.huge;

	--Actors added in this update can't be found by radius until the next.
	for _, objects in ipairs{ MovableMan:GetMOsInRadius(point, radius * 5, Activity.NOTEAM, true), MovableMan.AddedActors } do
		for object in objects do
			if object.GetsHitByMOs then
				room = math.min(room, SceneMan:ShortestDistance(point, object.Pos, true).Magnitude - radius - object.Radius);
			end
		end
	end

	return room;
end

--A random free point standing on the ground in an area, or if it is too crowded for one, the roomiest found.
function Spawning.findFreePoint(area, radius, accepts)
	local roomiest = nil;
	local mostRoom = -math.huge;

	for i = 1, 500 do
		local point = SceneMan:MovePointToGround(area:GetRandomPoint(), radius, 1);

		if area:IsInside(point) and Spawning.isClearOfTerrain(point, radius) and (not accepts or accepts(point)) then
			local room = Spawning.roomAround(point, radius);

			if room >= 0 then
				return point;
			elseif room > mostRoom then
				roomiest, mostRoom = point, room;
			end
		end
	end

	return roomiest or area:GetRandomPoint();
end

return Spawning;
