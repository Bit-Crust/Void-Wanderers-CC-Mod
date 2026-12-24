local Storage = {};
-----------------------------------------------------------------------
--	Returns sorted array of stored items, counted by preset. If makefilters is true, then
--	it will also return additional array with filtered items
-----------------------------------------------------------------------
function Storage.getStorageArray(activity, makefilters)
	local arr = {};

	for item in Storage.getItemStore(activity).Inventory do
		Storage.putItemToStorageArray(arr, item.PresetName, item.ClassName, item.ModuleName);
	end

	for i = 1, #arr do
		for j = 1, #arr - 1 do
			if arr[j].Preset > arr[j + 1].Preset then
				local c = arr[j + 1];
				arr[j + 1] = arr[j];
				arr[j] = c;
			end
		end
	end

	local arr2;
	if makefilters then
		arr2 = {};

		arr2[-1] = {};
		arr2[-2] = {};
		arr2[-3] = {};
		arr2[activity.constants.WeaponTypes.PISTOL] = {};
		arr2[activity.constants.WeaponTypes.RIFLE] = {};
		arr2[activity.constants.WeaponTypes.SHOTGUN] = {};
		arr2[activity.constants.WeaponTypes.SNIPER] = {};
		arr2[activity.constants.WeaponTypes.HEAVY] = {};
		arr2[activity.constants.WeaponTypes.SHIELD] = {};
		arr2[activity.constants.WeaponTypes.DIGGER] = {};
		arr2[activity.constants.WeaponTypes.GRENADE] = {};
		arr2[activity.constants.WeaponTypes.TOOL] = {};
		arr2[activity.constants.WeaponTypes.BOMB] = {};

		for itm = 1, #arr do
			local f, i = activity.factions.findItemInFactions(activity, arr[itm].Preset, arr[itm].Class, arr[itm].Module);

			local indx = #arr2[-1] + 1;
			arr2[-1][indx] = itm;

			local indx = #arr2[-3] + 1;
			arr2[-3][indx] = itm;

			if f and i then
				local itemType = activity.registry.factionOffers[f].Device[i].Type;
				arr2[itemType][#arr2[itemType] + 1] = itm;
			else
				local indx = #arr2[-2] + 1;
				arr2[-2][indx] = itm;
			end
		end
	end

	return arr, arr2;
end

function Storage.findStore(activity, panelName, presetName)
	local handle = activity.panels and activity.panels[panelName].actor;
	local panelActor = handle and handle:actor();

	if panelActor then
		return panelActor;
	end

	if activity.offSceneHolder then
		for object in activity.offSceneHolder.Inventory do
			if object.PresetName == presetName then
				return ToActor(object);
			end
		end
	end

	return nil;
end

function Storage.makeStore(activity, presetName, restoreBackup)
	local store = CreateActor(presetName, "VoidWanderers.rte");
	restoreBackup(activity, store);

	return store;
end

function Storage.getStore(activity, panelName, presetName, restoreBackup)
	local store = Storage.findStore(activity, panelName, presetName);

	if not store then
		store = Storage.makeStore(activity, presetName, restoreBackup);
		activity:holdOffScene(store);
	end

	return store;
end

function Storage.writeBackups(activity)
	if Storage.findStore(activity, "storage", "Storage Control Panel") then
		Storage.setStorageArray(activity, Storage.getStorageArray(activity, false));
	end

	if Storage.findStore(activity, "clones", "Clones Control Panel") then
		Storage.setClonesArray(activity, Storage.getClonesArray(activity));
	end

	local sets = { MovableMan.Actors, MovableMan.AddedActors };

	if activity.offSceneHolder then
		table.insert(sets, activity.offSceneHolder.Inventory);
	end

	for _, set in ipairs(sets) do for actor in set do
		local player = actor:GetNumberValue("VW_BrainOfPlayer") - 1;

		if player ~= Activity.PLAYER_NONE then
			activity.units.writeBrainStateBackup(activity, actor, player);
		end
	end end
end

function Storage.restoreItemStoreBackup(activity, store)
	for i = 1, activity.constants.MaxStorageItems do
		local preset = activity.gameState["ItemStorage" .. i .. "Preset"];

		if preset == nil then
			break;
		end

		for _ = 1, tonumber(activity.gameState["ItemStorage" .. i .. "Count"]) or 0 do
			local item = activity.spawning.makeItem(activity.gameState["ItemStorage" .. i .. "Class"], preset, activity.gameState["ItemStorage" .. i .. "Module"]);

			if item then
				store:AddInventoryItem(item);
			end
		end
	end
end

function Storage.getItemStore(activity)
	return Storage.getStore(activity, "storage", "Storage Control Panel", Storage.restoreItemStoreBackup);
end
-----------------------------------------------------------------------
--	Puts in storage an item out of every scene, owned by Lua as made or as taken out of the scene.
-----------------------------------------------------------------------
function Storage.storeItem(activity, item)
	if item then
		Storage.getItemStore(activity):AddInventoryItem(item);
	end
end
-----------------------------------------------------------------------
--	Takes an item out of the scene into storage. A lit explosive is stored as a fresh one of its kind.
-----------------------------------------------------------------------
function Storage.storeSceneItem(activity, item)
	if ToHeldDevice(item):IsActivated() then
		item.ToDelete = true;
		Storage.storeItem(activity, activity.spawning.makeItem(item.ClassName, item.PresetName, item.ModuleName));
	else
		Storage.storeItem(activity, MovableMan:RemoveItem(item));
	end
end
-----------------------------------------------------------------------
--	Takes out of storage an item of the given preset, as a MovableObject owned by Lua.
-----------------------------------------------------------------------
function Storage.takeItem(activity, preset, module)
	return activity:takeFromInventory(Storage.getItemStore(activity), function(item)
		return item.PresetName == preset and item.ModuleName == module;
	end);
end

function Storage.discardItem(activity, preset, module)
	Storage.getItemStore(activity):RemoveInventoryItem(module, preset);
end

function Storage.setStorageArray(activity, arr)
	for i = 1, activity.constants.MaxStorageItems do
		activity.gameState["ItemStorage" .. i .. "Preset"] = nil;
		activity.gameState["ItemStorage" .. i .. "Module"] = nil;
		activity.gameState["ItemStorage" .. i .. "Class"] = nil;
		activity.gameState["ItemStorage" .. i .. "Count"] = nil;
	end

	local itm = 1;

	for i = 1, #arr do
		if arr[i].Count > 0 then
			activity.gameState["ItemStorage" .. itm .. "Preset"] = arr[i].Preset;
			activity.gameState["ItemStorage" .. itm .. "Module"] = arr[i].Module;
			activity.gameState["ItemStorage" .. itm .. "Class"] = arr[i].Class;
			activity.gameState["ItemStorage" .. itm .. "Count"] = arr[i].Count;
			itm = itm + 1;
		end
	end
end

function Storage.getItemShopArray(activity, makefilters)
	local arr = {};

	for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
		local f = activity.factions.getPlayerFaction(activity, i);

		for itm, item in ipairs(activity.registry.factionOffers[f].Device) do
			local applicable = false;

			if
				tonumber(activity.gameState["Participant" .. i .. "Reputation"]) > 0
				and tonumber(activity.gameState["Participant" .. i .. "Reputation"]) >= item.MinReputation
			then
				applicable = true;
			end

			if not applicable then
				if activity.factions.isEntityUnlocked(activity, "Blueprint", item.class, item.preset, item.module) then
					applicable = true;
				end
			end

			for j = 1, #arr do
				if
					item.Description == arr[j]["Description"]
					and item.preset == arr[j]["Preset"]
				then
					applicable = false;
					break;
				end
			end

			if applicable then
				local ii = #arr + 1;
				arr[ii] = {};
				arr[ii]["Preset"] = item.preset;
				arr[ii]["Module"] = item.module;
				arr[ii]["Class"] = item.class;
				arr[ii]["Faction"] = f;
				arr[ii]["Index"] = itm;
				arr[ii]["Description"] = item.Description;
				local price = math.floor(
					item.Price
							* (tonumber(activity.gameState["Participant" .. i .. "Reputation"]) >= item.MinReputation and 1 or activity.constants.TechPriceMultiplier)
						+ 0.5
				);
				if price >= 1000 then
					if price >= 10000 then
						price = math.floor(price * 0.001) * 1000;
					else
						price = math.floor(price * 0.01) * 100;
					end
				end

				arr[ii]["Price"] = math.floor(price);
				arr[ii]["Type"] = item.Type;

			end
		end

		--A faction sells its own bombs to those it trusts, and what the Trade Star has is sold by nobody in particular.
		local bombs = {};

		for itm, bomb in ipairs(activity.registry.factionOffers[f].Bomb) do
			if tonumber(activity.gameState["Participant" .. i .. "Reputation"]) >= bomb.MinReputation then
				table.insert(bombs, { offer = bomb, owner = f, index = itm });
			end
		end

		for itm, bomb in ipairs(activity.registry.marketOffers[activity.constants.MarketTypes.TRADE_STAR].Bomb) do
			table.insert(bombs, { offer = bomb, owner = "", index = itm });
		end

		for _, entry in ipairs(bombs) do
			local bomb = entry.offer;
			local isduplicate = false;

			for j = 1, #arr do
				if bomb.Description == arr[j]["Description"] and bomb.preset == arr[j]["Preset"] then
					isduplicate = true;
				end
			end

			if not isduplicate then
				local ii = #arr + 1;
				arr[ii] = {};
				arr[ii]["Preset"] = bomb.preset;
				arr[ii]["Module"] = bomb.module;
				arr[ii]["Class"] = bomb.class;
				arr[ii]["Faction"] = entry.owner;
				arr[ii]["Index"] = entry.index;
				arr[ii]["Description"] = bomb.Description;
				local price = bomb.Price;
				if price >= 1000 then
					if price >= 10000 then
						price = math.floor(price * 0.001) * 1000;
					else
						price = math.floor(price * 0.01) * 100;
					end
				end
				arr[ii]["Price"] = price;
				arr[ii]["Type"] = activity.constants.WeaponTypes.BOMB;
			end
		end
	end

	for i = 1, #arr do
		for j = 1, #arr - 1 do
			if arr[j]["Preset"] > arr[j + 1]["Preset"] then
				local a = arr[j];
				arr[j] = arr[j + 1];
				arr[j + 1] = a;
			end
		end
	end

	local arr2;
	if makefilters then
		arr2 = {};

		arr2[-1] = {};
		arr2[activity.constants.WeaponTypes.PISTOL] = {};
		arr2[activity.constants.WeaponTypes.RIFLE] = {};
		arr2[activity.constants.WeaponTypes.SHOTGUN] = {};
		arr2[activity.constants.WeaponTypes.SNIPER] = {};
		arr2[activity.constants.WeaponTypes.HEAVY] = {};
		arr2[activity.constants.WeaponTypes.SHIELD] = {};
		arr2[activity.constants.WeaponTypes.DIGGER] = {};
		arr2[activity.constants.WeaponTypes.GRENADE] = {};
		arr2[activity.constants.WeaponTypes.TOOL] = {};
		arr2[activity.constants.WeaponTypes.BOMB] = {};

		for itm = 1, #arr do
			if arr[itm].Type ~= activity.constants.WeaponTypes.BOMB then
				local indx = #arr2[-1] + 1;
				arr2[-1][indx] = itm;
			end

			local tp = arr[itm].Type;
			local indx = #arr2[tp] + 1;
			arr2[tp][indx] = itm;
		end
	end

	return arr, arr2;
end

function Storage.getCloneShopArray(activity, makefilters)
	local clones = {};

	for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
		local faction = activity.factions.getPlayerFaction(activity, i);

		for index, actor in ipairs(activity.registry.factionOffers[faction].Actor) do
			local applicable = false;

			if not applicable then
				if
					tonumber(activity.gameState["Participant" .. i .. "Reputation"]) > 0
					and tonumber(activity.gameState["Participant" .. i .. "Reputation"]) >= actor.MinReputation
				then
					applicable = true;
				end
			end

			if not applicable then
				if activity.factions.isEntityUnlocked(activity, "Blueprint", actor.class, actor.preset, actor.module) then
					applicable = true;
				end
			end

			for j = 1, #clones do
				if
					actor.Description == clones[j].Description
					and actor.preset == clones[j].Preset
				then
					applicable = false;
					break;
				end
			end

			if applicable then
				local ii = #clones + 1;
				clones[ii] = {};
				clones[ii].Preset = actor.preset;
				clones[ii].Class = actor.class;

				clones[ii].Faction = faction;
				clones[ii].Index = index;
				clones[ii].Description = actor.Description;
				local price = math.floor(
					actor.Price
							* (tonumber(activity.gameState["Participant" .. i .. "Reputation"]) >= actor.MinReputation and 1 or activity.constants.TechPriceMultiplier)
						+ 0.5
				);
				if price >= 100 then
					if price >= 1000 then
						if price >= 10000 then
							price = math.floor(price * 0.001) * 1000;
						else
							price = math.floor(price * 0.01) * 100;
						end
					else
						price = math.floor(price * 0.1) * 10;
					end
				end
				clones[ii].Price = math.floor(price);
				clones[ii].Type = actor.Type;
			end
		end
	end

	for i = 1, #clones do
		for j = 1, #clones - 1 do
			if clones[j].Preset > clones[j + 1].Preset then
				table.insert(clones, j + 1, table.remove(clones, j));
			end
		end
	end

	local filterSets = nil;

	if makefilters then
		filterSets = {
			[activity.constants.ActorTypes.ANY] = {},
			[activity.constants.ActorTypes.LIGHT] = {},
			[activity.constants.ActorTypes.HEAVY] = {},
			[activity.constants.ActorTypes.ARMOR] = {},
			[activity.constants.ActorTypes.TURRET] = {}
		};

		for index = 1, #clones do
			local type = clones[index].Type;

			if type ~= activity.constants.ActorTypes.TURRET then
				table.insert(filterSets[activity.constants.ActorTypes.ANY], index);
			end

			table.insert(filterSets[type], index);
		end
	end

	return clones, filterSets;
end

function Storage.refreshBlackMarketItems(activity, location)
	local registeredCharacteristics = {};
	local count = 1;
	
	for i = 1, 100 do
		activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Class"] = nil;
		activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Preset"] = nil;
		activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Module"] = nil;
		activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Faction"] = nil;
		activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Index"] = nil;
	end

	local blackMarket = activity.registry.marketOffers[activity.constants.MarketTypes.BLACK_MARKET].Device;
	local artifacts = activity.registry.marketOffers[activity.constants.MarketTypes.ARTIFACTS].Device;

	if #blackMarket > 0 then
		for i = 1, math.random(math.floor(math.sqrt(#blackMarket))) do
			local index = math.random(#blackMarket);
			local entry = blackMarket[index];
			local class, preset, module = entry.class, entry.preset, entry.module;
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if preset and math.random() < (1 / i) and not isduplicate then
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Index"] = index;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	-- Store artifacts precisely, they are not stable between loads
	if #artifacts > 0 then
		for _, item in ipairs(artifacts) do
			local class, preset, module = item.class, item.preset, item.module;

			if activity.factions.isEntityUnlocked(activity, "Blackprint", class, preset, module) then
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Class"] = class;
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Preset"] = preset;
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Module"] = module;
				registeredCharacteristics[count] = class .. "_" .. preset .. "_" .. module;
				count = count + 1;
			end
		end

		for i = 1, math.random(math.floor(math.sqrt(#artifacts))) do
			local index = math.random(#artifacts);
			local entry = artifacts[index];
			local class, preset, module = entry.class, entry.preset, entry.module;
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if preset and math.random() < (1 / i) and not isduplicate then
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Class"] = class;
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Preset"] = preset;
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Module"] = module;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
		local faction = activity.factions.getPlayerFaction(activity, i);

		for index, entry in ipairs(activity.registry.factionOffers[faction].Device) do
			local class, preset, module = entry.class, entry.preset, entry.module;
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			local power = entry.Power;

			if not isduplicate and preset and (power == 0 or power > math.random(4, 6)) and math.random() < (activity.constants.BlackMarketItemVariety / count) then
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Faction"] = faction;
				activity.gameState["BlackMarket" .. location .. "Item" .. count .. "Index"] = index;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	activity.gameState["BlackMarket" .. location .. "ItemCount"] = count;
	activity.gameState["BlackMarket" .. location .. "ItemsLastRefresh"] = activity.gameState["BlackMarketTimer"].ElapsedSimTimeS;
end

function Storage.refreshBlackMarketActors(activity, location)
	local registeredCharacteristics = {};
	local count = 1;
	
	for i = 1, 100 do
		activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Class"] = nil;
		activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Preset"] = nil;
		activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Module"] = nil;
		activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Faction"] = nil;
		activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Index"] = nil;
	end

	local artifacts = activity.registry.marketOffers[activity.constants.MarketTypes.ARTIFACTS].Actor;

	-- Store artifacts precisely, they are not stable between loads
	if #artifacts > 0 then
		for _, actor in ipairs(artifacts) do
			local class, preset, module = actor.class, actor.preset, actor.module;

			if activity.factions.isEntityUnlocked(activity, "Blackprint", class, preset, module) then
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Class"] = class;
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Preset"] = preset;
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Module"] = module;
				registeredCharacteristics[count] = class .. "_" .. preset .. "_" .. module;
				count = count + 1;
			end
		end

		for i = 1, math.random(math.floor(math.sqrt(#artifacts))) do
			local index = math.random(#artifacts);
			local entry = artifacts[index];
			local class, preset, module = entry.class, entry.preset, entry.module;
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if preset and math.random() < (activity.constants.BlackMarketCloneVariety / count) and not isduplicate then
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Class"] = class;
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Preset"] = preset;
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Module"] = module;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
		local faction = activity.factions.getPlayerFaction(activity, i);

		for index, entry in ipairs(activity.registry.factionOffers[faction].Actor) do
			local class, preset, module = entry.class, entry.preset, entry.module;
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if
				not isduplicate
				and preset
				and entry.Type ~= activity.constants.ActorTypes.TURRET
				and entry.Power > math.random(4, 6)
				and math.random() < (activity.constants.BlackMarketCloneVariety / count)
			then
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Faction"] = faction;
				activity.gameState["BlackMarket" .. location .. "Actor" .. count .. "Index"] = index;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	activity.gameState["BlackMarket" .. location .. "ActorsCount"] = count;
	activity.gameState["BlackMarket" .. location .. "ActorsLastRefresh"] = activity.gameState["BlackMarketTimer"].ElapsedSimTimeS;
end

function Storage.getItemBlackMarketArray(activity, makefilters)
	local location = activity.gameState["Location"];
	local time = activity.gameState["BlackMarketTimer"].ElapsedSimTimeS;
	local lastRefresh = tonumber(activity.gameState["BlackMarket" .. location .. "ItemsLastRefresh"]);
	local refreshNeeded = lastRefresh == nil or lastRefresh + activity.constants.BlackMarketRefreshInterval < time;

	if refreshNeeded then
		Storage.refreshBlackMarketItems(activity, location);
	end

	local count = tonumber(activity.gameState["BlackMarket" .. location .. "ItemCount"]) or 0;
	local items = {};

	for i = 1, count do
		local item = {};
		local faction = activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Faction"];
		local index = tonumber(activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Index"]);
		local fundFactor = math.sqrt(activity.economy.getPlayerGold(activity, 0)) * RangeRand(0.5, 0.75) * activity.constants.BlackMarketPriceMultiplier;

		-- A typical item has a faction associated, a black market item is referenced by index alone, an artifact is referenced only be preset info
		if faction then
			local entry = activity.registry.factionOffers[faction].Device[index];
			item.Faction = activity.registry.presets.Faction[faction].FriendlyName;

			item.Class = entry.class;
			item.Preset = entry.preset;
			item.Module = entry.module;
			item.Description = entry.Description;
			item.Price = math.max(activity.formatting.truncateNumber(entry.Price * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1), activity.constants.UnknownItemPrice);
			item.Type = entry.Type;

			table.insert(items, item);
		elseif index then
			item.Faction = "[[Black Market]]";

			local entry = activity.registry.marketOffers[activity.constants.MarketTypes.BLACK_MARKET].Device[index];
			item.Class = entry.class;
			item.Preset = entry.preset;
			item.Module = entry.module;
			item.Description = entry.Description;
			item.Price = math.max(activity.formatting.truncateNumber(entry.Price * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1), activity.constants.UnknownItemPrice);
			item.Type = entry.Type;

			table.insert(items, item);
		else
			local class = activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Class"] or "";
			local preset = activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Preset"] or "";
			local module = activity.gameState["BlackMarket" .. location .. "Item" .. i .. "Module"] or "";
			local tempEntity = PresetMan:GetPreset(class, preset, module);

			if tempEntity ~= nil and IsSceneObject(tempEntity) then
				tempEntity = ToSceneObject(tempEntity);
				item.Faction = "[[Ancient]]";

				item.Class = class;
				item.Preset = preset;
				item.Module = module;
				item.Description = tempEntity.Description or "DESCRIPTION UNAVAILABLE";
				local multiplier = activity.factions.isEntityUnlocked(activity, "Blackprint", class, preset, module) and 0.5 or 1;
				local truncatedPrice = activity.formatting.truncateNumber(tempEntity:GetGoldValue(0, 1, 1) * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1);
				item.Price = math.floor(math.max(truncatedPrice, activity.constants.UnknownItemPrice) * multiplier);

				if class == "TDExplosive" then
					item.Type = activity.constants.WeaponTypes.GRENADE;
				else
					item.Type = tempEntity:IsInGroup("Weapons") and activity.constants.WeaponTypes.RIFLE or nil;

					for _, group in ipairs(activity.constants.WeaponGroups) do
						if tempEntity:IsInGroup(group[1]) then
							item.Type = group[2];
						end
					end
				end

				table.insert(items, item);
			end
		end
	end

	for i = 1, #items do
		for j = 1, #items - 1 do
			if items[j].Preset > items[j + 1].Preset then
				local a = items[j];
				items[j] = items[j + 1];
				items[j + 1] = a;
			end
		end
	end

	local filterSets = nil;
	if makefilters then
		filterSets = {
			[activity.constants.WeaponTypes.ANY] = {},
			[activity.constants.WeaponTypes.PISTOL] = {},
			[activity.constants.WeaponTypes.RIFLE] = {},
			[activity.constants.WeaponTypes.SHOTGUN] = {},
			[activity.constants.WeaponTypes.SNIPER] = {},
			[activity.constants.WeaponTypes.HEAVY] = {},
			[activity.constants.WeaponTypes.SHIELD] = {},
			[activity.constants.WeaponTypes.DIGGER] = {},
			[activity.constants.WeaponTypes.GRENADE] = {},
			[activity.constants.WeaponTypes.TOOL] = {},
			[activity.constants.WeaponTypes.BOMB] = {}
		};

		for index = 1, #items do
			table.insert(filterSets[activity.constants.WeaponTypes.ANY], index);
			local type = items[index].Type;

			if type ~= nil and type ~= activity.constants.WeaponTypes.ANY then
				table.insert(filterSets[type], index);
			end
		end
	end

	return items, filterSets;
end

function Storage.getCloneBlackMarketArray(activity, makefilters)
	local location = activity.gameState["Location"];
	local time = activity.gameState["BlackMarketTimer"].ElapsedSimTimeS;
	local lastRefresh = tonumber(activity.gameState["BlackMarket" .. location .. "ActorsLastRefresh"]);
	local refreshNeeded = lastRefresh == nil or lastRefresh + activity.constants.BlackMarketRefreshInterval < time;

	if refreshNeeded then
		Storage.refreshBlackMarketActors(activity, location);
	end

	local count = tonumber(activity.gameState["BlackMarket" .. location .. "ActorsCount"]) or 0;
	local actors = {};

	for i = 1, count do
		local actor = {};
		local faction = activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Faction"];
		local index = tonumber(activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Index"]);
		local fundFactor = math.sqrt(activity.economy.getPlayerGold(activity, 0)) * RangeRand(0.75, 1.0) * activity.constants.BlackMarketPriceMultiplier;

		if faction then
			local entry = activity.registry.factionOffers[faction].Actor[index];
			actor["Faction"] = activity.registry.presets.Faction[faction].FriendlyName;

			actor["Class"] = entry.class;
			actor["Preset"] = entry.preset;
			actor["Module"] = entry.module;
			actor["Description"] = entry.Description;
			actor["Price"] = math.max(activity.formatting.truncateNumber(entry.Price * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1), activity.constants.UnknownActorPrice);
			actor["Type"] = entry.Type;

			table.insert(actors, actor);
		elseif index then
		else
			local class = activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Class"] or "";
			local preset = activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Preset"] or "";
			local module = activity.gameState["BlackMarket" .. location .. "Actor" .. i .. "Module"] or "";
			local tempEntity = PresetMan:GetPreset(class, preset, module);

			if tempEntity ~= nil and IsSceneObject(tempEntity) then
				tempEntity = ToSceneObject(tempEntity);
				actor["Faction"] = "[[Ancient]]";

				actor["Class"] = class;
				actor["Preset"] = preset;
				actor["Module"] = module;
				actor["Description"] = tempEntity.Description or "DESCRIPTION UNAVAILABLE";
				local multiplier = activity.factions.isEntityUnlocked(activity, "Blackprint", class, preset, module) and 0.5 or 1;
				local truncatedPrice = activity.formatting.truncateNumber(tempEntity:GetGoldValue(0, 1, 1) * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1);
				actor["Price"] = math.floor(math.max(truncatedPrice, activity.constants.UnknownActorPrice) * multiplier);

				table.insert(actors, actor);
			end
		end
	end

	for i = 1, #actors do
		for j = 1, #actors - 1 do
			if actors[j]["Preset"] > actors[j + 1]["Preset"] then
				local a = actors[j];
				actors[j] = actors[j + 1];
				actors[j + 1] = a;
			end
		end
	end
	
	local filterSets = nil;
	if makefilters then
		filterSets = {};

		filterSets[activity.constants.ActorTypes.ANY] = {};
		filterSets[activity.constants.ActorTypes.LIGHT] = {};
		filterSets[activity.constants.ActorTypes.HEAVY] = {};
		filterSets[activity.constants.ActorTypes.ARMOR] = {};
		filterSets[activity.constants.ActorTypes.TURRET] = {};

		for index = 1, #actors do
			table.insert(filterSets[activity.constants.ActorTypes.ANY], index);

			local type = actors[index]["Type"];
			if type ~= nil and type ~= activity.constants.ActorTypes.ANY then
				table.insert(filterSets[type], index);
			end
		end
	end

	return actors, filterSets;
end

function Storage.countUsedStorageInArray(arr)
	local count = 0;

	for i = 1, #arr do
		if arr[i].Class == "TDExplosive" then
			count = count + math.floor(arr[i].Count / 10);
		else
			count = count + arr[i].Count;
		end
	end

	return count;
end
-----------------------------------------------------------------------
--	Put item to storage array. You still need to update filters array if this is a new item.
--	Returns true if added item is new item and you need to sort and update filters
-----------------------------------------------------------------------
function Storage.putItemToStorageArray(arr, preset, class, module)
	local found = 0;
	local isnew = false;

	for j = 1, #arr do
		if arr[j].Preset == preset and arr[j].Module == module then
			found = j;
		end
	end

	if found == 0 then
		found = #arr + 1;
		arr[found] = {};
		arr[found].Count = 1;
		arr[found].Preset = preset;
		arr[found].Module = module;
		arr[found].Class = class or "HDFirearm";

		isnew = true;
	else
		arr[found].Count = arr[found].Count + 1;
	end

	return isnew;
end

function Storage.getClonesArray(activity)
	local clones = {};

	for object in Storage.getCloneStore(activity).Inventory do
		local actor = ToActor(object);
		local clone = {};
		clone.UniqueID = actor.UniqueID;
		clone.Preset = actor.PresetName;
		clone.Class = actor.ClassName;
		clone.Module = actor.ModuleName;
		clone.XP = actor:GetNumberValue("VW_XP");
		clone.Identity = actor:GetNumberValue("Identity");
		clone.Player = actor:GetNumberValue("VW_BrainOfPlayer");
		clone.Prestige = actor:GetNumberValue("VW_Prestige");
		clone.Name = actor:GetStringValue("VW_Name");

		for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
			clone[limbName] = activity.units.getLimbData(actor, limbName);
		end

		clone.Items = {};
		local presets, classes, modules = activity.units.getInventory(activity, actor);

		for i = 1, #presets do
			table.insert(clone.Items, { Preset = presets[i], Class = classes[i], Module = modules[i] });
		end

		table.insert(clones, clone);
	end

	for i = 1, #clones do
		for j = 1, #clones - 1 do
			if clones[j].Preset > clones[j + 1].Preset then
				local c = clones[j];
				clones[j] = clones[j + 1];
				clones[j + 1] = c;
			end
		end
	end

	return clones;
end

-----------------------------------------------------------------------
--	Makes a clone off-scene from its saved data. Its preset's scripts will give it their items when it first enters a scene.
-----------------------------------------------------------------------
function Storage.makeClone(activity, clone)
	local limbData = {};

	for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
		limbData[limbName] = clone[limbName];
	end

	local actor = activity.spawning.makeActor(activity, clone.Class, clone.Preset, clone.Module, clone.XP, clone.Identity, clone.Player, clone.Prestige, clone.Name, limbData);

	if actor then
		actor.Team = Activity.TEAM_1;
		actor:SetNumberValue("VW_PreEquippedItemsPending", 1);

		for _, item in ipairs(clone.Items) do
			local object = activity.spawning.makeItem(item.Class, item.Preset, item.Module);

			if object then
				actor:AddInventoryItem(object);
			end
		end
	end

	return actor;
end

function Storage.restoreCloneStoreBackup(activity, store)
	for i = 1, activity.constants.MaxClones do
		if activity.gameState["ClonesStorage" .. i .. "Preset"] ~= nil then
			local clone = {};
			clone.Preset = activity.gameState["ClonesStorage" .. i .. "Preset"];
			clone.Class = activity.gameState["ClonesStorage" .. i .. "Class"];
			clone.Module = activity.gameState["ClonesStorage" .. i .. "Module"];
			clone.XP = activity.gameState["ClonesStorage" .. i .. "XP"];
			clone.Identity = activity.gameState["ClonesStorage" .. i .. "Identity"];
			clone.Player = activity.gameState["ClonesStorage" .. i .. "Player"];
			clone.Prestige = activity.gameState["ClonesStorage" .. i .. "Prestige"];
			clone.Name = activity.gameState["ClonesStorage" .. i .. "Name"];
			
			for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
				clone[limbName] = activity.gameState["ClonesStorage" .. i .. limbName];
			end

			clone.Items = {};

			for itm = 1, activity.constants.MaxStoredActorInventory do
				if activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Preset"] ~= nil then
					local item = {};
					item.Preset = activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Preset"];
					item.Class = activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Class"];
					item.Module = activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Module"];
					table.insert(clone.Items, item);
				else
					break;
				end
			end

			local actor = Storage.makeClone(activity, clone);

			if actor then
				store:AddInventoryItem(actor);
			end
		else
			break;
		end
	end
end

function Storage.getCloneStore(activity)
	return Storage.getStore(activity, "clones", "Clones Control Panel", Storage.restoreCloneStoreBackup);
end

function Storage.storeClone(activity, actor)
	if actor then
		Storage.getCloneStore(activity):AddInventoryItem(actor);
	end
end

function Storage.findClone(activity, uniqueID)
	for object in Storage.getCloneStore(activity).Inventory do
		if object.UniqueID == uniqueID then
			return ToActor(object);
		end
	end

	return nil;
end
-----------------------------------------------------------------------
--	Takes out of storage the clone of the given UniqueID, as a MovableObject owned by Lua.
-----------------------------------------------------------------------
function Storage.takeClone(activity, uniqueID)
	return activity:takeFromInventory(Storage.getCloneStore(activity), function(object)
		return object.UniqueID == uniqueID;
	end);
end
-----------------------------------------------------------------------
--	Deletes the clone of the given UniqueID from storage.
--	Lua's collector would delete it without destroying its script state, so it is put in the scene for MovableMan to delete.
-----------------------------------------------------------------------
function Storage.discardClone(activity, uniqueID)
	local object = Storage.takeClone(activity, uniqueID);

	if object then
		object.ToDelete = true;
		MovableMan:AddMO(object);
	end
end
-----------------------------------------------------------------------
--	Takes from a stored clone an item of the given preset, as a MovableObject owned by Lua.
-----------------------------------------------------------------------
function Storage.takeCloneItem(activity, uniqueID, preset, module)
	local clone = Storage.findClone(activity, uniqueID);

	if not clone then
		return nil;
	end

	local function accepts(item)
		return item.PresetName == preset and item.ModuleName == module;
	end

	local item = activity:takeFromInventory(clone, accepts);

	--Held items are only put away when taken, since the engine puts a held item away at the back of the inventory, or the front for the background arm.
	if not item and IsAHuman(clone) then
		local human = ToAHuman(clone);

		if human.EquippedItem and accepts(human.EquippedItem) then
			human:UnequipFGArm();
		elseif human.EquippedBGItem and accepts(human.EquippedBGItem) then
			human:UnequipBGArm();
		end

		item = activity:takeFromInventory(clone, accepts);
	end

	return item;
end

function Storage.countUsedClonesInArray(arr)
	return #arr;
end

function Storage.setClonesArray(activity, clones)
	for i = 1, activity.constants.MaxClones do
		activity.gameState["ClonesStorage" .. i .. "Preset"] = nil;
		activity.gameState["ClonesStorage" .. i .. "Class"] = nil;
		activity.gameState["ClonesStorage" .. i .. "Module"] = nil;
		activity.gameState["ClonesStorage" .. i .. "XP"] = nil;
		activity.gameState["ClonesStorage" .. i .. "Identity"] = nil;
		activity.gameState["ClonesStorage" .. i .. "Player"] = nil;
		activity.gameState["ClonesStorage" .. i .. "Prestige"] = nil;
		activity.gameState["ClonesStorage" .. i .. "Name"] = nil;

		for _, classLimbs in pairs(activity.units.limbIDs) do
			for _, limbName in ipairs(classLimbs) do
				activity.gameState["ClonesStorage" .. i .. limbName] = nil;
			end
		end

		for itm = 1, activity.constants.MaxStoredActorInventory do
			activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Preset"] = nil;
			activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Class"] = nil;
			activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Module"] = nil;
		end
	end

	for i = 1, #clones do
		local clone = clones[i];
		activity.gameState["ClonesStorage" .. i .. "Preset"] = clone.Preset;
		activity.gameState["ClonesStorage" .. i .. "Class"] = clone.Class;
		activity.gameState["ClonesStorage" .. i .. "Module"] = clone.Module;
		activity.gameState["ClonesStorage" .. i .. "XP"] = clone.XP;
		activity.gameState["ClonesStorage" .. i .. "Identity"] = clone.Identity;
		activity.gameState["ClonesStorage" .. i .. "Player"] = clone.Player;
		activity.gameState["ClonesStorage" .. i .. "Prestige"] = clone.Prestige;
		activity.gameState["ClonesStorage" .. i .. "Name"] = clone.Name;
		
		for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
			activity.gameState["ClonesStorage" .. i .. limbName] = clone[limbName];
		end

		for itm = 1, #clone.Items do
			local item = clone.Items[itm];
			activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Preset"] = item.Preset;
			activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Class"] = item.Class;
			activity.gameState["ClonesStorage" .. i .. "Item" .. itm .. "Module"] = item.Module;
		end
	end
end

function Storage.clearOnboard(activity)
	for i = 1, tonumber(activity.gameState["Onboard#"]) or activity.constants.MaxSavedActors do
		activity.gameState["Onboard" .. i .. "Preset"] = nil;
		activity.gameState["Onboard" .. i .. "Class"] = nil;
		activity.gameState["Onboard" .. i .. "Module"] = nil;
		activity.gameState["Onboard" .. i .. "X"] = nil;
		activity.gameState["Onboard" .. i .. "Y"] = nil;
		activity.gameState["Onboard" .. i .. "XP"] = nil;
		activity.gameState["Onboard" .. i .. "Identity"] = nil;
		activity.gameState["Onboard" .. i .. "Player"] = nil;
		activity.gameState["Onboard" .. i .. "Prestige"] = nil;
		activity.gameState["Onboard" .. i .. "Name"] = nil;
		
		for _, classLimbs in pairs(activity.units.limbIDs) do
			for _, limbName in ipairs(classLimbs) do
				activity.gameState["Onboard" .. i .. limbName] = nil;
			end
		end

		for j = 1, tonumber(activity.gameState["Onboard" .. i .. "Item#"]) or activity.constants.MaxSavedItemsPerActor do
			activity.gameState["Onboard" .. i .. "Item" .. j .. "Preset"] = nil;
			activity.gameState["Onboard" .. i .. "Item" .. j .. "Class"] = nil;
			activity.gameState["Onboard" .. i .. "Item" .. j .. "Module"] = nil;
		end

		activity.gameState["Onboard" .. i .. "Item#"] = nil;
	end

	activity.gameState["Onboard#"] = nil;
end

function Storage.clearDeployed(activity)
	for i = 1, tonumber(activity.gameState["Deployed#"]) or activity.constants.MaxSavedActors do
		activity.gameState["Deployed" .. i .. "Preset"] = nil;
		activity.gameState["Deployed" .. i .. "Class"] = nil;
		activity.gameState["Deployed" .. i .. "Module"] = nil;
		activity.gameState["Deployed" .. i .. "X"] = nil;
		activity.gameState["Deployed" .. i .. "Y"] = nil;
		activity.gameState["Deployed" .. i .. "XP"] = nil;
		activity.gameState["Deployed" .. i .. "Identity"] = nil;
		activity.gameState["Deployed" .. i .. "Player"] = nil;
		activity.gameState["Deployed" .. i .. "Prestige"] = nil;
		activity.gameState["Deployed" .. i .. "Name"] = nil;
		
		for _, classLimbs in pairs(activity.units.limbIDs) do
			for _, limbName in ipairs(classLimbs) do
				activity.gameState["Deployed" .. i .. limbName] = nil;
			end
		end

		for j = 1, tonumber(activity.gameState["Deployed" .. i .. "Item#"]) or activity.constants.MaxSavedItemsPerActor do
			activity.gameState["Deployed" .. i .. "Item" .. j .. "Preset"] = nil;
			activity.gameState["Deployed" .. i .. "Item" .. j .. "Class"] = nil;
			activity.gameState["Deployed" .. i .. "Item" .. j .. "Module"] = nil;
		end

		activity.gameState["Deployed" .. i .. "Item#"] = nil;
	end

	activity.gameState["Deployed#"] = nil;
end

function Storage.putTurretToStorageArray(arr, preset, class, module)
	local found = 0;
	local isnew = false;

	for j = 1, #arr do
		if arr[j].Preset == preset then
			found = j;
		end
	end

	if found == 0 then
		found = #arr + 1;
		arr[found] = {};
		arr[found].Count = 1;
		arr[found].Preset = preset;
		arr[found].Class = class or "AHuman";
		arr[found].Module = module;
		isnew = true;
	else
		arr[found].Count = arr[found].Count + 1;
	end

	return isnew;
end

function Storage.getTurretsArray(activity)
	local arr = {};

	for i = 1, activity.constants.MaxTurrets do
		local preset = activity.gameState["TurretsStorage" .. i .. "Preset"];

		if preset == nil then
			break;
		end

		--The release saves its turret panel's choice to remove a turret as if it were a stored turret.
		if preset ~= "Remove turret" then
			table.insert(arr, {
				Preset = preset,
				Class = activity.gameState["TurretsStorage" .. i .. "Class"],
				Module = activity.gameState["TurretsStorage" .. i .. "Module"],
				Count = tonumber(activity.gameState["TurretsStorage" .. i .. "Count"]),
			});
		end
	end

	for i = 1, #arr do
		for j = 1, #arr - 1 do
			if arr[j].Preset > arr[j + 1].Preset then
				local c = arr[j];
				arr[j] = arr[j + 1];
				arr[j + 1] = c;
			end
		end
	end

	return arr;
end

function Storage.sumCountsInArray(arr)
	local count = 0;

	for i = 1, #arr do
		count = count + arr[i].Count;
	end

	return count;
end

function Storage.setTurretsArray(activity, arr)
	for i = 1, activity.constants.MaxTurrets do
		activity.gameState["TurretsStorage" .. i .. "Preset"] = nil;
		activity.gameState["TurretsStorage" .. i .. "Class"] = nil;
		activity.gameState["TurretsStorage" .. i .. "Module"] = nil;
		activity.gameState["TurretsStorage" .. i .. "Count"] = nil;
	end

	for i = 1, #arr do
		activity.gameState["TurretsStorage" .. i .. "Preset"] = arr[i].Preset;
		activity.gameState["TurretsStorage" .. i .. "Class"] = arr[i].Class;
		activity.gameState["TurretsStorage" .. i .. "Module"] = arr[i].Module;
		activity.gameState["TurretsStorage" .. i .. "Count"] = arr[i].Count;
	end
end

function Storage.putBombToStorageArray(arr, preset, class, module)
	local found = 0;
	local isnew = false;

	for j = 1, #arr do
		if arr[j].Preset == preset then
			found = j;
		end
	end

	if found == 0 then
		found = #arr + 1;
		arr[found] = {};
		arr[found].Count = 1;
		arr[found].Preset = preset;
		arr[found].Class = class or "AHuman";

		arr[found].Module = module;
		isnew = true;
	else
		arr[found].Count = arr[found].Count + 1;
	end

	return isnew;
end

function Storage.getBombsArray(activity)
	local arr = {};

	for i = 1, activity.constants.MaxBombs do
		if activity.gameState["BombsStorage" .. i .. "Preset"] ~= nil then
			arr[i] = {};
			arr[i].Preset = activity.gameState["BombsStorage" .. i .. "Preset"];
			arr[i].Class = activity.gameState["BombsStorage" .. i .. "Class"];
			arr[i].Module = activity.gameState["BombsStorage" .. i .. "Module"];
			arr[i].Count = tonumber(activity.gameState["BombsStorage" .. i .. "Count"]);
		else
			break;
		end
	end

	for i = 1, #arr do
		for j = 1, #arr - 1 do
			if arr[j].Preset > arr[j + 1].Preset then
				local c = arr[j];
				arr[j] = arr[j + 1];
				arr[j + 1] = c;
			end
		end
	end

	return arr;
end

function Storage.setBombsArray(activity, arr)
	for i = 1, activity.constants.MaxBombs do
		activity.gameState["BombsStorage" .. i .. "Preset"] = nil;
		activity.gameState["BombsStorage" .. i .. "Class"] = nil;
		activity.gameState["BombsStorage" .. i .. "Module"] = nil;
		activity.gameState["BombsStorage" .. i .. "Count"] = nil;
	end

	for i = 1, #arr do
		if activity.gameState["BombsStorage" .. i .. "Preset"] == "Remove Bomb" then
			break;
		else
			activity.gameState["BombsStorage" .. i .. "Preset"] = arr[i].Preset;
			activity.gameState["BombsStorage" .. i .. "Class"] = arr[i].Class;
			activity.gameState["BombsStorage" .. i .. "Module"] = arr[i].Module;
			activity.gameState["BombsStorage" .. i .. "Count"] = arr[i].Count;
		end
	end
end

return Storage;
