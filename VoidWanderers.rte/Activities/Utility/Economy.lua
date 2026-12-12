local Economy = {};
-----------------------------------------------------------------------
--	Get the registered amount of gold in the player's ownership
-----------------------------------------------------------------------
function Economy.getPlayerGold(activity)
	return tonumber(activity.GS["PlayerGold"]);
end
-----------------------------------------------------------------------
--	Notify the game state that the player's gold has changed to a particular value
-----------------------------------------------------------------------
function Economy.setPlayerGold(activity, funds)
	activity.GS["PlayerGold"] = math.ceil(funds);
	activity:SetTeamFunds(Economy.getPlayerGold(activity), activity.constants.PlayerTeam);
end
-----------------------------------------------------------------------
--	Notify the game state of a change in player gold
-----------------------------------------------------------------------
function Economy.changePlayerGold(activity, amount)
	local currentGold = activity:GetTeamFunds(activity.constants.PlayerTeam) + amount;
	Economy.setPlayerGold(activity, currentGold);
	return currentGold;
end
-----------------------------------------------------------------------
-- 
-----------------------------------------------------------------------
function Economy.getAvailableQuantumItems(activity)
	local items = {};
	local qItems = activity.registry.QuantumItems;
	local classes = activity.registry.QuantumItmClasses;
	local presets = activity.registry.QuantumItmPresets;
	local modules = activity.registry.QuantumItmModules;
	local prices = activity.registry.QuantumItmPrices;

	for i = 1, #qItems do
		local id = qItems[i];

		if activity.factions.isEntityUnlocked(activity, "Quantum", classes[id], presets[id], modules[id]) then
			table.insert(items, {
				ID = id,
				Class = classes[id],
				Preset = presets[id],
				Module = modules[id],
				Price = prices[id],
			});
		end
	end

	return items;
end
-----------------------------------------------------------------------
-- 
-----------------------------------------------------------------------
function Economy.randomLockedQuantumItems(activity, count)
	local lockedItems = {};
	local qItems = activity.registry.QuantumItems;
	local classes = activity.registry.QuantumItmClasses;
	local presets = activity.registry.QuantumItmPresets;
	local modules = activity.registry.QuantumItmModules;

	for i = 1, #qItems do
		local id = qItems[i];

		if not activity.factions.isEntityUnlocked(activity, "Quantum", classes[id], presets[id], modules[id]) then
			table.insert(lockedItems, id);
		end
	end

	local returnItems = {};

	for i = 1, count do
		table.insert(returnItems, table.remove(lockedItems, math.random(#lockedItems)));
	end

	return returnItems;
end
-----------------------------------------------------------------------
-- 
-----------------------------------------------------------------------
function Economy.unlockRandomQuantumItems(activity, count)
	count = count or 1;
	local classes = activity.registry.QuantumItmClasses;
	local presets = activity.registry.QuantumItmPresets;
	local modules = activity.registry.QuantumItmModules;
	local list = Economy.randomLockedQuantumItems(activity, count);

	for i, qItem in ipairs(list) do
		activity.factions.setEntityUnlocked(activity, "Quantum", classes[qItem], presets[qItem], modules[qItem], true);
	end

	return list;
end

return Economy;
