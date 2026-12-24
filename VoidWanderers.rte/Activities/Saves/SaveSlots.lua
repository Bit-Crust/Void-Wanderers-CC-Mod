local SaveSlots = {};

--The engine saves games only in UserSavedGames.rte, every folder of which the pause menu lists as a save of its own, but it puts the
--name it is given after that module's path unchecked, so a name that climbs out of it keeps the game here, where neither the pause
--menu nor conquest looks.
--TODO: For the next release, SaveGame and LoadGame should take the module a game is kept in.
SaveSlots.directory = "UserSavesConquest.rte/Void Wanderers";
SaveSlots.pendingName = "Pending";

function SaveSlots.slotName(slot)
	return "Slot " .. slot;
end

function SaveSlots.loadedModules()
	local modules = {};

	for id = 0, PresetMan:GetTotalModuleCount() - 1 do
		local module = PresetMan:GetDataModule(id);

		if module then
			table.insert(modules, module.FileName);
		end
	end

	return modules;
end

function SaveSlots.savePath(name)
	return SaveSlots.directory .. "/" .. name;
end

function SaveSlots.summaryPath(name)
	return SaveSlots.directory .. "/" .. name .. ".txt";
end

function SaveSlots.exists(name)
	return LuaMan:DirectoryExists(SaveSlots.savePath(name));
end

function SaveSlots.remove(name)
	if SaveSlots.exists(name) then
		LuaMan:DirectoryRemove(SaveSlots.savePath(name), true);
	end

	if LuaMan:FileExists(SaveSlots.summaryPath(name)) then
		LuaMan:FileRemove(SaveSlots.summaryPath(name));
	end
end

function SaveSlots.rename(name, newName)
	if SaveSlots.exists(name) then
		LuaMan:DirectoryRename(SaveSlots.savePath(name), SaveSlots.savePath(newName));
	end

	if LuaMan:FileExists(SaveSlots.summaryPath(name)) then
		LuaMan:FileRename(SaveSlots.summaryPath(name), SaveSlots.summaryPath(newName));
	end
end

--The engine makes only the last folder of a save's path.
function SaveSlots.save(activity, name)
	if not LuaMan:DirectoryExists(SaveSlots.directory) then
		LuaMan:DirectoryCreate(SaveSlots.directory, true);
	end

	if not ActivityMan:SaveGame("../" .. SaveSlots.directory .. "/" .. name) then
		return false;
	end

	local summary = {
		Name = activity.registry.presets.Faction[activity.gameState["PlayerFaction"]].FriendlyName,
		Gold = activity.gameState["PlayerGold"],
		Time = math.floor(activity.gameState["PlayTimer"].ElapsedRealTimeS),
		Planet = activity.gameState["Planet"],
		Hardcore = activity.gameState["Hardcore"],
	};

	for i, module in ipairs(SaveSlots.loadedModules()) do
		summary["Module" .. i] = module;
	end

	activity.dataFiles.writeDataFile(summary, SaveSlots.summaryPath(name));

	return true;
end

--The engine lists the files there are when it starts, and takes a path that is not on the list, as none that climbs is, for missing
--unless its file was written to since, which ends the game. Writing a file's first character over itself makes it so.
--TODO: For the next release, System::PathExistsCaseSensitive should resolve a path before looking for it.
function SaveSlots.renewFiles(name)
	for fileName in LuaMan:GetFileList(PresetMan:GetFullModulePath(SaveSlots.savePath(name))) do
		local path = SaveSlots.savePath(name) .. "/" .. fileName;
		local file = LuaMan:FileOpen(path, "r");
		local firstCharacter = LuaMan:FileReadLine(file):sub(1, 1);
		LuaMan:FileClose(file);

		file = LuaMan:FileOpen(path, "r+");
		LuaMan:FileWriteLine(file, firstCharacter);
		LuaMan:FileClose(file);
	end
end

function SaveSlots.load(name)
	SaveSlots.renewFiles(name);

	return ActivityMan:LoadGame("../" .. SaveSlots.directory .. "/" .. name);
end

--A slot's former save is set aside while the new one is made, and kept only if the new one has no summary.
function SaveSlots.writeSlot(activity, slot)
	SaveSlots.recover(slot);
	SaveSlots.rename(SaveSlots.slotName(slot), SaveSlots.slotName(slot) .. " Replaced");

	local isSaved = SaveSlots.save(activity, SaveSlots.slotName(slot));

	if not isSaved then
		ConsoleMan:PrintString("ERROR: Void Wanderers failed to save to " .. SaveSlots.slotName(slot));
	end

	SaveSlots.recover(slot);

	return isSaved;
end

function SaveSlots.recover(slot)
	local slotName = SaveSlots.slotName(slot);
	local replacedName = slotName .. " Replaced";

	if not SaveSlots.exists(replacedName) and not LuaMan:FileExists(SaveSlots.summaryPath(replacedName)) then
		return;
	end

	if LuaMan:FileExists(SaveSlots.summaryPath(slotName)) then
		SaveSlots.remove(replacedName);
	else
		SaveSlots.remove(slotName);
		SaveSlots.rename(replacedName, slotName);
	end
end

function SaveSlots.hardcoreSaves(activity)
	local saves = {};

	local function addIfHardcore(name, slot)
		local summary = activity.dataFiles.readDataFile(SaveSlots.summaryPath(name));

		if summary and summary.Hardcore then
			table.insert(saves, { id = summary.Hardcore, name = name, slot = slot });
		end
	end

	for slot = 1, activity.constants.MaxSaveGames do
		SaveSlots.recover(slot);
		addIfHardcore(SaveSlots.slotName(slot), slot);
	end

	addIfHardcore(SaveSlots.pendingName);

	return saves;
end

--The engine seeds its random numbers alike at every launch, so a hardcore game is told from others by a number none of their saves has.
function SaveSlots.unusedHardcoreId(activity)
	local used = {};

	for _, save in ipairs(SaveSlots.hardcoreSaves(activity)) do
		used[save.id] = true;
	end

	local id = 1;

	while used[tostring(id)] do
		id = id + 1;
	end

	return tostring(id);
end

function SaveSlots.hardcoreSlot(activity)
	for _, save in ipairs(SaveSlots.hardcoreSaves(activity)) do
		if save.id == activity.gameState["Hardcore"] and save.slot then
			return save.slot;
		end
	end

	return nil;
end

function SaveSlots.removeHardcore(activity)
	for _, save in ipairs(SaveSlots.hardcoreSaves(activity)) do
		if save.id == activity.gameState["Hardcore"] then
			SaveSlots.remove(save.name);
		end
	end
end

function SaveSlots.describe(activity, saved, name, reason, planet, time, gold)
	saved.text = name .. "\n" .. reason
		.. "\n" .. (activity.registry.presets.Planet[planet] and activity.registry.presets.Planet[planet].FriendlyName or planet or "N/A")
		.. "\n" .. activity.formatting.convertTimeToString(tonumber(time) or 0)
		.. "\n" .. "\198 " .. (gold or "NaN") .. " oz";
	saved.palettes = (saved.isDangerous or saved.isOthers) and activity.drawing.menuDangerPalette or saved.isLegacy and activity.drawing.menuLegacyPalette or nil;

	return saved;
end

function SaveSlots.readSave(activity, name)
	local summary = activity.dataFiles.readDataFile(SaveSlots.summaryPath(name));

	if not summary then
		return nil;
	end

	local loaded = {};

	for _, module in ipairs(SaveSlots.loadedModules()) do
		loaded[module] = true;
	end

	local missing = {};
	local i = 1;

	while summary["Module" .. i] do
		if not loaded[summary["Module" .. i]] then
			table.insert(missing, summary["Module" .. i]);
		end

		i = i + 1;
	end

	local reason = "";

	if #missing > 0 then
		reason = "NO " .. missing[1] .. (#missing > 1 and (" +" .. (#missing - 1)) or "");
	end

	if summary.Hardcore then
		reason = reason == "" and "HARDCORE" or reason .. ", HARDCORE";
	end

	local saved = { name = name, isDangerous = #missing > 0 };

	return SaveSlots.describe(activity, saved, summary.Name or name, reason, summary.Planet, summary.Time, summary.Gold);
end

--A release's .dat save is only ever read, into a game state from which a game is launched anew.
function SaveSlots.readLegacy(activity, slot)
	local gameState = activity.dataFiles.readDataFile("VoidWanderers.rte/CampaignData/savegame" .. slot .. ".dat");

	if not gameState then
		return nil;
	end

	local players, areAllKnown = activity.saveSalvage.findPlayers(gameState);
	gameState = activity.saveSalvage.salvage(activity, gameState);

	local isPlayersOwn = true;
	local playerNumbers = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local isPlaying = activity:PlayerActive(player) and activity:PlayerHuman(player);

		if players[player + 1] then
			table.insert(playerNumbers, player + 1);
			isPlayersOwn = isPlayersOwn and isPlaying;
		elseif areAllKnown then
			isPlayersOwn = isPlayersOwn and not isPlaying;
		end
	end

	local playerFaction = activity.registry.presets.Faction[gameState["PlayerFaction"] or ""];
	local isBroken = not gameState["PlayerGold"] or not playerFaction;
	local reason = playerFaction and "" or "NO " .. (gameState["PlayerFaction"] or "FACTION");

	for j = 1, activity.constants.MaxCPUPlayers do
		if gameState["Participant" .. j .. "Active"] == "True" then
			local faction = gameState["Participant" .. j .. "Faction"];

			if faction == nil then
				isBroken = true;
				break;
			elseif activity.registry.presets.Faction[faction] == nil then
				isBroken = true;
				reason = "NO " .. faction;
			elseif activity.registry.presets.Faction[faction].Playable == false then
				isBroken = true;
				reason = faction .. " NOT PLAYABLE";
			end
		end
	end

	reason = reason == "" and "LEGACY" or reason .. ", LEGACY";

	if not isPlayersOwn then
		reason = "LEGACY, FOR PLAYER" .. (#playerNumbers > 1 and "S " or " ") .. table.concat(playerNumbers, ", ");
	end

	local name = isBroken and ("Broken slot #" .. slot) or playerFaction.FriendlyName;
	local saved = { gameState = gameState, isLegacy = true, isDangerous = isBroken, isOthers = not isPlayersOwn };

	return SaveSlots.describe(activity, saved, name, reason, gameState["Planet"], gameState.Time, gameState["PlayerGold"]);
end

function SaveSlots.read(activity, slot)
	SaveSlots.recover(slot);

	return SaveSlots.readSave(activity, SaveSlots.slotName(slot)) or SaveSlots.readLegacy(activity, slot) or { isEmpty = true, text = "EMPTY" };
end

function SaveSlots.readPending(activity)
	if not SaveSlots.exists(SaveSlots.pendingName) then
		return nil;
	end

	return SaveSlots.readSave(activity, SaveSlots.pendingName) or { name = SaveSlots.pendingName, isDangerous = true, text = "No summary" };
end

return SaveSlots;
