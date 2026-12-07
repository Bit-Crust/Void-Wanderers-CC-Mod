local Spawning = {};
-----------------------------------------------------------------------
-- Generate a specific brain, with or without weapons
-----------------------------------------------------------------------
function Spawning.makeBrainWithPreset(activity, faction, class, preset, module, giveWeapons)
	local actor = Spawning.makeActor(activity, class, preset, module);

	if actor ~= nil and giveWeapons then
		local weapon = nil;
		local list = activity.registry.PreferedBrainInventory[faction] or { activity.constants.WeaponTypes.RIFLE, activity.constants.WeaponTypes.DIGGER };

		for i = 1, #list do
			local weapons = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, list[i], math.huge);

			if weapons ~= nil then
				local factionIndex = weapons[1].Faction;
				local itemIndex = weapons[1].Item;
				weapon = Spawning.makeItemAtIndex(activity, factionIndex, itemIndex);

				if weapon ~= nil then
					actor:AddInventoryItem(weapon);
				end
			end
		end
	end

	return actor;
end
-----------------------------------------------------------------------
-- Generate an unremarkable brain unit, with or without weapons
-----------------------------------------------------------------------
function Spawning.makeBrain(activity, faction, giveWeapons)
	return Spawning.makeBrainWithPreset(activity, faction, activity.registry.BrainClasses[faction], activity.registry.BrainPresets[faction], activity.registry.BrainModules[faction], giveWeapons ~= false);
end
-----------------------------------------------------------------------
-- Generate a remarkable brain unit, with or without weapons, at specified level
-----------------------------------------------------------------------
function Spawning.makeRPGBrain(activity, faction, giveWeapons, level)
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

			-- If we can buy the one we've picked, do so, record it, subtract the cost, then increment it
			if currentLevel < 5 and pointsAvailable >= cost then
				currentLevel = currentLevel + 1;
				skillset[skillIndex] = currentLevel;
				pointsAvailable = pointsAvailable - cost;
				cost = (currentLevel + 1) * (skillIndex == 1 and 2 or 1);
			end

			-- If we couldn't buy it, or we can't anymore, forget about it going forward
			if currentLevel >= 5 or pointsAvailable < cost then
				table.remove(availableSkills, index);
			end

			-- We're done if everything's off the table
			if #availableSkills == 0 then
				break;
			end
		end
		
		-- We gotta communicate this somehow
		brain:SetNumberValue("VW_PreassignedSkills", 1);
		brain:SetNumberValue("VW_BrainLevel", level);
		brain:SetNumberValue("VW_ToughSkill", skillset[1]);
		brain:SetNumberValue("VW_ShieldSkill", skillset[2]);
		brain:SetNumberValue("VW_TelekenesisSkill", skillset[3]);
		brain:SetNumberValue("VW_RepairSkill", skillset[4]);
		brain:SetNumberValue("VW_HealSkill", skillset[5]);
		brain:SetNumberValue("VW_SelfHealSkill", skillset[6]);
		brain:SetNumberValue("VW_ScannerSkill", skillset[7]);
		brain:SetNumberValue("VW_SplitterSkill", skillset[8]);
		brain:SetNumberValue("VW_QuantumSkill", skillset[9]);

		activity.units.setBrain(brain, true);
	end

	return brain;
end
-----------------------------------------------------------------------
--	Spawns some random infantry of specified faction, tries to spawn AHuman
-----------------------------------------------------------------------
function Spawning.spawnRandomInfantry(activity, team, pos, faction, aimode)
	local actor = nil;
	local weapon = nil;
	local actorCandidateName = nil;
	local weaponCandidateName = nil;

	-- Emergency counter in case we don't have AHumans in factions
	local counter = 0;

	while true do
		actorCandidateName = #activity.registry.ActNames[faction] > 0 and math.random(#activity.registry.ActNames[faction]) or 0;

		if
			(activity.registry.ActClasses[faction][actorCandidateName] == nil
			or activity.registry.ActClasses[faction][actorCandidateName] == "AHuman")
			and activity.registry.ActTypes[faction][actorCandidateName] ~= activity.constants.ActorTypes.ARMOR
			and activity.registry.ActModules[faction][actorCandidateName] ~= "Base.rte"
		then
			break
		end

		-- Break to avoid endless loop
		counter = counter + 1
		if counter > 20 then
			break
		end
	end

	actor = Spawning.makeActor(activity,
		activity.registry.ActClasses[faction][actorCandidateName], 
		activity.registry.ActPresets[faction][actorCandidateName], 
		activity.registry.ActModules[faction][actorCandidateName]
	)

	if actor == nil then
		return nil
	end

	-- Check if this is pre-equipped faction
	if not activity.registry.PreEquippedActors[faction] then
		-- Emergency counter in case we don't have Rifles, Shotguns, or Snipers in faction
		local counter = 0

		while true do
			weaponCandidateName = math.random(#activity.registry.ItmNames[faction])

			if
				activity.registry.ItmTypes[faction][weaponCandidateName] == activity.constants.WeaponTypes.RIFLE
				or activity.registry.ItmTypes[faction][weaponCandidateName] == activity.constants.WeaponTypes.SHOTGUN
				or activity.registry.ItmTypes[faction][weaponCandidateName] == activity.constants.WeaponTypes.SNIPER
			then
				break
			end

			-- Break to avoid endless loop
			counter = counter + 1
			if counter > 20 then
				break
			end
		end

		local item = Spawning.makeItem(
			activity.registry.ItmClasses[faction][weaponCandidateName], 
			activity.registry.ItmPresets[faction][weaponCandidateName], 
			activity.registry.ItmModules[faction][weaponCandidateName]
		)

		if item ~= nil then
			actor:AddInventoryItem(item)
		end
	end

	actor.AIMode = aimode
	actor.Team = team

	if pos ~= nil then
		actor.Pos = pos
		MovableMan:AddActor(actor)
	end

	return actor
end
-----------------------------------------------------------------------
-- Creates units presets for specified AI where activity.GS - activity.GS, participant - player, maxTech - max unlock data
-----------------------------------------------------------------------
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
		activity.constants.WeaponTypes.GREANDE,
		activity.constants.WeaponTypes.GRENADE,
	};

	local faction = activity.factions.getPlayerFaction(activity, participant);

	if activity.registry.PreEquippedActors[faction] then
		-- Fill presets for pre-equipped faction
		for presetType = 1, 10 do
			-- Build a list of acceptable actor types from best to worst as backup
			local potentialActorTypes = {}

			-- First add the ideal actor and weapon types
			potentialActorTypes[1] = idealPresetActorTypes[presetType]
			potentialActorTypes[2] = activity.constants.ActorTypes.HEAVY
			potentialActorTypes[3] = activity.constants.ActorTypes.LIGHT
			potentialActorTypes[4] = activity.constants.ActorTypes.ARMOR
			
			-- Select a suitable actor based on his equipment class
			local match = nil

			for _, actorType in ipairs(potentialActorTypes) do
				local actors = activity.factions.makeListOfMostPowerfulActors(activity, faction, actorType, maxTech)

				if actors ~= nil then
					for _, actor in ipairs(actors) do
						if activity.registry.EquipmentTypes[faction][actor.Actor] == idealPresetWeaponTypes[presetType] then
							match = actor
							break
						end
					end

					if match ~= nil then
						break
					end
				end
			end

			if match ~= nil then
				activity.GS["Participant" .. participant .. "Preset" .. presetType .. "Actor"] = match.Actor
				activity.GS["Participant" .. participant .. "Preset" .. presetType .. "Faction"] = match.Faction

				--Reset all weapons
				for j = 1, activity.constants.MaxItemsPerPreset do
					activity.GS["Participant" .. participant .. "Preset" .. presetType .. "Item" .. j] = nil
					activity.GS["Participant" .. participant .. "Preset" .. presetType .. "ItemFaction" .. j] = nil
				end

				-- If we didn't find a suitable engineer unit then try give digger to engineer preset
				if idealPresetWeaponTypes[presetType] == activity.constants.WeaponTypes.DIGGER and presetType == activity.constants.PresetTypes.ENGINEER then
					local weapons1 = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.DIGGER, maxTech)

					if weapons1 ~= nil then
						activity.GS["Participant" .. participant .. "Preset" .. presetType .. "Item" .. 1] = weapons1[1].Item
						activity.GS["Participant" .. participant .. "Preset" .. presetType .. "ItemFaction" .. 1] = weapons1[1].Faction
					end
				end
			end
		end
	else
		for preset = activity.constants.PresetTypes.INFANTRY1, activity.constants.PresetTypes.DEFENDER do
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
				activity.GS["Participant" .. participant .. "Preset" .. preset .. "Actor"] = actor.Actor;
				activity.GS["Participant" .. participant .. "Preset" .. preset .. "Faction"] = actor.Faction;

				if activity.registry.ActClasses[actor.Faction][actor.Actor] ~= "ACrab" then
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
						activity.GS["Participant" .. participant .. "Preset" .. preset .. "Item" .. weap] = weapon.Item;
						activity.GS["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. weap] = weapon.Faction;
						weap = weap + 1;
					end

					if weapons2 ~= nil then
						local weapon = weapons2[activity.selection.weightedSelection(weights2)];
						activity.GS["Participant" .. participant .. "Preset" .. preset .. "Item" .. weap] = weapon.Item;
						activity.GS["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. weap] = weapon.Faction;
						weap = weap + 1;
					end

					if weapons3 ~= nil then
						local weapon = weapons3[activity.selection.weightedSelection(weights3)];
						activity.GS["Participant" .. participant .. "Preset" .. preset .. "Item" .. weap] = weapon.Item;
						activity.GS["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. weap] = weapon.Faction;
						weap = weap + 1;
					end
				end
			end
		end
	end
end
-----------------------------------------------------------------------
-- Make item of specified preset, module and class
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
-- Make item of specified faction and index
-----------------------------------------------------------------------
function Spawning.makeItemAtIndex(activity, faction, index)
	return Spawning.makeItem(activity.registry.ItmClasses[faction][index], activity.registry.ItmPresets[faction][index], activity.registry.ItmModules[faction][index]);
end
-----------------------------------------------------------------------
-- Make actor of specified preset, class, module, rank, identity, and player, and prestige, name, and limbs, wow
-----------------------------------------------------------------------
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
			local rank = activity.units.getRankFromXP(xp);
			actor:SetNumberValue("VW_Rank", rank);
			local prestige = actor:GetNumberValue("VW_Prestige");
			activity.units.buffActor(actor, 1 + (rank + math.sqrt(prestige)) * 0.1 * math.sqrt(prestige * 0.1 + 1));
		end
	end

	return actor;
end
-----------------------------------------------------------------------
-- Create a generic text effect
-----------------------------------------------------------------------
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
	local blueprint = CreateHeldDevice("Blueprint", activity.constants.ModuleName);

	-- Spec ops carries their own data, or your data, or someone's data, anyhow
	local participant = faction or math.random(tonumber(activity.GS["ActiveCPUs"]));
	local factionName = activity.GS["Participant" .. participant .. "Faction"];
	local unlock = nil;

	-- If we've got a faction, look for items or actors.
	-- If the data owner has a strong enough opinion of us we can have anything.
	-- In the other case, pick something, doesn't have to be valid.
	if factionName ~= nil then
		-- What we're pulling from, and what we're pulling from it.
		local itemList;
		local contentIndex;

		local classes, presets, modules;
		local faction = activity.factions.getPlayerFaction(activity, participant)
		-- Look for actors sometimes, but usually just items.
		if math.random() < 0.25 then
			itemList = activity.factions.makeListOfMostPowerfulActors(activity, faction, activity.constants.ActorTypes.ANY, math.abs(tonumber(activity.GS["Participant" .. participant .. "Reputation"])));
			contentIndex = "Actor";

			classes = activity.registry.ActClasses[factionName];
			presets = activity.registry.ActPresets[factionName];
			modules = activity.registry.ActModules[factionName];
		else
			itemList = activity.factions.makeListOfMostPowerfulWeapons(activity, faction, activity.constants.WeaponTypes.ANY, math.abs(tonumber(activity.GS["Participant" .. participant .. "Reputation"])));
			contentIndex = "Item";

			classes = activity.registry.ItmClasses[factionName];
			presets = activity.registry.ItmPresets[factionName];
			modules = activity.registry.ItmModules[factionName];
		end
					
		-- Check the item list.
		-- TODO: Do not excuse leaving out class information in public release.
		if itemList ~= nil then
			for _, potentialUnlock in pairs(itemList) do
				local objectClass = classes[potentialUnlock[contentIndex]] or (contentIndex == "Item" and "HDFirearm" or "AHuman");
				local objectPreset = presets[potentialUnlock[contentIndex]];
				local objectModule = modules[potentialUnlock[contentIndex]];
				
				if objectPreset and objectModule ~= "Base.rte" and not activity.factions.isEntityUnlocked(activity, "Blueprint", objectClass, objectPreset, objectModule) then
					unlock = { objectClass, objectPreset, objectModule };
					break;
				end
			end
		end

		-- Do a random pull as backup.
		if unlock == nil then
			local index = math.random(#presets);
			local objectClass = classes[index];
			local objectPreset = presets[index];
			local objectModule = modules[index];
			unlock = { objectClass, objectPreset, objectModule };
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
	local blackprint = CreateHeldDevice("Blueprint", activity.constants.ModuleName);
	
	local unlock = nil;
	local classes, presets, modules;

	if math.random() < 0.25 then
		classes = activity.registry.ArtActClasses;
		presets = activity.registry.ArtActPresets;
		modules = activity.registry.ArtActModules;
	else
		classes = activity.registry.ArtItmClasses;
		presets = activity.registry.ArtItmPresets;
		modules = activity.registry.ArtItmModules;
	end

	local index = math.random(#presets);
	local objectClass = classes[index];
	local objectPreset = presets[index];
	local objectModule = modules[index];

	unlock = { objectClass, objectPreset, objectModule };
				
	if unlock ~= nil then
		blackprint:SetStringValue("VW_Text", unlock[2] .. " blackprint unlocked!\nThe Black Market will update their catalog shortly.");
		blackprint:SetStringValue("VW_ClassUnlock", unlock[1]);
		blackprint:SetStringValue("VW_PresetUnlock", unlock[2]);
		blackprint:SetStringValue("VW_ModuleUnlock", unlock[3]);
	end
	
	return blackprint;
end
-----------------------------------------------------------------------
-- Makes a unit of specified preset for participant faction specified using given activity.GS
-----------------------------------------------------------------------
function Spawning.makeUnitWithPreset(activity, participant, preset)
	local actor = nil;
	local offset = Vector();
	local weapon = nil;

	participant = participant or error("No faction of origin specified in Spawning.makeUnitWithPreset.", 2);
	preset = preset or error("No preset specified in Spawning.makeUnitWithPreset.", 2);

	local a = tonumber(activity.GS["Participant" .. participant .. "Preset" .. preset .. "Actor"])
	if a ~= nil then
		local f = activity.GS["Participant" .. participant .. "Preset" .. preset .. "Faction"]
		local reputation = activity.GS["Participant" .. participant .. "Reputation"]
		local setRank = 0
		if reputation then
			reputation = math.abs(tonumber(reputation))
			setRank = math.min(#activity.units.ranks, math.random(0, math.floor(#activity.units.ranks * reputation / (#activity.units.ranks * activity.constants.ReputationPerDifficulty))))
		end

		actor = Spawning.makeActor(activity, activity.registry.ActClasses[f][a], activity.registry.ActPresets[f][a], activity.registry.ActModules[f][a], activity.units.ranks[setRank])

		if activity.registry.ActOffsets[f][a] then
			offset = activity.registry.ActOffsets[f][a]
		end

		if actor then
			-- Give weapons to human actors
			if actor.ClassName == "AHuman" then
				if setRank ~= 0 then
					if actor.ModuleID < 10 and math.random() + 0.5 < setRank / #activity.units.ranks then
						activity.units.randomizeLimbs(actor)
					end
				end
				for i = 1, math.ceil(activity.constants.MaxItemsPerPreset * RangeRand(0.5, 1.0)) do
					if activity.GS["Participant" .. participant .. "Preset" .. preset .. "Item" .. i] ~= nil then
						local w = tonumber(activity.GS["Participant" .. participant .. "Preset" .. preset .. "Item" .. i])
						local wf = activity.GS["Participant" .. participant .. "Preset" .. preset .. "ItemFaction" .. i]

						weapon = Spawning.makeItem(activity.registry.ItmClasses[wf][w], activity.registry.ItmPresets[wf][w], activity.registry.ItmModules[wf][w])

						if weapon ~= nil then
							actor:AddInventoryItem(weapon)
						end
					end
				end
				if math.random() < 0.5 / (1 + actor.InventorySize) then
					actor:AddInventoryItem(CreateHDFirearm("Medikit", "Base.rte"))
				end
			end
			-- Set default AI mode
			actor.AIMode = Actor.AIMODE_SENTRY
		end
	else
		error("No preset " .. preset .. " for specified faction " .. participant .. " in Spawning.makeUnitWithPreset", 2);
	end

	actor = actor or error("No actor produced in Spawning.makeUnitWithPreset", 2);
	return actor, offset
end
-----------------------------------------------------------------------
-- Creates a unit of any variety from the participant faction specified
-----------------------------------------------------------------------
function Spawning.makeUnit(activity, participant)
	local preset = math.random(activity.constants.PresetTypes.ENGINEER);
	return Spawning.makeUnitWithPreset(activity, participant, preset);
end

return Spawning;
