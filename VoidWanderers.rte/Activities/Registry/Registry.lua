local Registry = {};

function Registry.load(activity)
	activity.legacyCF.store = activity.legacyCF.createStore(activity);
	activity.registry = {
		itemsToRemove = {},
		discardableItems = {},
		bombs = {},
		blackMarket = {},
		artifactItems = {},
		artifactActors = {},
		quantum = {},
		sceneModules = {},
	};

	activity.legacyCF.runContent(activity, function()
		local store = activity.legacyCF.store;
		local suppliedBy = {};
		local defaults = {};
		local factionOrder = {};
		local legacyFactionsSeen = 0;

		local function reserve(id)
			for _, faction in ipairs(factionOrder) do
				if faction == id then
					return;
				end
			end

			table.insert(factionOrder, id);
		end

		--Factions an old script declares are listed where it ran.
		local function reserveLegacyFactions()
			for i = legacyFactionsSeen + 1, #store.Factions do
				reserve(store.Factions[i]);
			end

			legacyFactionsSeen = #store.Factions;
		end

		--A table a file returns supplies data, and the factions it names are listed where it was read.
		local function supply(supplier, data)
			reserveLegacyFactions();

			if type(data) == "table" then
				suppliedBy[supplier] = suppliedBy[supplier] or {};
				table.insert(suppliedBy[supplier], data);

				local ids = {};

				for id in pairs(type(data.factions) == "table" and data.factions or {}) do
					table.insert(ids, id);
				end

				table.sort(ids);

				for _, id in ipairs(ids) do
					reserve(id);
				end
			end
		end

		local definitions = dofile("VoidWanderers.rte/Activities/Registry/Definitions.lua").create(activity, function(id)
			reserveLegacyFactions();
			reserve(id);
		end);

		--What a file defines belongs to the module it supports, whoever supplies the file.
		local function runFile(supplier, moduleName, path)
			local chunk, message = loadfile(path);
			local isRead, data = chunk ~= nil, message;

			if chunk then
				setfenv(chunk, definitions:environment(moduleName, function(includedPath)
					runFile(supplier, moduleName, includedPath);
				end));
				isRead, data = pcall(chunk);
			end

			if not isRead then
				print("ERROR: Void Wanderers support " .. path .. " could not be read past this: " .. tostring(data));
				return;
			end

			supply(supplier, data);

			for i = 1, type(data) == "table" and #data or 0 do
				runFile(supplier, moduleName, data[i]);
			end
		end

		local function runIndex(supplier, moduleName, path)
			print("Void Wanderers index " .. path);
			runFile(supplier, moduleName, path);
		end

		local modules = { PresetMan:GetDataModule(PresetMan:GetModuleID("VoidWanderers.rte")) };

		for module in PresetMan.Modules do
			if module.FileName ~= "VoidWanderers.rte" then
				table.insert(modules, module);
			end
		end

		for _, module in ipairs(modules) do
			local name = module.FileName:gsub("%.rte$", "");
			local ownIndex = module.FileName .. "/Support/VoidWanderers/Index.lua";
			local supportIndex = "VoidWanderers.rte/Support/" .. name .. "/Index.lua";
			local factionFile = module.FileName .. "/FactionFiles/" .. name .. ".lua";

			if LuaMan:FileExists(ownIndex) then
				runIndex(module.FileName, module.FileName, ownIndex);
			else
				if LuaMan:FileExists(factionFile) then
					print("Loading native faction file: " .. module.FriendlyName);
					dofile(factionFile);
					reserveLegacyFactions();
				end

				if LuaMan:FileExists(supportIndex) then
					runIndex("VoidWanderers.rte", module.FileName, supportIndex);
				end
			end

			if module.IsFaction then
				reserve(module.FriendlyName);
				table.insert(defaults, {
					id = module.FriendlyName,
					module = module.FileName,
					record = { modules = { "Base.rte", module.FileName }, description = module.Description },
				});
			end
		end

		--Unqualified lookup finds the scene of the earliest module, so that one owns the bare name.
		local sceneModules = activity.registry.sceneModules;
		local sceneLocations = {};

		for module in PresetMan.Modules do
			for scene in PresetMan:GetAllEntitiesOfGroup("All", "Scene", PresetMan:GetModuleID(module.FileName)) do
				local qualified = module.FileName .. "/" .. scene.PresetName;

				if not sceneModules[qualified] then
					sceneModules[qualified] = module.FileName;
					sceneModules[scene.PresetName] = sceneModules[scene.PresetName] or module.FileName;

					local path = activity.locations.supportPath(activity, module.FileName, scene.PresetName);

					if LuaMan:FileExists(path) then
						local chunk, message = loadfile(path);

						if chunk then
							table.insert(sceneLocations, { id = activity.locations.idOfScene(activity, module.FileName, scene.PresetName), record = chunk() });
						else
							print("ERROR: Void Wanderers location " .. path .. " could not be read, so it was skipped: " .. tostring(message));
						end
					end
				end
			end
		end

		local supplied = {};

		for module in PresetMan.Modules do
			for _, data in ipairs(suppliedBy[module.FileName] or {}) do
				table.insert(supplied, data);
			end
		end

		local listings = dofile("VoidWanderers.rte/Activities/Registry/Listings.lua");
		local presets = listings.presets();
		table.insert(supplied, activity.legacyCF.translate(activity, presets));
		table.insert(supplied, listings.derivedArtifacts());

		local records = dofile("VoidWanderers.rte/Activities/Registry/Records.lua");
		records.buildMusic(activity, supplied);
		records.buildPirateBands(activity, supplied, presets);
		records.buildEncounters(activity, supplied);
		records.buildPointGroups(activity, supplied);
		records.buildLocationKinds(activity, supplied);
		records.buildMissions(activity, supplied);
		records.buildPlanets(activity, supplied);
		records.buildLocations(activity, supplied, sceneLocations);
		records.buildVessels(activity, supplied);

		dofile("VoidWanderers.rte/Activities/Registry/FactionRecords.lua").apply(activity, supplied, defaults, factionOrder, presets, listings, definitions);
		listings.apply(activity, supplied, presets);
	end);

	activity.legacyCF.project(activity);
end

return Registry;
