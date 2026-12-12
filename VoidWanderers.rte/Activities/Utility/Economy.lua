local Economy = {};

function Economy.getPlayerGold(activity)
	return tonumber(activity.GS["PlayerGold"]);
end

function Economy.setPlayerGold(activity, funds)
	activity.GS["PlayerGold"] = math.ceil(funds);
	activity:SetTeamFunds(Economy.getPlayerGold(activity), activity.constants.PlayerTeam);
end

function Economy.changePlayerGold(activity, amount)
	local currentGold = activity:GetTeamFunds(activity.constants.PlayerTeam) + amount;
	Economy.setPlayerGold(activity, currentGold);
	return currentGold;
end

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

function Economy.unlockRandomQuantumItems(activity, count)
	count = count or 1;
	local classes = activity.registry.QuantumItmClasses;
	local presets = activity.registry.QuantumItmPresets;
	local modules = activity.registry.QuantumItmModules;
	local lockedItems = {};

	for _, id in ipairs(activity.registry.QuantumItems) do
		if not activity.factions.isEntityUnlocked(activity, "Quantum", classes[id], presets[id], modules[id]) then
			table.insert(lockedItems, id);
		end
	end

	local list = {};

	for i = 1, math.min(count, #lockedItems) do
		table.insert(list, table.remove(lockedItems, math.random(#lockedItems)));
	end

	for i, qItem in ipairs(list) do
		activity.factions.setEntityUnlocked(activity, "Quantum", classes[qItem], presets[qItem], modules[qItem], true);
	end

	return list;
end

return Economy;
