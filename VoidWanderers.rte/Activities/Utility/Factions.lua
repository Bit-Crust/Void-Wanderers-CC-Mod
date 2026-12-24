local Factions = {};

function Factions.getPlayerFaction(activity, p)
	return activity.gameState["Participant" .. p .. "Faction"];
end

function Factions.getTechLevelFromDifficulty(activity, faction, difficulty)
	local maxpoints = 0;

	for _, entries in ipairs({ activity.registry.factionOffers[faction].Device, activity.registry.factionOffers[faction].Actor }) do
		for _, entry in ipairs(entries) do
			maxpoints = math.max(maxpoints, entry.MinReputation);
		end
	end

	return math.floor(maxpoints / activity.constants.MaxDifficulty * difficulty);
end

function Factions.makeListOfMostPowerfulWeapons(activity, faction, weaponType, maxTech)
	local weapons, powers = {}, {};

	local offers = activity.registry.factionOffers[faction] or error("No faction existing by name " .. tostring(faction), 2);

	for i, item in ipairs(offers.Device) do
		if item.Power > 0 and item.MinReputation <= maxTech and (activity.constants.WeaponTypes.ANY == weaponType or item.Type == weaponType) then
			table.insert(weapons, { Item = i, Faction = faction });
			table.insert(powers, item.Power);
		end
	end

	for j = 1, #weapons - 1 do
		for i = 1, #weapons - j do
			if powers[i] < powers[i + 1] then
				table.insert(weapons, i + 1, table.remove(weapons, i));
				table.insert(powers, i + 1, table.remove(powers, i));
			end
		end
	end

	if #weapons == 0 then
		weapons = nil;
	end

	return weapons, powers;
end

function Factions.makeListOfMostPowerfulActors(activity, faction, actorType, maxTech)
	local actors, powers = {}, {};

	for i, actor in ipairs(activity.registry.factionOffers[faction].Actor) do
		if actor.Power > 0 and actor.MinReputation <= maxTech and (activity.constants.ActorTypes.ANY == actorType or actor.Type == actorType) then
			table.insert(actors, { Actor = i, Faction = faction });
			table.insert(powers, actor.Power);
		end
	end

	for j = 1, #actors - 1 do
		for i = 1, #actors - j do
			if powers[i] < powers[i + 1] then
				table.insert(actors, i + 1, table.remove(actors, i));
				table.insert(powers, i + 1, table.remove(powers, i));
			end
		end
	end

	if #actors == 0 then
		actors = nil;
	end

	return actors, powers;
end

function Factions.makeListOfMostPowerfulActorsOfClass(activity, faction, actorType, actorClass, maxTech)
	local actors = Factions.makeListOfMostPowerfulActors(activity, faction, actorType, maxTech);
	local factionActors = activity.registry.factionOffers[faction].Actor;

	if actors then
		local offset = 0;

		for i = 1, #actors do
			local index = actors[i - offset].Actor;

			if "Any" ~= actorClass and factionActors[index].class ~= actorClass then
				table.remove(actors, i - offset);
				offset = offset + 1;
			end
		end

		if #actors == 0 then
			actors = nil;
		end
	end

	return actors;
end

function Factions.isEntityUnlocked(activity, kind, class, preset, module)
	return (not not activity.gameState["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. module]);
end

function Factions.setEntityUnlocked(activity, kind, class, preset, module, unlocked)
	activity.gameState["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. module] = unlocked;
end

function Factions.getAngriestPlayer(activity)
	local angriest;
	local reputation = 0;

	for i = 1, activity.constants.MaxCPUPlayers do
		if activity.gameState["Participant" .. i .. "Active"] == "True" then
			if tonumber(activity.gameState["Participant" .. i .. "Reputation"]) < reputation then
				angriest = i;
				reputation = tonumber(activity.gameState["Participant" .. i .. "Reputation"]);
			end
		end
	end

	return angriest, reputation;
end

function Factions.findItemInFactions(activity, preset, class, module)
	for _, faction in ipairs(activity.registry.presets.Faction) do
		for i, item in ipairs(activity.registry.factionOffers[faction.id].Device) do
			if preset == item.preset and class == item.class and (module == nil or module:lower() == item.module:lower()) then
				return faction.id, i;
			end
		end
	end

	return nil, nil;
end

function Factions.findActorInFactions(activity, preset, class, module)
	for _, faction in ipairs(activity.registry.presets.Faction) do
		for i, actor in ipairs(activity.registry.factionOffers[faction.id].Actor) do
			if preset == actor.preset and class == actor.class and (module == nil or module == actor.module) then
				return faction.id, i;
			end
		end
	end

	return nil, nil;
end

return Factions;
