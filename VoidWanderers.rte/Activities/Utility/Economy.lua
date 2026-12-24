local Economy = {};

function Economy.getPlayerGold(activity)
	return tonumber(activity.gameState["PlayerGold"]);
end

function Economy.setPlayerGold(activity, funds)
	activity.gameState["PlayerGold"] = math.ceil(funds);
	activity:SetTeamFunds(Economy.getPlayerGold(activity), Activity.TEAM_1);
end

function Economy.changePlayerGold(activity, amount)
	local currentGold = activity:GetTeamFunds(Activity.TEAM_1) + amount;
	Economy.setPlayerGold(activity, currentGold);
	return currentGold;
end

function Economy.getAvailableQuantumItems(activity)
	local items = {};

	for _, item in ipairs(activity.registry.marketOffers[activity.constants.MarketTypes.QUANTUM].Device) do
		if activity.factions.isEntityUnlocked(activity, "Quantum", item.class, item.preset, item.module) then
			table.insert(items, item);
		end
	end

	return items;
end

function Economy.getLockedQuantumItems(activity)
	local lockedItems = {};

	for _, item in ipairs(activity.registry.marketOffers[activity.constants.MarketTypes.QUANTUM].Device) do
		if not activity.factions.isEntityUnlocked(activity, "Quantum", item.class, item.preset, item.module) then
			table.insert(lockedItems, item);
		end
	end

	return lockedItems;
end

function Economy.unlockRandomQuantumItems(activity, count)
	local lockedItems = Economy.getLockedQuantumItems(activity);
	local list = {};

	for i = 1, math.min(count or 1, #lockedItems) do
		local item = table.remove(lockedItems, math.random(#lockedItems));
		activity.factions.setEntityUnlocked(activity, "Quantum", item.class, item.preset, item.module, true);
		table.insert(list, item);
	end

	return list;
end

return Economy;
