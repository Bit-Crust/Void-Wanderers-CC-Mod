local SaveSalvage = {};

SaveSalvage.limbKeys = {
	AHuman = { FG1 = "FGArm", BG1 = "BGArm", FG2 = "FGLeg", BG2 = "BGLeg", HEAD = "Head", JETPAK = "Jetpack" },
	ACrab = { FG1 = "LeftFGLeg", BG1 = "LeftBGLeg", FG2 = "RightFGLeg", BG2 = "RightBGLeg" },
};

SaveSalvage.brainFields = {
	"SkillPoints", "Level", "Toughness",
	"Field", "Telekinesis", "Scanner",
	"Heal", "SelfHeal", "Fix",
	"Splitter", "QuantumStorage", "QuantumCapacity",
	"Exp",
};

SaveSalvage.oldLimbKeys ={ FG1 = true, BG1 = true, FG2 = true, BG2 = true, HEAD = true, JETPAK = true };

function SaveSalvage.isReleaseSave(gameState)
	return gameState["Player0Gold"] ~= nil;
end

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

function SaveSalvage.salvage(activity, old)
	if not SaveSalvage.isReleaseSave(old) then
		return old;
	end

	local registry = activity.registry;
	local marketTypes = activity.constants.MarketTypes;
	local gameState = {};
	local units = {};

	for key, value in pairs(old) do
		local rest = key:match("^Player0(.+)$");
		local index, field;

		if rest then
			gameState["Player" .. rest] = value;
		else
			index, rest = key:match("^Player(%d+)(%a.*)$");

			if index then
				--Presets held indices into the release's lists, which the registry orders differently; they are made anew before every mission.
				if not rest:match("^Preset") then
					gameState["Participant" .. index .. rest] = value;
				end
			else
				local prefix;
				prefix, index, field = key:match("^(Actor)(%d+)(.+)$");

				if not prefix then
					prefix, index, field = key:match("^(ClonesStorage)(%d+)(.+)$");
				end

				if prefix then
					local unitKey = prefix .. index;
					units[unitKey] = units[unitKey] or { prefix = prefix == "Actor" and "Onboard" .. index or unitKey, fields = {} };
					units[unitKey].fields[field] = value;
				elseif not key:match("^Unlocked%a+print_") and not key:match("^QuantumItemUnlocked_") and not key:match("^BlackMarket") then
					gameState[key] = value;
				end
			end
		end
	end

	for _, key in ipairs{ "Location", "Destination" } do
		gameState[key] = activity.legacyCF.renamedLocations[gameState[key]] or gameState[key];
	end

	gameState["Planet"] = activity.legacyCF.renamedPlanets[gameState["Planet"]] or gameState["Planet"];

	--Older releases saved neither turrets nor bombs.
	local vessel = registry.presets.Vessel[gameState["PlayerVessel"]];

	if vessel then
		gameState["PlayerVesselTurrets"] = gameState["PlayerVesselTurrets"] or tostring(vessel.StartTurrets);
		gameState["PlayerVesselTurretStorage"] = gameState["PlayerVesselTurretStorage"] or tostring(vessel.StartTurretStorage);
		gameState["PlayerVesselBombBays"] = gameState["PlayerVesselBombBays"] or tostring(vessel.StartBombBays);
		gameState["PlayerVesselBombStorage"] = gameState["PlayerVesselBombStorage"] or tostring(vessel.StartBombStorage);
	end

	local faction = gameState["PlayerFaction"];
	local detachedPlayers = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if gameState["Brain" .. player .. "Detached"] == "True" then
			detachedPlayers[player + 1] = true;
		end
	end

	local headSwappedBrains = {};

	for _, unit in pairs(units) do
		local fields = unit.fields;
		local preset = fields["Preset"];

		if fields["Player"] then
			detachedPlayers[tonumber(fields["Player"])] = nil;
		end

		if unit.prefix:match("^Onboard") and preset then
			local brainPlayer = preset:match("^RPG Brain Robot LVL%d PLR(%d)$");

			if brainPlayer then
				local brain = registry.presets.Faction[faction] and registry.presets.Faction[faction].Brain or {};
				fields["Preset"] = brain.preset;
				fields["Class"] = brain.class or "AHuman";
				fields["Module"] = brain.module;
				fields["Player"] = tonumber(brainPlayer) + 1;
				detachedPlayers[tonumber(brainPlayer) + 1] = nil;

				for oldLimbKey in pairs(SaveSalvage.oldLimbKeys) do
					fields[oldLimbKey] = nil;
				end
			elseif fields["HEAD"] and fields["HEAD"]:match("Brainbot RPG Head LVL%d$") then
				fields["HEAD"] = nil;
				table.insert(headSwappedBrains, fields);
			end
		end
	end

	for _, fields in ipairs(headSwappedBrains) do
		local player = next(detachedPlayers);

		if player then
			fields["Player"] = player;
			detachedPlayers[player] = nil;
		end
	end

	--A brain could be docked, as a jar that was never saved, and what it carried was kept aside until it was given a body again.
	local hasBody = {};

	for _, unit in pairs(units) do
		hasBody[tonumber(unit.fields["Player"]) or 0] = true;
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local prefix = "Brain" .. player;

		for _, field in ipairs(SaveSalvage.brainFields) do
			gameState[prefix .. field] = gameState[prefix .. field] or 0;
		end

		gameState[prefix .. "Detached"] = nil;
		gameState[prefix .. "ScannerEnabled"] = gameState[prefix .. "ScannerEnabled"] == "true" and "True" or nil;

		if hasBody[player + 1] then
			for i = 1, activity.constants.MaxSavedItemsPerActor do
				gameState[prefix .. "Item" .. i .. "Class"] = nil;
				gameState[prefix .. "Item" .. i .. "Preset"] = nil;
				gameState[prefix .. "Item" .. i .. "Module"] = nil;
			end
		else
			gameState[prefix .. "Unmade"] = "True";
		end
	end

	for _, unit in pairs(units) do
		local limbKeys = SaveSalvage.limbKeys[unit.fields["Class"]] or {};

		for field, value in pairs(unit.fields) do
			if SaveSalvage.oldLimbKeys[field] then
				if limbKeys[field] then
					gameState[unit.prefix .. limbKeys[field]] = value;
				end
			else
				gameState[unit.prefix .. field] = value;
			end
		end
	end

	local function unlockWherePresetIs(kind, preset, entries)
		for _, entry in ipairs(entries) do
			if entry.preset == preset then
				gameState["Unlocked" .. kind .. "_" .. entry.class .. "_" .. preset .. "_" .. entry.module] = true;
			end
		end
	end

	for key, value in pairs(old) do
		local blueprintKind, printKind, preset = key:match("^Unlocked(%a%a%a)(%a+print)_(.+)$");

		if printKind == "Blueprint" then
			for _, offers in pairs(registry.factionOffers) do
				if blueprintKind == "Act" then
					unlockWherePresetIs("Blueprint", preset, offers.Actor);
				else
					unlockWherePresetIs("Blueprint", preset, offers.Device);
				end
			end
		elseif printKind == "Blackprint" then
			if blueprintKind == "Act" then
				unlockWherePresetIs("Blackprint", preset, registry.marketOffers[marketTypes.ARTIFACTS].Actor);
			else
				unlockWherePresetIs("Blackprint", preset, registry.marketOffers[marketTypes.ARTIFACTS].Device);
			end
		end

		local quantumID = key:match("^QuantumItemUnlocked_(.+)$");

		--Quantum items were kept by an id of their old script's choosing, or by their preset name alone.
		if quantumID and value == "True" then
			for _, item in ipairs(registry.marketOffers[marketTypes.QUANTUM].Device) do
				if item.preset == quantumID or item.preset == quantumID:match("/(.*)$") then
					gameState["UnlockedQuantum_" .. item.class .. "_" .. item.preset .. "_" .. item.module] = true;
					break;
				end
			end
		end
	end

	return gameState;
end

return SaveSalvage;
