local Factions = {};
-----------------------------------------------------------------------
-- Get the faction of a given participant in this save
-----------------------------------------------------------------------
function Factions.getPlayerFaction(activity, p)
	return activity.GS["Participant" .. p .. "Faction"];
end
-----------------------------------------------------------------------
--	Returns how many science points corresponds to selected difficulty level
-----------------------------------------------------------------------
function Factions.getTechLevelFromDifficulty(activity, faction, difficulty)
	local maxpoints = 0;

	for i = 1, #activity.registry.ItmNames[faction] do
		if activity.registry.ItmUnlockData[faction][i] > maxpoints then
			maxpoints = activity.registry.ItmUnlockData[faction][i];
		end
	end

	for i = 1, #activity.registry.ActNames[faction] do
		if activity.registry.ActUnlockData[faction][i] > maxpoints then
			maxpoints = activity.registry.ActUnlockData[faction][i];
		end
	end

	return math.floor(maxpoints / activity.constants.MaxDifficulty * difficulty);
end
-----------------------------------------------------------------------
-- Create list of weapons of a type sorted by their power.
-----------------------------------------------------------------------
function Factions.makeListOfMostPowerfulWeapons(activity, faction, weaponType, maxTech)
	local weapons, powers = {}, {};

	faction = activity.registry.ItmNames[faction] and faction or error("No faction existing by name " .. tostring(faction), 2);

	-- Filter needed items
	for i = 1, #activity.registry.ItmNames[faction] do
		if
			activity.registry.ItmPowers[faction][i] > 0
			and activity.registry.ItmUnlockData[faction][i] <= maxTech
			and (activity.constants.WeaponTypes.ANY == weaponType or activity.registry.ItmTypes[faction][i] == weaponType)
		then
			table.insert(weapons, { Item = i, Faction = faction });
			table.insert(powers, activity.registry.ItmPowers[faction][i]);
		end
	end

	-- Sort them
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
-----------------------------------------------------------------------
-- Create list of actors of a type sorted by their power.
-----------------------------------------------------------------------
function Factions.makeListOfMostPowerfulActors(activity, faction, actorType, maxTech)
	local actors, powers = {}, {};

	for i = 1, #activity.registry.ActNames[faction] do
		if
			activity.registry.ActPowers[faction][i] > 0
			and activity.registry.ActUnlockData[faction][i] <= maxTech
			and (activity.constants.ActorTypes.ANY == actorType or activity.registry.ActTypes[faction][i] == actorType)
		then
			local actor = { Actor = i, Faction = faction };
			table.insert(actors, actor);
			table.insert(powers, activity.registry.ActPowers[faction][i]);
		end
	end

	-- Sort them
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
-----------------------------------------------------------------------
-- Create list of actors in faction of a type and class.
-----------------------------------------------------------------------
function Factions.makeListOfMostPowerfulActorsOfClass(activity, faction, actorType, actorClass, maxTech)
	local actors = Factions.makeListOfMostPowerfulActors(activity, faction, actorType, maxTech);
	local factionClasses = activity.registry.ActClasses[faction];

	if actors and factionClasses then
		local offset = 0;

		for i = 1, #actors do
			local index = actors[i - offset].Actor;

			if "Any" ~= actorClass and (factionClasses[index] or "AHuman") ~= actorClass then
				table.remove(actors, i - offset);
				offset = offset + 1;
			end
		end

		if #actors == 0 then
			actors = nil;
		end
	end
	
	for i = 1, #actors do
		local index = actors[i].Actor;
	end

	return actors;
end
-----------------------------------------------------------------------
-- Checks if a <preset> from <module> of type <class> has already been unlocked with a <kind>.
-----------------------------------------------------------------------
function Factions.isEntityUnlocked(activity, kind, class, preset, module)
	return (not not activity.GS["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. module]);
end
-----------------------------------------------------------------------
-- Sets if a <preset> from <module> of type <class> has already been unlocked with a <kind>.
-----------------------------------------------------------------------
function Factions.setEntityUnlocked(activity, kind, class, preset, module, unlocked)
	activity.GS["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. module] = unlocked;
end
-----------------------------------------------------------------------
-- Obtains the worst enemy of the player
-----------------------------------------------------------------------
function Factions.getAngriestPlayer(activity)
	local angriest;
	local reputation = 0;

	for i = 1, activity.constants.MaxCPUPlayers do
		if activity.GS["Participant" .. i .. "Active"] == "True" then
			if tonumber(activity.GS["Participant" .. i .. "Reputation"]) < reputation then
				angriest = i;
				reputation = tonumber(activity.GS["Participant" .. i .. "Reputation"]);
			end
		end
	end

	return angriest, reputation;
end
-----------------------------------------------------------------------
--	Searches for given item in all faction files and returns it's factions and index if found
-----------------------------------------------------------------------
function Factions.findItemInFactions(activity, preset, class, module)
	for fact = 1, #activity.registry.Factions do
		local f = activity.registry.Factions[fact];

		for i = 1, #activity.registry.ItmNames[f] do
			if preset == activity.registry.ItmPresets[f][i] then
				if class == activity.registry.ItmClasses[f][i] or (class == "HDFirearm" and activity.registry.ItmClasses[f][i] == nil) then
					if module ~= nil then
						if module:lower() == activity.registry.ItmModules[f][i]:lower() then
							return f, i;
						end
					else
						return f, i;
					end
				end
			end
		end
	end

	return nil, nil;
end
-----------------------------------------------------------------------
--	Searches for given actor in all faction files and returns it's factions and index if found
-----------------------------------------------------------------------
function Factions.findActorInFactions(activity, preset, class, module)
	for fact = 1, #activity.registry.Factions do
		local f = activity.registry.Factions[fact];

		for i = 1, #activity.registry.ActNames[f] do
			if preset == activity.registry.ActPresets[f][i] then
				if class == (activity.registry.ActClasses[f][i] or "AHuman") then
					if module ~= nil then
						if module == activity.registry.ActModules[f][i] then
							return f, i;
						end
					else
						return f, i;
					end
				end
			end
		end
	end

	return nil, nil;
end

return Factions;
