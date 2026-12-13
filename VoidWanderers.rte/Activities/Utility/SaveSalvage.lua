local SaveSalvage = {};

SaveSalvage.limbKeys = {
	AHuman = { FG1 = "FGArm", BG1 = "BGArm", FG2 = "FGLeg", BG2 = "BGLeg", HEAD = "Head", JETPAK = "Jetpack" },
	ACrab = { FG1 = "LeftFGLeg", BG1 = "LeftBGLeg", FG2 = "RightFGLeg", BG2 = "RightBGLeg" },
};

SaveSalvage.oldLimbKeys = { FG1 = true, BG1 = true, FG2 = true, BG2 = true, HEAD = true, JETPAK = true };

function SaveSalvage.isReleaseSave(gameState)
	return gameState["Player0Gold"] ~= nil;
end

function SaveSalvage.salvage(activity, old)
	if not SaveSalvage.isReleaseSave(old) then
		return old;
	end

	local registry = activity.registry;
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
				gameState["Participant" .. index .. rest] = value;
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
				elseif not key:match("^Unlocked%a+print_") and not key:match("^QuantumItemUnlocked_") then
					gameState[key] = value;
				end
			end
		end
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
				fields["Preset"] = registry.BrainPresets[faction];
				fields["Class"] = registry.BrainClasses[faction] or "AHuman";
				fields["Module"] = registry.BrainModules[faction];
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

	local function unlockWherePresetIs(kind, preset, classes, presets, modules, defaultClass)
		for index, candidate in pairs(presets) do
			local class = classes[index] or defaultClass;

			if candidate == preset and class and modules[index] then
				gameState["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. modules[index]] = true;
			end
		end
	end

	for key, value in pairs(old) do
		local blueprintKind, printKind, preset = key:match("^Unlocked(%a%a%a)(%a+print)_(.+)$");

		if printKind == "Blueprint" then
			for _, f in ipairs(registry.Factions) do
				if blueprintKind == "Act" then
					unlockWherePresetIs("Blueprint", preset, registry.ActClasses[f] or {}, registry.ActPresets[f] or {}, registry.ActModules[f] or {}, "AHuman");
				else
					unlockWherePresetIs("Blueprint", preset, registry.ItmClasses[f] or {}, registry.ItmPresets[f] or {}, registry.ItmModules[f] or {}, "HDFirearm");
				end
			end
		elseif printKind == "Blackprint" then
			if blueprintKind == "Act" then
				unlockWherePresetIs("Blackprint", preset, registry.ArtActClasses, registry.ArtActPresets, registry.ArtActModules);
			else
				unlockWherePresetIs("Blackprint", preset, registry.ArtItmClasses, registry.ArtItmPresets, registry.ArtItmModules);
			end
		end

		local quantumID = key:match("^QuantumItemUnlocked_(.+)$");

		--Quantum items were once kept by their preset name alone.
		for _, id in ipairs(quantumID and not registry.QuantumItmPresets[quantumID] and registry.QuantumItems or {}) do
			if registry.QuantumItmPresets[id] == quantumID then
				quantumID = id;
				break;
			end
		end

		if quantumID and value == "True" and registry.QuantumItmPresets[quantumID] then
			local class = registry.QuantumItmClasses[quantumID];
			local module = registry.QuantumItmModules[quantumID];

			if class and module then
				gameState["UnlockedQuantum_" .. class .. "_" .. registry.QuantumItmPresets[quantumID] .. "_" .. module] = true;
			end
		end
	end

	return gameState;
end

return SaveSalvage;
