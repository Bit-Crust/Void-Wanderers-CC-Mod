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
	return SaveSlots.directory .. "/" .. name .. ".ccsave";
end

function SaveSlots.summaryPath(name)
	return SaveSlots.directory .. "/" .. name .. ".txt";
end

function SaveSlots.exists(name)
	return LuaMan:FileExists(SaveSlots.savePath(name));
end

function SaveSlots.remove(name)
	if SaveSlots.exists(name) then
		LuaMan:FileRemove(SaveSlots.savePath(name));
	end

	if LuaMan:FileExists(SaveSlots.summaryPath(name)) then
		LuaMan:FileRemove(SaveSlots.summaryPath(name));
	end
end

function SaveSlots.rename(name, newName)
	if SaveSlots.exists(name) then
		LuaMan:FileRename(SaveSlots.savePath(name), SaveSlots.savePath(newName));
	end

	if LuaMan:FileExists(SaveSlots.summaryPath(name)) then
		LuaMan:FileRename(SaveSlots.summaryPath(name), SaveSlots.summaryPath(newName));
	end
end

--Multiplayer leaves Lua unable to write for the rest of the process, which only trying to tells. Appending nothing to a file
--that is there leaves it as it was.
function SaveSlots.isMultiplayer()
	local isCalled, file = pcall(LuaMan.FileOpen, LuaMan, "VoidWanderers.rte/Index.ini", "a");

	if not isCalled or file < 0 then
		return true;
	end

	LuaMan:FileClose(file);

	return false;
end

function SaveSlots.playerNumbers(activity)
	local numbers = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity:PlayerActive(player) and activity:PlayerHuman(player) then
			table.insert(numbers, player + 1);
		end
	end

	return table.concat(numbers, ", ");
end

--The engine makes no folder of a save's path.
function SaveSlots.save(activity, name)
	if not LuaMan:DirectoryExists(SaveSlots.directory) then
		LuaMan:DirectoryCreate(SaveSlots.directory, true);
	end

	if not ActivityMan:SaveGame("../" .. SaveSlots.directory .. "/" .. name) then
		return false;
	end

	if SaveSlots.isMultiplayer() then
		return true;
	end

	local summary = {
		Name = activity.registry.presets.Faction[activity.playerFaction].FriendlyName,
		Gold = activity.playerGold,
		Time = math.floor(activity.playTimer.ElapsedRealTimeS),
		Planet = activity.planet,
		Hardcore = activity.hardcoreId,
		Players = SaveSlots.playerNumbers(activity),
	};

	for i, module in ipairs(SaveSlots.loadedModules()) do
		summary["Module" .. i] = module;
	end

	activity.dataFiles.writeDataFile(summary, SaveSlots.summaryPath(name));

	return true;
end

function SaveSlots.load(name)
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
		if save.id == activity.hardcoreId and save.slot then
			return save.slot;
		end
	end

	return nil;
end

function SaveSlots.removeHardcore(activity)
	for _, save in ipairs(SaveSlots.hardcoreSaves(activity)) do
		if save.id == activity.hardcoreId then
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
		return SaveSlots.exists(name) and { name = name, text = "MULTIPLAYER GAME" } or nil;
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

	--A loaded game has the players it was saved with, and the engine lets no others in.
	--TODO: For the next release, LoadGame should take the players who are to play the game.
	local isOthers = summary.Players and summary.Players ~= SaveSlots.playerNumbers(activity);

	if isOthers then
		reason = "FOR PLAYER" .. (summary.Players:find(",") and "S " or " ") .. summary.Players .. (reason == "" and "" or ", " .. reason);
	end

	local saved = { name = name, isDangerous = #missing > 0, isOthers = isOthers };

	return SaveSlots.describe(activity, saved, summary.Name or name, reason, summary.Planet, summary.Time, summary.Gold);
end

--A release's .dat save is only ever read, into a campaign that is launched anew.
function SaveSlots.readLegacy(activity, slot)
	local old = activity.dataFiles.readDataFile("VoidWanderers.rte/CampaignData/savegame" .. slot .. ".dat");

	if not old then
		return nil;
	end

	local salvaged = activity.saveSalvage.salvage(activity, old);

	local playerFaction = activity.registry.presets.Faction[salvaged.playerFaction];
	local isBroken = not salvaged.playerGold or not playerFaction or not salvaged.playerVessel;
	local reason = playerFaction and (salvaged.playerVessel and "" or "NO " .. (old["Player0Vessel"] or "VESSEL")) or "NO " .. (salvaged.playerFaction or "FACTION");

	for _, participant in ipairs(salvaged.participants) do
		local faction = activity.registry.presets.Faction[participant.faction];

		if not faction then
			isBroken = true;
			reason = "NO " .. (participant.faction or "FACTION");
		elseif faction.Playable == false then
			isBroken = true;
			reason = participant.faction .. " NOT PLAYABLE";
		end
	end

	reason = reason == "" and "LEGACY" or reason .. ", LEGACY";

	local name = isBroken and ("Broken slot #" .. slot) or playerFaction.FriendlyName;
	local saved = { salvaged = salvaged, isLegacy = true, isDangerous = isBroken };

	return SaveSlots.describe(activity, saved, name, reason, salvaged.planet, salvaged.playTime, salvaged.playerGold);
end

function SaveSlots.read(activity, slot)
	SaveSlots.recover(slot);

	return SaveSlots.readSave(activity, SaveSlots.slotName(slot)) or SaveSlots.readLegacy(activity, slot) or { isEmpty = true, text = "EMPTY" };
end

function SaveSlots.readPending(activity)
	if not SaveSlots.exists(SaveSlots.pendingName) then
		return nil;
	end

	return SaveSlots.readSave(activity, SaveSlots.pendingName);
end

return SaveSlots;
