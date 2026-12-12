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

	-- Sort items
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

		-- Array for all items
		arr2[-1] = {};
		-- Array for unknown items
		arr2[-2] = {};
		-- Array for sell items
		arr2[-3] = {};
		-- Arrays for items by types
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

			-- Add item to 'all' list
			local indx = #arr2[-1] + 1;
			arr2[-1][indx] = itm;

			-- Add item to 'sell' list
			local indx = #arr2[-3] + 1;
			arr2[-3][indx] = itm;

			if f and i then
				-- Add item to specific list
				local indx = #arr2[activity.registry.ItmTypes[f][i]] + 1;
				arr2[activity.registry.ItmTypes[f][i]][indx] = itm;
			else
				-- Add item to unknown list
				local indx = #arr2[-2] + 1;
				arr2[-2][indx] = itm;
			end
		end
	end

	--for i = 1, #arr do
	--	print (arr[i].Preset)
	--end

	return arr, arr2;
end
-----------------------------------------------------------------------
--	Returns the actor whose inventory is a panel's storage, the panel itself, in the scene or held off-scene; or nil.
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
--	Makes a panel anew, holding what the game state's backup record of its storage lists.
-----------------------------------------------------------------------
function Storage.makeStore(activity, presetName, restoreBackup)
	local store = CreateActor(presetName, "VoidWanderers.rte");
	restoreBackup(activity, store);

	return store;
end
-----------------------------------------------------------------------
--	Returns a panel's store, made anew from the backup and held off-scene if there is none.
-----------------------------------------------------------------------
function Storage.getStore(activity, panelName, presetName, restoreBackup)
	local store = Storage.findStore(activity, panelName, presetName);

	if not store then
		store = Storage.makeStore(activity, presetName, restoreBackup);
		activity:holdOffScene(store);
	end

	return store;
end
-----------------------------------------------------------------------
--	Writes the game state's backup records of every store found, from which a store is made anew when none is found.
-----------------------------------------------------------------------
function Storage.writeBackups(activity)
	if Storage.findStore(activity, "storage", "Storage Control Panel") then
		Storage.setStorageArray(activity, Storage.getStorageArray(activity, false));
	end

	if Storage.findStore(activity, "clones", "Clones Control Panel") then
		Storage.setClonesArray(activity, Storage.getClonesArray(activity));
	end
end
-----------------------------------------------------------------------
--	Fills an item store with what the game state's backup record of storage lists.
-----------------------------------------------------------------------
function Storage.restoreItemStoreBackup(activity, store)
	for i = 1, activity.constants.MaxStorageItems do
		local preset = activity.GS["ItemStorage" .. i .. "Preset"];

		if preset == nil then
			break;
		end

		for _ = 1, tonumber(activity.GS["ItemStorage" .. i .. "Count"]) or 0 do
			local item = activity.spawning.makeItem(activity.GS["ItemStorage" .. i .. "Class"], preset, activity.GS["ItemStorage" .. i .. "Module"]);

			if item then
				store:AddInventoryItem(item);
			end
		end
	end
end
-----------------------------------------------------------------------
--	Returns the item store, the storage panel.
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
--	Deletes an item of the given preset from storage.
-----------------------------------------------------------------------
function Storage.discardItem(activity, preset, module)
	Storage.getItemStore(activity):RemoveInventoryItem(module, preset);
end
-----------------------------------------------------------------------
--	Saves array of stored items to game state
-----------------------------------------------------------------------
function Storage.setStorageArray(activity, arr)
	-- Clear stored array data
	for i = 1, activity.constants.MaxStorageItems do
		activity.GS["ItemStorage" .. i .. "Preset"] = nil;
		activity.GS["ItemStorage" .. i .. "Module"] = nil;
		activity.GS["ItemStorage" .. i .. "Class"] = nil;
		activity.GS["ItemStorage" .. i .. "Count"] = nil;
	end

	-- Copy items
	local itm = 1;

	for i = 1, #arr do
		if arr[i].Count > 0 then
			activity.GS["ItemStorage" .. itm .. "Preset"] = arr[i].Preset;
			activity.GS["ItemStorage" .. itm .. "Module"] = arr[i].Module;
			activity.GS["ItemStorage" .. itm .. "Class"] = arr[i].Class;
			activity.GS["ItemStorage" .. itm .. "Count"] = arr[i].Count;
			itm = itm + 1;
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.getItemShopArray(activity, makefilters)
	local arr = {};

	for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
		local f = activity.factions.getPlayerFaction(activity, i);

		-- Add generic items
		for itm = 1, #activity.registry.ItmNames[f] do
			local applicable = false;

			if
				tonumber(activity.GS["Participant" .. i .. "Reputation"]) > 0
				and tonumber(activity.GS["Participant" .. i .. "Reputation"]) >= activity.registry.ItmUnlockData[f][itm]
			then
				applicable = true;
			end

			if not applicable then
				if activity.factions.isEntityUnlocked(activity, "Blueprint", activity.registry.ItmClasses[f][itm] or "HDFirearm", activity.registry.ItmPresets[f][itm], activity.registry.ItmModules[f][itm]) then
					applicable = true;
				end
			end

			for j = 1, #arr do
				if
					activity.registry.ItmDescriptions[f][itm] == arr[j]["Description"]
					and activity.registry.ItmPresets[f][itm] == arr[j]["Preset"]
				then
					applicable = false;
					break;
				end
			end

			if applicable then
				local ii = #arr + 1;
				arr[ii] = {};
				arr[ii]["Preset"] = activity.registry.ItmPresets[f][itm];
				arr[ii]["Module"] = activity.registry.ItmModules[f][itm];
				if activity.registry.ItmClasses[f][itm] ~= nil then
					arr[ii]["Class"] = activity.registry.ItmClasses[f][itm];
				else
					arr[ii]["Class"] = "HDFirearm";
				end
				arr[ii]["Faction"] = f;
				arr[ii]["Index"] = itm;
				arr[ii]["Description"] = activity.registry.ItmDescriptions[f][itm];
				local price = math.floor(
					activity.registry.ItmPrices[f][itm]
							* (tonumber(activity.GS["Participant" .. i .. "Reputation"]) >= activity.registry.ItmUnlockData[f][itm] and 1 or activity.constants.TechPriceMultiplier)
						+ 0.5
				);
				--[[
				local repRatio = math.max((CF.ItmUnlockData[f][itm] * CF.TechPriceMultiplier)/tonumber(activity.GS["Player"..i.."Reputation"]), 1)
				if repRatio == 1 then
					price = CF.ItmPrices[f][itm]
				else
					price = CF.ItmPrices[f][itm] * repRatio + 4
					price = price - (price % 5)
				end
				]]
				--
				if price >= 1000 then
					if price >= 10000 then
						price = math.floor(price * 0.001) * 1000;
					else
						price = math.floor(price * 0.01) * 100;
					end
				end

				arr[ii]["Price"] = math.floor(price);
				arr[ii]["Type"] = activity.registry.ItmTypes[f][itm];

				--print(arr[ii]["Preset"])
				--print(arr[ii]["Class"])
			end
		end

		-- Add bombs
		for itm = 1, #activity.registry.BombNames do
			local allowed = true;
			local owner = "";

			if #activity.registry.BombOwnerFactions[itm] > 0 then
				allowed = false;
				for of = 1, #activity.registry.BombOwnerFactions[itm] do
					--print(CF.BombOwnerFactions[itm][of])
					if activity.registry.BombOwnerFactions[itm][of] == f then
						--print ("OK")
						--print (tonumber(activity.GS["Player"..i.."Reputation"]))
						--print (CF.BombUnlockData[itm])
						if tonumber(activity.GS["Participant" .. i .. "Reputation"]) >= activity.registry.BombUnlockData[itm] then
							allowed = true;
							owner = f;
						end
					end
				end
			end

			local isduplicate = false;

			for j = 1, #arr do
				if activity.registry.BombDescriptions[itm] == arr[j]["Description"] and activity.registry.BombPresets[itm] == arr[j]["Preset"] then
					isduplicate = true;
				end
			end

			if allowed and not isduplicate then
				local ii = #arr + 1;
				arr[ii] = {};
				arr[ii]["Preset"] = activity.registry.BombPresets[itm];
				arr[ii]["Module"] = activity.registry.BombModules[itm];
				if activity.registry.BombClasses[itm] ~= nil then
					arr[ii]["Class"] = activity.registry.BombClasses[itm];
				else
					arr[ii]["Class"] = "TDExplosive";
				end
				arr[ii]["Faction"] = owner;
				arr[ii]["Index"] = itm;
				arr[ii]["Description"] = activity.registry.BombDescriptions[itm];
				local price = activity.registry.BombPrices[itm];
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

	-- Sort items
	for i = 1, #arr do
		for j = 1, #arr - 1 do
			if arr[j]["Preset"] > arr[j + 1]["Preset"] then
				local a = arr[j];
				arr[j] = arr[j + 1];
				arr[j + 1] = a;
			end
		end
	end

	--for i = 1, #arr do
	--	print(arr[i]["Preset"])
	--	print(arr[i]["Class"])
	--end

	local arr2;
	if makefilters then
		arr2 = {};

		-- Array for all items
		arr2[-1] = {};
		-- Arrays for items by types
		arr2[activity.constants.WeaponTypes.PISTOL] = {};
		arr2[activity.constants.WeaponTypes.RIFLE] = {};
		arr2[activity.constants.WeaponTypes.SHOTGUN] = {};
		arr2[activity.constants.WeaponTypes.SNIPER] = {};
		arr2[activity.constants.WeaponTypes.HEAVY] = {};
		arr2[activity.constants.WeaponTypes.SHIELD] = {};
		arr2[activity.constants.WeaponTypes.DIGGER] = {};
		arr2[activity.constants.WeaponTypes.GRENADE] = {};
		arr2[activity.constants.WeaponTypes.TOOL] = {};
		arr2[activity.constants.WeaponTypes.BOMB] = {}; -- Bombs

		for itm = 1, #arr do
			-- Add item to 'all' list
			if arr[itm].Type ~= activity.constants.WeaponTypes.BOMB then
				local indx = #arr2[-1] + 1;
				arr2[-1][indx] = itm;
			end

			-- Add item to specific list
			local tp = arr[itm].Type;
			local indx = #arr2[tp] + 1;
			arr2[tp][indx] = itm;
		end
	end

	return arr, arr2;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.getCloneShopArray(activity, makefilters)
	local clones = {};

	for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
		local faction = activity.factions.getPlayerFaction(activity, i);

		for index = 1, #activity.registry.ActNames[faction] do
			local applicable = false;

			if not applicable then
				if
					tonumber(activity.GS["Participant" .. i .. "Reputation"]) > 0
					and tonumber(activity.GS["Participant" .. i .. "Reputation"]) >= activity.registry.ActUnlockData[faction][index]
				then
					applicable = true;
				end
			end

			if not applicable then
				if activity.factions.isEntityUnlocked(activity, "Blueprint", activity.registry.ActClasses[faction][index] or "AHuman", activity.registry.ActPresets[faction][index], activity.registry.ActModules[faction][index]) then
					applicable = true;
				end
			end

			for j = 1, #clones do
				if
					activity.registry.ActDescriptions[faction][index] == clones[j].Description
					and activity.registry.ActPresets[faction][index] == clones[j].Preset
				then
					applicable = false;
					break;
				end
			end

			if applicable then
				local ii = #clones + 1;
				clones[ii] = {};
				clones[ii].Preset = activity.registry.ActPresets[faction][index];
				clones[ii].Class = activity.registry.ActClasses[faction][index] or "AHuman";

				clones[ii].Faction = faction;
				clones[ii].Index = index;
				clones[ii].Description = activity.registry.ActDescriptions[faction][index];
				local price = math.floor(
					activity.registry.ActPrices[faction][index]
							* (tonumber(activity.GS["Participant" .. i .. "Reputation"]) >= activity.registry.ActUnlockData[faction][index] and 1 or activity.constants.TechPriceMultiplier)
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
				clones[ii].Type = activity.registry.ActTypes[faction][index];
			end
		end
	end

	-- Sort items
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.refreshBlackMarketItems(activity, location)
	local registeredCharacteristics = {};
	local count = 1;
	
	for i = 1, 100 do
		activity.GS["BlackMarket" .. location .. "Item" .. i .. "Class"] = nil;
		activity.GS["BlackMarket" .. location .. "Item" .. i .. "Preset"] = nil;
		activity.GS["BlackMarket" .. location .. "Item" .. i .. "Module"] = nil;
		activity.GS["BlackMarket" .. location .. "Item" .. i .. "Faction"] = nil;
		activity.GS["BlackMarket" .. location .. "Item" .. i .. "Index"] = nil;
	end

	-- Add Black Market exclusives
	-- Only store index of black market native items
	if #activity.registry.BlackMarketItmPresets > 0 then
		for i = 1, math.random(math.floor(math.sqrt(#activity.registry.BlackMarketItmPresets))) do
			local index = math.random(#activity.registry.BlackMarketItmPresets);
			local class = activity.registry.BlackMarketItmClasses[index];
			local preset = activity.registry.BlackMarketItmPresets[index];
			local module = activity.registry.BlackMarketItmModules[index];
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if activity.registry.BlackMarketItmPresets[index] and math.random() < (1 / i) and not isduplicate then
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Index"] = index;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	-- Add known artifact items
	-- Store artifacts precisely, they are not stable between loads
	if #activity.registry.ArtItmPresets > 0 then
		for index = 1, #activity.registry.ArtItmPresets do
			local class = activity.registry.ArtItmClasses[index];
			local preset = activity.registry.ArtItmPresets[index];
			local module = activity.registry.ArtItmModules[index];

			if activity.factions.isEntityUnlocked(activity, "Blackprint", class, preset, module) then
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Class"] = class;
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Preset"] = preset;
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Module"] = module;
				registeredCharacteristics[count] = class .. "_" .. preset .. "_" .. module;
				count = count + 1;
			end
		end

		-- Add random artifact items
		for i = 1, math.random(math.floor(math.sqrt(#activity.registry.ArtItmPresets))) do
			local index = math.random(#activity.registry.ArtItmPresets);
			local class = activity.registry.ArtItmClasses[index];
			local preset = activity.registry.ArtItmPresets[index];
			local module = activity.registry.ArtItmModules[index];
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if preset and math.random() < (1 / i) and not isduplicate then
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Class"] = class;
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Preset"] = preset;
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Module"] = module;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	-- Add completely random items
	-- Store faction and index of generic participant faction items
	for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
		local faction = activity.factions.getPlayerFaction(activity, i);

		for index = 1, #activity.registry.ItmNames[faction] do
			local class = activity.registry.ItmClasses[faction][index] or (print(faction .. "'s item " .. activity.registry.ItmPresets[faction][index] .. " class unspecified.") or "HDFirearm");
			local preset = activity.registry.ItmPresets[faction][index];
			local module = activity.registry.ItmModules[faction][index] or (ActivityMan:PauseActivity(true, false) or error(faction .. "'s item " .. activity.registry.ItmPresets[faction][index] .. " module unspecified..."));
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			local power = activity.registry.ItmPowers[faction][index];

			if not isduplicate and preset and (power == 0 or power > math.random(4, 6)) and math.random() < (activity.constants.BlackMarketItemVariety / count) then
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Faction"] = faction;
				activity.GS["BlackMarket" .. location .. "Item" .. count .. "Index"] = index;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	activity.GS["BlackMarket" .. location .. "ItemCount"] = count;
	activity.GS["BlackMarket" .. location .. "ItemsLastRefresh"] = activity.GS["Time"];
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.refreshBlackMarketActors(activity, location)
	local registeredCharacteristics = {};
	local count = 1;
	
	for i = 1, 100 do
		activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Class"] = nil;
		activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Preset"] = nil;
		activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Module"] = nil;
		activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Faction"] = nil;
		activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Index"] = nil;
	end

	-- Add known artifact actors
	-- Store artifacts precisely, they are not stable between loads
	if #activity.registry.ArtActPresets > 0 then
		for index = 1, #activity.registry.ArtActPresets do
			local class = activity.registry.ArtActClasses[index];
			local preset = activity.registry.ArtActPresets[index];
			local module = activity.registry.ArtActModules[index];

			if activity.factions.isEntityUnlocked(activity, "Blackprint", class, preset, module) then
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Class"] = class;
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Preset"] = preset;
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Module"] = module;
				registeredCharacteristics[count] = class .. "_" .. preset .. "_" .. module;
				count = count + 1;
			end
		end

		-- Add random artifact actors
		for i = 1, math.random(math.floor(math.sqrt(#activity.registry.ArtActPresets))) do
			local index = math.random(#activity.registry.ArtActPresets);
			local class = activity.registry.ArtActClasses[index];
			local preset = activity.registry.ArtActPresets[index];
			local module = activity.registry.ArtActModules[index];
			local characteristic = class .. "_" .. preset .. "_" .. module;

			local isduplicate = false;
			for j = 1, #registeredCharacteristics do
				if characteristic == registeredCharacteristics[j] then
					isduplicate = true;
					break;
				end
			end

			if preset and math.random() < (activity.constants.BlackMarketCloneVariety / count) and not isduplicate then
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Class"] = class;
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Preset"] = preset;
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Module"] = module;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	-- Add completely random actors
	-- Store faction and index of generic participant faction actors
	for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
		local faction = activity.factions.getPlayerFaction(activity, i);

		for index = 1, #activity.registry.ActNames[faction] do
			local class = activity.registry.ActClasses[faction][index] or (print(faction .. "'s actor " .. activity.registry.ActPresets[faction][index] .. " class unspecified.") or "AHuman");
			local preset = activity.registry.ActPresets[faction][index];
			local module = activity.registry.ActModules[faction][index] or (ActivityMan:PauseActivity(true, false) or error(faction .. "'s actor " .. activity.registry.ActPresets[faction][index] .. " module unspecified..."));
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
				and activity.registry.ActTypes[faction][index] ~= activity.constants.ActorTypes.TURRET
				and activity.registry.ActPowers[faction][index] > math.random(4, 6)
				and math.random() < (activity.constants.BlackMarketCloneVariety / count)
			then
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Faction"] = faction;
				activity.GS["BlackMarket" .. location .. "Actor" .. count .. "Index"] = index;
				registeredCharacteristics[count] = characteristic;
				count = count + 1;
			end
		end
	end

	activity.GS["BlackMarket" .. location .. "ActorsCount"] = count;
	activity.GS["BlackMarket" .. location .. "ActorsLastRefresh"] = activity.GS["Time"];
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.getItemBlackMarketArray(activity, makefilters)
	-- Find out if we need to create a list of available items for this black market
	local location = activity.GS["Location"];
	local time = tonumber(activity.GS["Time"]);
	local lastRefresh = tonumber(activity.GS["BlackMarket" .. location .. "ItemsLastRefresh"]);
	local refreshNeeded = lastRefresh == nil or lastRefresh + activity.constants.BlackMarketRefreshInterval < time;

	-- Refresh black market listings
	if refreshNeeded then
		Storage.refreshBlackMarketItems(activity, location);
	end

	-- Fill array
	local count = tonumber(activity.GS["BlackMarket" .. location .. "ItemCount"]) or 0;
	local items = {};

	for i = 1, count do
		local item = {};
		local faction = activity.GS["BlackMarket" .. location .. "Item" .. i .. "Faction"];
		local index = tonumber(activity.GS["BlackMarket" .. location .. "Item" .. i .. "Index"]);
		local fundFactor = math.sqrt(activity.economy.getPlayerGold(activity, 0)) * RangeRand(0.5, 0.75) * activity.constants.BlackMarketPriceMultiplier;

		-- A typical item has a faction associated, a black market item is referenced by index alone, an artifact is referenced only be preset info
		if faction then
			item.Faction = activity.registry.FactionNames[faction];

			item.Class = activity.registry.ItmClasses[faction][index] or (print(faction .. "'s item " .. (activity.registry.ItmPresets[faction][index] or "ERR") .. " class unspecified.") or "HDFirearm");
			item.Preset = activity.registry.ItmPresets[faction][index];
			item.Module = activity.registry.ItmModules[faction][index];
			item.Description = activity.registry.ItmDescriptions[faction][index] or "DESCRIPTION UNAVAILABLE";
			item.Price = math.max(activity.formatting.truncateNumber(activity.registry.ItmPrices[faction][index] * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1), activity.constants.UnknownItemPrice);
			item.Type = activity.registry.ItmTypes[faction][index];

			table.insert(items, item);
		elseif index then
			item.Faction = "[[Black Market]]";

			item.Class = activity.registry.BlackMarketItmClasses[index];
			item.Preset = activity.registry.BlackMarketItmPresets[index];
			item.Module = activity.registry.BlackMarketItmModules[index];
			item.Description = activity.registry.BlackMarketItmDescriptions[index] or "DESCRIPTION UNAVAILABLE";
			item.Price = math.max(activity.formatting.truncateNumber(activity.registry.BlackMarketItmPrices[index] * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1), activity.constants.UnknownItemPrice);
			item.Type = activity.registry.BlackMarketItmTypes[index];

			table.insert(items, item);
		else
			local class = activity.GS["BlackMarket" .. location .. "Item" .. i .. "Class"] or "";
			local preset = activity.GS["BlackMarket" .. location .. "Item" .. i .. "Preset"] or "";
			local module = activity.GS["BlackMarket" .. location .. "Item" .. i .. "Module"] or "";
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

	-- Sort items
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.getCloneBlackMarketArray(activity, makefilters)
	-- Find out if we need to create a list of available actors for this black market
	local location = activity.GS["Location"];
	local time = tonumber(activity.GS["Time"]);
	local lastRefresh = tonumber(activity.GS["BlackMarket" .. location .. "ActorsLastRefresh"]);
	local refreshNeeded = lastRefresh == nil or lastRefresh + activity.constants.BlackMarketRefreshInterval < time;

	-- Refresh black market listings
	if refreshNeeded then
		Storage.refreshBlackMarketActors(activity, location);
	end

	local count = tonumber(activity.GS["BlackMarket" .. location .. "ActorsCount"]) or 0;
	local actors = {};

	for i = 1, count do
		local actor = {};
		local faction = activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Faction"];
		local index = tonumber(activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Index"]);
		local fundFactor = math.sqrt(activity.economy.getPlayerGold(activity, 0)) * RangeRand(0.75, 1.0) * activity.constants.BlackMarketPriceMultiplier;

		if faction then
			actor["Faction"] = activity.registry.FactionNames[faction];

			actor["Class"] = activity.registry.ActClasses[faction][index] or "AHuman";
			actor["Preset"] = activity.registry.ActPresets[faction][index];
			actor["Module"] = activity.registry.ActModules[faction][index];
			actor["Description"] = activity.registry.ActDescriptions[faction][index] or "DESCRIPTION UNAVAILABLE";
			actor["Price"] = math.max(activity.formatting.truncateNumber(activity.registry.ActPrices[faction][index] * activity.constants.BlackMarketPriceMultiplier + fundFactor, 1), activity.constants.UnknownActorPrice);
			actor["Type"] = activity.registry.ActTypes[faction][index];

			table.insert(actors, actor);
		elseif index then
		else
			local class = activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Class"] or "";
			local preset = activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Preset"] or "";
			local module = activity.GS["BlackMarket" .. location .. "Actor" .. i .. "Module"] or "";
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
				--actor["Type"] = CF.ActorTypes.ANY;

				table.insert(actors, actor);
			end
		end
	end

	-- Sort actors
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

		-- Array for all items
		filterSets[activity.constants.ActorTypes.ANY] = {};
		filterSets[activity.constants.ActorTypes.LIGHT] = {};
		filterSets[activity.constants.ActorTypes.HEAVY] = {};
		filterSets[activity.constants.ActorTypes.ARMOR] = {};
		filterSets[activity.constants.ActorTypes.TURRET] = {};

		for index = 1, #actors do
			table.insert(filterSets[activity.constants.ActorTypes.ANY], index);

			-- Add item to specific list
			local type = actors[index]["Type"];
			if type ~= nil and type ~= activity.constants.ActorTypes.ANY then
				table.insert(filterSets[type], index);
			end
		end
	end

	return actors, filterSets;
end
-----------------------------------------------------------------------
--	Counts used storage units in storage array
-----------------------------------------------------------------------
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
	-- Find item in storage array
	local found = 0;
	local isnew = false;

	--print (preset)
	--print (class)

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
-----------------------------------------------------------------------
--	Returns a sorted array of the stored clones' records, each with the UniqueID of the clone it describes.
-----------------------------------------------------------------------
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

	-- Sort clones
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
--	Returns the game state's backup records of clone storage.
-----------------------------------------------------------------------
function Storage.readClonesBackup(activity)
	local clones = {};

	-- Copy clones
	for i = 1, activity.constants.MaxClones do
		if activity.GS["ClonesStorage" .. i .. "Preset"] ~= nil then
			local clone = {};
			clone.Preset = activity.GS["ClonesStorage" .. i .. "Preset"];
			clone.Class = activity.GS["ClonesStorage" .. i .. "Class"];
			clone.Module = activity.GS["ClonesStorage" .. i .. "Module"];
			clone.XP = activity.GS["ClonesStorage" .. i .. "XP"];
			clone.Identity = activity.GS["ClonesStorage" .. i .. "Identity"];
			clone.Player = activity.GS["ClonesStorage" .. i .. "Player"];
			clone.Prestige = activity.GS["ClonesStorage" .. i .. "Prestige"];
			clone.Name = activity.GS["ClonesStorage" .. i .. "Name"];
			
			for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
				clone[limbName] = activity.GS["ClonesStorage" .. i .. limbName];
			end

			clone.Items = {};

			for itm = 1, activity.constants.MaxStoredActorInventory do
				if activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Preset"] ~= nil then
					local item = {};
					item.Preset = activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Preset"];
					item.Class = activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Class"];
					item.Module = activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Module"];
					table.insert(clone.Items, item);
				else
					break;
				end
			end

			table.insert(clones, clone);
		else
			break;
		end
	end

	return clones;
end
-----------------------------------------------------------------------
--	Makes a clone off-scene from a record. Its preset's scripts will give it their items when it first enters a scene.
-----------------------------------------------------------------------
function Storage.makeClone(activity, clone)
	local limbData = {};

	for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
		limbData[limbName] = clone[limbName];
	end

	local actor = activity.spawning.makeActor(activity, clone.Class, clone.Preset, clone.Module, clone.XP, clone.Identity, clone.Player, clone.Prestige, clone.Name, limbData);

	if actor then
		actor.Team = activity.constants.PlayerTeam;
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
-----------------------------------------------------------------------
--	Fills a clone store with what the game state's backup record of clone storage lists.
-----------------------------------------------------------------------
function Storage.restoreCloneStoreBackup(activity, store)
	for _, clone in ipairs(Storage.readClonesBackup(activity)) do
		local actor = Storage.makeClone(activity, clone);

		if actor then
			store:AddInventoryItem(actor);
		end
	end
end
-----------------------------------------------------------------------
--	Returns the clone store, the clones panel.
-----------------------------------------------------------------------
function Storage.getCloneStore(activity)
	return Storage.getStore(activity, "clones", "Clones Control Panel", Storage.restoreCloneStoreBackup);
end
-----------------------------------------------------------------------
--	Puts in clone storage an actor out of every scene, owned by Lua.
-----------------------------------------------------------------------
function Storage.storeClone(activity, actor)
	if actor then
		Storage.getCloneStore(activity):AddInventoryItem(actor);
	end
end
-----------------------------------------------------------------------
--	Returns the stored clone of the given UniqueID, left in storage.
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
--	Counts used clones in clone array
-----------------------------------------------------------------------
function Storage.countUsedClonesInArray(arr)
	return #arr;
end
-----------------------------------------------------------------------
--	Saves array of stored items to game state
-----------------------------------------------------------------------
function Storage.setClonesArray(activity, clones)
	-- Clean clones
	for i = 1, activity.constants.MaxClones do
		activity.GS["ClonesStorage" .. i .. "Preset"] = nil;
		activity.GS["ClonesStorage" .. i .. "Class"] = nil;
		activity.GS["ClonesStorage" .. i .. "Module"] = nil;
		activity.GS["ClonesStorage" .. i .. "XP"] = nil;
		activity.GS["ClonesStorage" .. i .. "Identity"] = nil;
		activity.GS["ClonesStorage" .. i .. "Player"] = nil;
		activity.GS["ClonesStorage" .. i .. "Prestige"] = nil;
		activity.GS["ClonesStorage" .. i .. "Name"] = nil;

		for _, classLimbs in pairs(activity.units.limbIDs) do
			for _, limbName in ipairs(classLimbs) do
				activity.GS["ClonesStorage" .. i .. limbName] = nil;
			end
		end

		for itm = 1, activity.constants.MaxStoredActorInventory do
			activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Preset"] = nil;
			activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Class"] = nil;
			activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Module"] = nil;
		end
	end

	-- Save clones
	for i = 1, #clones do
		local clone = clones[i];
		activity.GS["ClonesStorage" .. i .. "Preset"] = clone.Preset;
		activity.GS["ClonesStorage" .. i .. "Class"] = clone.Class;
		activity.GS["ClonesStorage" .. i .. "Module"] = clone.Module;
		activity.GS["ClonesStorage" .. i .. "XP"] = clone.XP;
		activity.GS["ClonesStorage" .. i .. "Identity"] = clone.Identity;
		activity.GS["ClonesStorage" .. i .. "Player"] = clone.Player;
		activity.GS["ClonesStorage" .. i .. "Prestige"] = clone.Prestige;
		activity.GS["ClonesStorage" .. i .. "Name"] = clone.Name;
		
		for _, limbName in ipairs(activity.units.limbIDs[clone.Class]) do
			activity.GS["ClonesStorage" .. i .. limbName] = clone[limbName];
		end

		for itm = 1, #clone.Items do
			local item = clone.Items[itm];
			activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Preset"] = item.Preset;
			activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Class"] = item.Class;
			activity.GS["ClonesStorage" .. i .. "Item" .. itm .. "Module"] = item.Module;
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.clearOnboard(activity)
	for i = 1, tonumber(activity.GS["Onboard#"]) or activity.constants.MaxSavedActors do
		activity.GS["Onboard" .. i .. "Preset"] = nil;
		activity.GS["Onboard" .. i .. "Class"] = nil;
		activity.GS["Onboard" .. i .. "Module"] = nil;
		activity.GS["Onboard" .. i .. "X"] = nil;
		activity.GS["Onboard" .. i .. "Y"] = nil;
		activity.GS["Onboard" .. i .. "XP"] = nil;
		activity.GS["Onboard" .. i .. "Identity"] = nil;
		activity.GS["Onboard" .. i .. "Player"] = nil;
		activity.GS["Onboard" .. i .. "Prestige"] = nil;
		activity.GS["Onboard" .. i .. "Name"] = nil;
		
		for _, classLimbs in pairs(activity.units.limbIDs) do
			for _, limbName in ipairs(classLimbs) do
				activity.GS["Onboard" .. i .. limbName] = nil;
			end
		end

		for j = 1, tonumber(activity.GS["Onboard" .. i .. "Item#"]) or activity.constants.MaxSavedItemsPerActor do
			activity.GS["Onboard" .. i .. "Item" .. j .. "Preset"] = nil;
			activity.GS["Onboard" .. i .. "Item" .. j .. "Class"] = nil;
			activity.GS["Onboard" .. i .. "Item" .. j .. "Module"] = nil;
		end

		activity.GS["Onboard" .. i .. "Item#"] = nil;
	end

	activity.GS["Onboard#"] = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.clearDeployed(activity)
	for i = 1, tonumber(activity.GS["Deployed#"]) or activity.constants.MaxSavedActors do
		activity.GS["Deployed" .. i .. "Preset"] = nil;
		activity.GS["Deployed" .. i .. "Class"] = nil;
		activity.GS["Deployed" .. i .. "Module"] = nil;
		activity.GS["Deployed" .. i .. "X"] = nil;
		activity.GS["Deployed" .. i .. "Y"] = nil;
		activity.GS["Deployed" .. i .. "XP"] = nil;
		activity.GS["Deployed" .. i .. "Identity"] = nil;
		activity.GS["Deployed" .. i .. "Player"] = nil;
		activity.GS["Deployed" .. i .. "Prestige"] = nil;
		activity.GS["Deployed" .. i .. "Name"] = nil;
		
		for _, classLimbs in pairs(activity.units.limbIDs) do
			for _, limbName in ipairs(classLimbs) do
				activity.GS["Deployed" .. i .. limbName] = nil;
			end
		end

		for j = 1, tonumber(activity.GS["Deployed" .. i .. "Item#"]) or activity.constants.MaxSavedItemsPerActor do
			activity.GS["Deployed" .. i .. "Item" .. j .. "Preset"] = nil;
			activity.GS["Deployed" .. i .. "Item" .. j .. "Class"] = nil;
			activity.GS["Deployed" .. i .. "Item" .. j .. "Module"] = nil;
		end

		activity.GS["Deployed" .. i .. "Item#"] = nil;
	end

	activity.GS["Deployed#"] = nil;
end
-----------------------------------------------------------------------
--	
-----------------------------------------------------------------------
function Storage.putTurretToStorageArray(arr, preset, class, module)
	-- Find item in storage array
	local found = 0;
	local isnew = false;

	--print (preset)
	--print (class)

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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.getTurretsArray(activity)
	local arr = {};

	-- Copy
	for i = 1, activity.constants.MaxTurrets do
		if activity.GS["TurretsStorage" .. i .. "Preset"] ~= nil then
			arr[i] = {};
			arr[i].Preset = activity.GS["TurretsStorage" .. i .. "Preset"];
			arr[i].Class = activity.GS["TurretsStorage" .. i .. "Class"];
			arr[i].Module = activity.GS["TurretsStorage" .. i .. "Module"];
			arr[i].Count = tonumber(activity.GS["TurretsStorage" .. i .. "Count"]);
		else
			break;
		end
	end

	-- Sort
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
-----------------------------------------------------------------------
--	Counts used clones in clone array
-----------------------------------------------------------------------
function Storage.countUsedTurretsInArray(arr)
	local count = 0;

	for i = 1, #arr do
		count = count + arr[i].Count;
	end

	return count;
end
-----------------------------------------------------------------------
--	Saves array of stored items to game state
-----------------------------------------------------------------------
function Storage.setTurretsArray(activity, arr)
	-- Clean clones
	for i = 1, activity.constants.MaxTurrets do
		activity.GS["TurretsStorage" .. i .. "Preset"] = nil;
		activity.GS["TurretsStorage" .. i .. "Class"] = nil;
		activity.GS["TurretsStorage" .. i .. "Module"] = nil;
		activity.GS["TurretsStorage" .. i .. "Count"] = nil;
	end

	-- Save
	for i = 1, #arr do
		if activity.GS["TurretsStorage" .. i .. "Preset"] == "Remove turret" then
			break;
		else
			activity.GS["TurretsStorage" .. i .. "Preset"] = arr[i].Preset;
			activity.GS["TurretsStorage" .. i .. "Class"] = arr[i].Class;
			activity.GS["TurretsStorage" .. i .. "Module"] = arr[i].Module;
			activity.GS["TurretsStorage" .. i .. "Count"] = arr[i].Count;
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.putBombToStorageArray(arr, preset, class, module)
	-- Find item in storage array
	local found = 0;
	local isnew = false;

	--print (preset)
	--print (class)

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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.getBombsArray(activity)
	local arr = {};

	-- Copy
	for i = 1, activity.constants.MaxBombs do
		if activity.GS["BombsStorage" .. i .. "Preset"] ~= nil then
			arr[i] = {};
			arr[i].Preset = activity.GS["BombsStorage" .. i .. "Preset"];
			arr[i].Class = activity.GS["BombsStorage" .. i .. "Class"];
			arr[i].Module = activity.GS["BombsStorage" .. i .. "Module"];
			arr[i].Count = tonumber(activity.GS["BombsStorage" .. i .. "Count"]);
		else
			break;
		end
	end

	-- Sort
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.countUsedBombsInArray(arr)
	local count = 0;

	for i = 1, #arr do
		count = count + arr[i].Count;
	end

	return count;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function Storage.setBombsArray(activity, arr)
	-- Clean clones
	for i = 1, activity.constants.MaxBombs do
		activity.GS["BombsStorage" .. i .. "Preset"] = nil;
		activity.GS["BombsStorage" .. i .. "Class"] = nil;
		activity.GS["BombsStorage" .. i .. "Module"] = nil;
		activity.GS["BombsStorage" .. i .. "Count"] = nil;
	end

	-- Save
	for i = 1, #arr do
		if activity.GS["BombsStorage" .. i .. "Preset"] == "Remove Bomb" then
			break;
		else
			activity.GS["BombsStorage" .. i .. "Preset"] = arr[i].Preset;
			activity.GS["BombsStorage" .. i .. "Class"] = arr[i].Class;
			activity.GS["BombsStorage" .. i .. "Module"] = arr[i].Module;
			activity.GS["BombsStorage" .. i .. "Count"] = arr[i].Count;
		end
	end
end

return Storage;
