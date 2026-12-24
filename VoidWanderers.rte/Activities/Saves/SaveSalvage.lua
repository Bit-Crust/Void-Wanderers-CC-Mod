local SaveSalvage = {};

SaveSalvage.limbKeys = {
	AHuman = { FG1 = "FGArm", BG1 = "BGArm", FG2 = "FGLeg", BG2 = "BGLeg", HEAD = "Head", JETPAK = "Jetpack" },
	ACrab = { FG1 = "LeftFGLeg", BG1 = "LeftBGLeg", FG2 = "RightFGLeg", BG2 = "RightBGLeg" },
};

SaveSalvage.brainValues = {
	Level = "VW_BrainLevel",
	Exp = "VW_BrainExperience",
	SkillPoints = "VW_SkillPoints",
	Toughness = "VW_ToughSkill",
	Field = "VW_ShieldSkill",
	Telekinesis = "VW_TelekinesisSkill",
	Scanner = "VW_ScannerSkill",
	Heal = "VW_HealSkill",
	SelfHeal = "VW_SelfHealSkill",
	Fix = "VW_RepairSkill",
	Splitter = "VW_SplitterSkill",
	QuantumCapacity = "VW_QuantumSkill",
	QuantumStorage = "VW_QuantumStorage",
};

--A release did not record who was playing, but gave experience to all of them at once, and everything of a brain that nobody played
--stayed 0. Before any experience was given, whoever had left their brain docked is not known of.
function SaveSalvage.findPlayers(old)
	local players = {};
	local areAllKnown = false;

	for key, value in pairs(old) do
		local player, field = key:match("^Brain(%d)(.+)$");

		if player and value ~= "0" then
			players[tonumber(player) + 1] = true;
			areAllKnown = areAllKnown or field == "Exp" or field == "Level";
		end
	end

	return players, areAllKnown;
end

--What was numbered from one on, under a prefix, up to the first that is missing.
function SaveSalvage.readList(old, prefix)
	local list = {};
	local i = 1;

	while old[prefix .. i .. "Preset"] do
		table.insert(list, {
			Preset = old[prefix .. i .. "Preset"],
			Class = old[prefix .. i .. "Class"],
			Module = old[prefix .. i .. "Module"],
			Count = tonumber(old[prefix .. i .. "Count"]),
		});
		i = i + 1;
	end

	return list;
end

function SaveSalvage.readUnits(old, prefix)
	local units = SaveSalvage.readList(old, prefix);

	for i, unit in ipairs(units) do
		local x, y = tonumber(old[prefix .. i .. "X"]), tonumber(old[prefix .. i .. "Y"]);

		unit.Class = unit.Class or "AHuman";
		unit.Position = x and y and Vector(x, y) or nil;
		unit.Items = SaveSalvage.readList(old, prefix .. i .. "Item");

		for _, field in ipairs{ "XP", "Identity", "Player", "Prestige" } do
			unit[field] = tonumber(old[prefix .. i .. field]);
		end

		unit.Name = old[prefix .. i .. "Name"];

		for oldKey, limbName in pairs(SaveSalvage.limbKeys[unit.Class] or {}) do
			unit[limbName] = old[prefix .. i .. oldKey];
		end
	end

	return units;
end

--Finds the bodies of the players' brains among the crew. The brain robots of older releases were presets of their own, a player's
--each, and later ones were common units with a brain's head, saved without the player they were of.
function SaveSalvage.identifyBrains(activity, old, crew, clones)
	local faction = activity.registry.presets.Faction[old["Player0Faction"]];
	local detachedPlayers = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		detachedPlayers[player + 1] = old["Brain" .. player .. "Detached"] == "True" or nil;
	end

	for _, units in ipairs{ crew, clones } do
		for _, unit in ipairs(units) do
			detachedPlayers[unit.Player or 0] = nil;
		end
	end

	local headSwappedBrains = {};

	for _, unit in ipairs(crew) do
		local player = unit.Preset:match("^RPG Brain Robot LVL%d PLR(%d)$");

		if player then
			local brain = faction and faction.Brain or {};

			for _, limbName in pairs(SaveSalvage.limbKeys[unit.Class] or {}) do
				unit[limbName] = nil;
			end

			unit.Preset = brain.preset;
			unit.Class = brain.class or "AHuman";
			unit.Module = brain.module;
			unit.Player = tonumber(player) + 1;
			detachedPlayers[unit.Player] = nil;
		elseif unit.Head and unit.Head:match("Brainbot RPG Head LVL%d$") then
			unit.Head = nil;
			table.insert(headSwappedBrains, unit);
		end
	end

	for _, unit in ipairs(headSwappedBrains) do
		local player = next(detachedPlayers);

		if player then
			unit.Player = player;
			detachedPlayers[player] = nil;
		end
	end
end

--A brain could be docked, as a jar that was never saved, and what it carried was kept aside until it was given a body again.
function SaveSalvage.readBrains(old, crew, clones)
	local dockedBrains = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local prefix = "Brain" .. player;
		local values = {
			Identity = tonumber(old[prefix .. "Identity"]),
			VW_ScannerEnabled = old[prefix .. "ScannerEnabled"] == "true" and 1 or 0,
			VW_ShieldEnabled = 1,
		};

		for field, name in pairs(SaveSalvage.brainValues) do
			values[name] = tonumber(old[prefix .. field]) or 0;
		end

		local hasBody = false;

		for _, units in ipairs{ crew, clones } do
			for _, unit in ipairs(units) do
				if unit.Player == player + 1 then
					hasBody = true;
					values.Identity = unit.Identity or values.Identity;
					unit.Values = values;
				end
			end
		end

		if not hasBody then
			dockedBrains[player + 1] = { Items = SaveSalvage.readList(old, prefix .. "Item"), Values = values };
		end
	end

	return dockedBrains;
end

--Older releases saved neither turrets nor bombs.
function SaveSalvage.readVessel(activity, old, location)
	local presetId = old["Player0Vessel"];

	if not activity.registry.presets.Vessel[presetId] then
		return nil;
	end

	local x, y = tonumber(old["ShipX"]), tonumber(old["ShipY"]);
	local vessel = activity:makePlayerVessel(presetId, x and y and Vector(x, y) or activity.locations.positionOf(activity, location).Floored);

	for property, stat in pairs(vessel.stats) do
		vessel[property] = tonumber(old["Player0Vessel" .. stat]) or vessel[property];
	end

	--A release saved its turret panel's choice to remove a turret as if it were a stored turret.
	for _, turret in ipairs(SaveSalvage.readList(old, "TurretsStorage")) do
		if turret.Preset ~= "Remove turret" then
			table.insert(vessel.storedTurrets, turret);
		end
	end

	vessel.storedBombs = SaveSalvage.readList(old, "BombsStorage");

	for mount = 1, vessel.turrets do
		local key = "DeployedTurret" .. mount;

		if old[key .. "Preset"] then
			vessel:turretMount(mount).turret = { Preset = old[key .. "Preset"], Class = old[key .. "Class"], Module = old[key .. "Module"] };
		end
	end

	return vessel;
end

--Returns nil for a board that no longer fits what is loaded.
function SaveSalvage.readContracts(activity, old, participants)
	local presets = activity.registry.presets;
	local contracts = {};
	local i = 1;

	while old["Mission" .. i .. "Location"] do
		local prefix = "Mission" .. i;
		local contract = {
			contractor = tonumber(old[prefix .. "SourcePlayer"]),
			target = tonumber(old[prefix .. "TargetPlayer"]),
			mission = old[prefix .. "Type"],
			location = activity.legacyCF.renamedLocations[old[prefix .. "Location"]] or old[prefix .. "Location"],
			difficulty = tonumber(old[prefix .. "Difficulty"]) or 1,
		};

		if not (presets.Location[contract.location] and presets.Mission[contract.mission] and participants[contract.contractor] and participants[contract.target]) then
			return nil;
		end

		table.insert(contracts, contract);
		i = i + 1;
	end

	return #contracts > 0 and contracts or nil;
end

function SaveSalvage.readUnlocks(activity, old)
	local registry = activity.registry;
	local marketTypes = activity.constants.MarketTypes;
	local unlocks = { Blueprint = {}, Blackprint = {}, Quantum = {} };

	local function unlockWherePresetIs(kind, preset, entries)
		for _, entry in ipairs(entries) do
			if entry.preset == preset then
				table.insert(unlocks[kind], { class = entry.class, preset = preset, module = entry.module });
			end
		end
	end

	for key, value in pairs(old) do
		local entityKind, printKind, preset = key:match("^Unlocked(%a%a%a)(%a+print)_(.+)$");
		local list = entityKind == "Act" and "Actor" or "Device";

		if printKind == "Blueprint" then
			for _, offers in pairs(registry.factionOffers) do
				unlockWherePresetIs("Blueprint", preset, offers[list]);
			end
		elseif printKind == "Blackprint" then
			unlockWherePresetIs("Blackprint", preset, registry.marketOffers[marketTypes.ARTIFACTS][list]);
		end

		local quantumID = key:match("^QuantumItemUnlocked_(.+)$");

		--Quantum items were kept by an id of their old script's choosing, or by their preset name alone.
		if quantumID and value == "True" then
			for _, item in ipairs(registry.marketOffers[marketTypes.QUANTUM].Device) do
				if item.preset == quantumID or item.preset == quantumID:match("/(.*)$") then
					table.insert(unlocks.Quantum, { class = item.class, preset = item.preset, module = item.module });
					break;
				end
			end
		end
	end

	return unlocks;
end

--Reads a release's .dat save into the properties of the activity that would play it on. What it had that is not loaded is left out.
function SaveSalvage.salvage(activity, old)
	local presets = activity.registry.presets;
	local salvaged = {
		playTime = tonumber(old["Time"]) or 0,
		Difficulty = tonumber(old["Difficulty"]) or 50,
		playerSkill = tonumber(old["AISkillPlayer"]) or 50,
		cpuSkill = tonumber(old["AISkillCPU"]) or 50,
		playerGold = tonumber(old["Player0Gold"]),
		playerFaction = old["Player0Faction"],
		fogOfWarEnabled = (old["FogOfWar"] or ""):lower() == "true",
		deadPlayers = {},
		isOnMission = false,
		areBrainsOnMission = false,
		contractDifficultyBonus = tonumber(old["MissionDifficultyBonus"]) or 0,
		participants = {},
		locationSecurity = {},
		missionReport = {},
		pirateFees = {},
		blackMarkets = {},
		unlocks = SaveSalvage.readUnlocks(activity, old),
	};

	for i = 1, tonumber(old["ActiveCPUs"]) or 0 do
		salvaged.participants[i] = { faction = old["Player" .. i .. "Faction"], reputation = tonumber(old["Player" .. i .. "Reputation"]) or 0 };
	end

	local planet = activity.legacyCF.renamedPlanets[old["Planet"]] or old["Planet"];

	if presets.Planet[planet] then
		salvaged.planet = planet;

		for property, key in pairs{ location = "Location", destination = "Destination" } do
			local location = activity.legacyCF.renamedLocations[old[key]] or old[key];
			salvaged[property] = presets.Location[location] and location or nil;
		end
	else
		salvaged.planet = presets.Planet[1].id;
	end

	for key, value in pairs(old) do
		local location = key:match("^Security_(.+)$");

		if location then
			salvaged.locationSecurity[activity.legacyCF.renamedLocations[location] or location] = tonumber(value);
		end
	end

	for _, band in ipairs(presets.PirateBand) do
		salvaged.pirateFees[band.id] = tonumber(old["RandomEncounterPIRATE_GENERIC" .. band.Captain .. "Fee"]);
	end

	for i = 1, activity.constants.MaxMissionReportLines do
		local line = old["MissionReport" .. i];

		--The streak itself is not saved.
		salvaged.missionReport[i] = line and line:find("Completion streak") and "Completion streak: 0" or line;
	end

	salvaged.contracts = SaveSalvage.readContracts(activity, old, salvaged.participants);
	salvaged.playerVessel = SaveSalvage.readVessel(activity, old, salvaged.location);

	local crew = SaveSalvage.readUnits(old, "Actor");
	local clones = SaveSalvage.readUnits(old, "ClonesStorage");
	SaveSalvage.identifyBrains(activity, old, crew, clones);

	salvaged.arrivals = {
		crew = crew,
		clones = clones,
		items = SaveSalvage.readList(old, "ItemStorage"),
		brains = SaveSalvage.readBrains(old, crew, clones),
	};

	return salvaged;
end

function SaveSalvage.resume(activity, salvaged)
	for name, value in pairs(salvaged) do
		if name ~= "playTime" then
			activity[name] = value;
		end
	end

	activity.playTimer = Timer();
	activity.playTimer.ElapsedRealTimeS = salvaged.playTime;
	activity.blackMarketTimer = Timer();
	activity.blackMarketTimer.ElapsedSimTimeS = salvaged.playTime;

	if not activity.contracts then
		activity.missionBoard.generateRandomMissions(activity);
	end

	if #activity.economy.getAvailableQuantumItems(activity) == 0 then
		activity.economy.unlockRandomQuantumItems(activity);
	end
end

return SaveSalvage;
