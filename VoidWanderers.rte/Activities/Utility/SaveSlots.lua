local SaveSlots = {};

--The engine saves games only in UserSavedGames.rte, every folder of which the pause menu lists as a save of its own, but it puts the
--name it is given after that module's path unchecked, so a name that climbs out of it keeps the game here, where neither the pause
--menu nor conquest looks.
--TODO: For the next release, SaveGame and LoadGame should take the module a game is kept in.
SaveSlots.directory = "UserSavesConquest.rte/Void Wanderers";
SaveSlots.pendingName = "Pending";
SaveSlots.summaryFileName = "Summary.txt";

function SaveSlots.slotName(slot)
	return "Slot " .. slot;
end

--The engine makes only the last folder of a save's path.
function SaveSlots.save(name)
	if not LuaMan:DirectoryExists(SaveSlots.directory) then
		LuaMan:DirectoryCreate(SaveSlots.directory, true);
	end

	return ActivityMan:SaveGame("../" .. SaveSlots.directory .. "/" .. name);
end

function SaveSlots.load(name)
	return ActivityMan:LoadGame("../" .. SaveSlots.directory .. "/" .. name);
end

--A slot's former save is set aside while the new one is made, and kept only if the new one has no summary.
function SaveSlots.writeSlot(activity, slot)
	SaveSlots.recover(slot);

	local slotPath = SaveSlots.directory .. "/" .. SaveSlots.slotName(slot);

	if LuaMan:DirectoryExists(slotPath) then
		LuaMan:DirectoryRename(slotPath, slotPath .. " Replaced");
	end

	if SaveSlots.save(SaveSlots.slotName(slot)) then
		activity.dataFiles.writeDataFile(activity.GS, slotPath .. "/" .. SaveSlots.summaryFileName);
	else
		ConsoleMan:PrintString("ERROR: Void Wanderers failed to save to " .. SaveSlots.slotName(slot));
	end

	SaveSlots.recover(slot);
end

function SaveSlots.recover(slot)
	local slotPath = SaveSlots.directory .. "/" .. SaveSlots.slotName(slot);
	local replacedPath = slotPath .. " Replaced";

	if not LuaMan:DirectoryExists(replacedPath) then
		return;
	end

	if LuaMan:FileExists(slotPath .. "/" .. SaveSlots.summaryFileName) then
		LuaMan:DirectoryRemove(replacedPath, true);
	else
		if LuaMan:DirectoryExists(slotPath) then
			LuaMan:DirectoryRemove(slotPath, true);
		end

		LuaMan:DirectoryRename(replacedPath, slotPath);
	end
end

--A slot holds a game saved by the engine, summarized by its GS, or else may hold a release's .dat save, which is only ever read.
function SaveSlots.read(activity, slot)
	SaveSlots.recover(slot);

	local gameState = activity.dataFiles.readDataFile(SaveSlots.directory .. "/" .. SaveSlots.slotName(slot) .. "/" .. SaveSlots.summaryFileName);
	local isLegacy = gameState == nil;

	if isLegacy then
		gameState = activity.dataFiles.readDataFile("Mods/VoidWanderers.rte/CampaignData/savegame" .. slot .. ".dat");
	end

	if not gameState then
		return { text = "EMPTY" };
	end

	gameState = activity.saveSalvage.salvage(activity, gameState);

	local isBroken = not gameState["PlayerGold"];
	local reason = "";

	for j = 1, activity.constants.MaxCPUPlayers do
		if gameState["Participant" .. j .. "Active"] == "True" then
			local faction = gameState["Participant" .. j .. "Faction"];

			if faction == nil then
				isBroken = true;
				break;
			elseif activity.registry.FactionNames[faction] == nil then
				isBroken = true;
				reason = "NO " .. faction;
			elseif activity.registry.FactionPlayable[faction] == false then
				isBroken = true;
				reason = faction .. " NOT PLAYABLE";
			end
		end
	end

	if isLegacy then
		reason = reason == "" and "LEGACY" or reason .. ", LEGACY";
	end

	local text = isBroken and ("Broken slot #" .. slot) or activity.registry.FactionNames[gameState["PlayerFaction"]];
	text = text .. "\n" .. reason;
	text = text .. "\n" .. (activity.registry.PlanetName[gameState["Planet"] or ""] or "N/A");
	text = text .. "\n" .. activity.formatting.convertTimeToString(tonumber(gameState.Time) or 0);
	text = text .. "\n" .. "\198 " .. (gameState["PlayerGold"] or "NaN") .. " oz";

	return { gameState = gameState, isLegacy = isLegacy, isBroken = isBroken, text = text };
end

return SaveSlots;
