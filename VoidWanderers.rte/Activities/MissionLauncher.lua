-----------------------------------------------------------------------
-----------------------------------------------------------------------
-- Checks whether the mission can be started from a given scene.
-----------------------------------------------------------------------
function VoidWanderers:IsCompatibleScene(scene)
	return (scene.ClassName == "Scene" and scene.PresetName == "Void Wanderers" and scene.ModuleName == "VoidWanderers.rte");
end
-----------------------------------------------------------------------
-- This starts the whole deal.
-----------------------------------------------------------------------
function VoidWanderers:StartActivity(isNewGame)
	print("VoidWanderers:StartActivity");
	
	self.BuyMenuEnabled = false;

	-- TODO: Remove by pre 7, make em figure it out themselves
	-- Localize substring function so it isn't taken from the global table
	local sub = string.sub;
	
	-- Intercept indexes of CF_ anything and route them to the table instead
	setmetatable(_G, {
		__index = function(table, key)
			if sub(key, 1, 3) == "CF_" and CF then
				key = sub(key, 4, -1);
				
				if key == "FactionTypes" then
					key = "FactionNatureTypes";
				elseif key == "Brains" then
					key = "BrainPresets";
				elseif key == "Crafts" then
					key = "CraftPresets";
				end

				return rawget(CF, key);
			end

			return rawget(table, key);
		end,
		__newindex = function(table, key, value)
			if sub(key, 1, 3) == "CF_" and CF then
				rawset(CF, sub(key, 4, -1), value);
				return;
			end

			rawset(table, key, value);
			return;
		end,
	});
	
	-- Save Load Handler
	self.saveLoadHandler = dofile("VoidWanderers.rte/Activities/Utility/SaveLoadHandler.lua");
	self.saveLoadHandler:Initialize(false);
	
	-- Whether or not this is the first frame of a fire-press
	self.firePressState = {};
	self.pressStates = {
		NOT_PRESSED = 0,
		FRESH = 1,
		STALE = 2,
	};

	-- Check delta time and fix it to avoid problems with fonts
	-- this maddens me
	if TimerMan.DeltaTimeMS >= 25 then
		print("Incorrect delta time, fixed");
		TimerMan.DeltaTimeSecs = 0.0166667;
	end

	self.basePath = self.ModuleName .. "/Activities/";
	self.libPath = self.ModuleName .. "/Scripts/";
	self.panelPath = self.basePath .. "/Panels/";
	self.formPath = self.basePath .. "/Forms/";
	
	-- Panel behaviors have to be defined every time because they are methods of this activity
	-- The config libraries are also loaded every time to overwrite old versions of functions
	dofile(self.libPath .. "Lib_Generic.lua");
	dofile(self.libPath .. "Lib_Config.lua");
	dofile(self.libPath .. "Lib_Spawn.lua");
	dofile(self.libPath .. "Lib_Storage.lua");
	dofile(self.panelPath .. "Panel_Clones.lua");
	dofile(self.panelPath .. "Panel_Ship.lua");
	dofile(self.panelPath .. "Panel_Beam.lua");
	dofile(self.panelPath .. "Panel_Storage.lua");
	dofile(self.panelPath .. "Panel_ItemShop.lua");
	dofile(self.panelPath .. "Panel_CloneShop.lua");
	dofile(self.panelPath .. "Panel_LZ.lua");
	dofile(self.panelPath .. "Panel_Brain.lua");
	dofile(self.panelPath .. "Panel_Turrets.lua");
	dofile(self.panelPath .. "Panel_Bombs.lua");

	-- Now that all the libraries are loaded, it should be safe, this function basically boots the game
	CF.InitFactions(self);
	
	-- If this is a new game, IE restart or initial start, then open the correct form and scene
	-- Otherwise, the engine has already restored the saved scene and its MOs, so only the tactics script resumes
	if isNewGame then
		print("VoidWanderers:StartActivity: Detected new game");
		self.formToLoad = "FormStart.lua";
		self.sceneToLaunch = "Void Wanderers";
		self.modeToLaunch = "Strategy";
	else
		print("VoidWanderers:StartActivity: Detected load game");
		self.GS = self:loadSaveData();
		self.modeToResume = "Tactics";
	end
end
-----------------------------------------------------------------------
-- Pause Activity
-----------------------------------------------------------------------
function VoidWanderers:PauseActivity(pause)
	print("PAUSE! -- VoidWanderers:PauseActivity()!");
end
-----------------------------------------------------------------------
-- End Activity
-----------------------------------------------------------------------
function VoidWanderers:EndActivity()
	print("END! -- VoidWanderers:EndActivity()!");
end
-----------------------------------------------------------------------
-- Update Activity
-----------------------------------------------------------------------
function VoidWanderers:UpdateActivity()
	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		local cont = self:GetPlayerController(player);

		if cont:IsState(Controller.WEAPON_FIRE) then
			if self.firePressState[player] == self.pressStates.NOT_PRESSED then
				self.firePressState[player] = self.pressStates.FRESH;
			else
				self.firePressState[player] = self.pressStates.STALE;
			end
		else
			self.firePressState[player] = self.pressStates.NOT_PRESSED;
		end
	end

	local deploymentToSerialize = self.deploymentToSerialize;
	
	if deploymentToSerialize then
		CF.ClearDeployed(self.GS);
		self.deployedActors = {};
		local returningUnits = 0;

		for _, actor in ipairs(deploymentToSerialize) do
			if actor and actor.Team == CF.PlayerTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				returningUnits = returningUnits + 1;
				self.GS["Deployed" .. returningUnits .. "Preset"] = actor.PresetName;
				self.GS["Deployed" .. returningUnits .. "Class"] = actor.ClassName;
				self.GS["Deployed" .. returningUnits .. "Module"] = actor.ModuleName;
				self.GS["Deployed" .. returningUnits .. "XP"] = actor:GetNumberValue("VW_XP");
				self.GS["Deployed" .. returningUnits .. "Identity"] = actor:GetNumberValue("Identity");
				self.GS["Deployed" .. returningUnits .. "Player"] = actor:GetNumberValue("VW_BrainOfPlayer");
				self.GS["Deployed" .. returningUnits .. "Prestige"] = actor:GetNumberValue("VW_Prestige");
				self.GS["Deployed" .. returningUnits .. "Name"] = actor:GetStringValue("VW_Name");
				
				for _, limbName in ipairs(CF.LimbIDs[actor.ClassName]) do
					self.GS["Deployed" .. returningUnits .. limbName] = CF.GetLimbData(actor, limbName);
				end

				local pre, cls, mdl = CF.GetInventory(actor);
				self.GS["Deployed" .. returningUnits .. "Item#"] = #pre;

				for j = 1, #pre do
					self.GS["Deployed" .. returningUnits .. "Item" .. j .. "Preset"] = pre[j];
					self.GS["Deployed" .. returningUnits .. "Item" .. j .. "Class"] = cls[j];
					self.GS["Deployed" .. returningUnits .. "Item" .. j .. "Module"] = mdl[j];
				end

				self.deployedActors[returningUnits] = actor:Clone();
			end
		end

		self.GS["Deployed#"] = returningUnits;
		self.deploymentToSerialize = nil;
	end

	local onboardToSerialize = self.onboardToSerialize;

	if onboardToSerialize then
		CF.ClearOnboard(self.GS);
		local returningUnits = 0;

		for _, actor in ipairs(onboardToSerialize) do
			if actor.Team == CF.PlayerTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				returningUnits = returningUnits + 1;
				self.GS["Onboard" .. returningUnits .. "Preset"] = actor.PresetName;
				self.GS["Onboard" .. returningUnits .. "Class"] = actor.ClassName;
				self.GS["Onboard" .. returningUnits .. "Module"] = actor.ModuleName;
				self.GS["Onboard" .. returningUnits .. "XP"] = actor:GetNumberValue("VW_XP");
				self.GS["Onboard" .. returningUnits .. "Identity"] = actor:GetNumberValue("Identity");
				self.GS["Onboard" .. returningUnits .. "Player"] = actor:GetNumberValue("VW_BrainOfPlayer");
				self.GS["Onboard" .. returningUnits .. "Prestige"] = actor:GetNumberValue("VW_Prestige");
				self.GS["Onboard" .. returningUnits .. "Name"] = actor:GetStringValue("VW_Name");
				self.GS["Onboard" .. returningUnits .. "X"] = actor.Pos.X;
				self.GS["Onboard" .. returningUnits .. "Y"] = actor.Pos.Y;
				
				for _, limbName in ipairs(CF.LimbIDs[actor.ClassName]) do
					self.GS["Onboard" .. returningUnits .. limbName] = CF.GetLimbData(actor, limbName);
				end

				local pre, cls, mdl = CF.GetInventory(actor);
				self.GS["Onboard" .. returningUnits .. "Item#"] = #pre;

				for j = 1, #pre do
					self.GS["Onboard" .. returningUnits .. "Item" .. j .. "Preset"] = pre[j];
					self.GS["Onboard" .. returningUnits .. "Item" .. j .. "Class"] = cls[j];
					self.GS["Onboard" .. returningUnits .. "Item" .. j .. "Module"] = mdl[j];
				end
			end
		end

		self.GS["Onboard#"] = returningUnits;
		self.onboardToSerialize = nil;
	end

	if self.sceneToLaunch then
		self:launchScene(self.sceneToLaunch);
		self.sceneToLaunch = nil;
	end

	if self.modeToLaunch then
		self:launchMode(self.modeToLaunch, true);
		self.modeToLaunch = nil;
	end

	if self.modeToResume then
		self:launchMode(self.modeToResume, false);
		self.modeToResume = nil;
	end

	if self.formToLoad then
		self:loadForm(self.formToLoad);
		self.formToLoad = nil;
	end
	
	self.mode.update(self);
end
-----------------------------------------------------------------------
-- Save Activity
-----------------------------------------------------------------------
function VoidWanderers:OnSave()
	print("SAVE! -- VoidWanderers:OnSave()!");

	if self.GS then
		self.saveLoadHandler:SaveTableAsString("gameState", self.GS);
	end

	self:saveObject("missionData", self.mission);
	self:saveObject("ambientData", self.ambience);
	self:saveObject("encounterData", self.encounter);

	if self.vesselData then
		local vessel = {};

		for key, value in pairs(self.vesselData) do
			vessel[key] = value;
		end

		if self.vesselData.engines then
			vessel.engines = {};

			for i, engine in pairs(self.vesselData.engines) do
				vessel.engines[i] = engine.tag;
			end
		end

		self.saveLoadHandler:SaveTableAsString("vesselData", vessel);
	end

	if self.reportData then
		self.saveLoadHandler:SaveTableAsString("reportData", self.reportData);
	end

	local controlledActors = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		controlledActors[player + 1] = self:GetControlledActor(player);
	end

	self.saveLoadHandler:SaveTableAsString("controlledActors", controlledActors);
end
-----------------------------------------------------------------------
-- Message handling. The CF and GS bridges serve any script; the rest is the mode's.
-----------------------------------------------------------------------
function VoidWanderers:OnMessage(message, context)
	if message == "read_from_CF" then
		local temp = CF;
		local flag = false;
		
		-- Run down the path, flag for failure and break if something before the last step is nil or we run into a function
		for i = 1, #context[2] do
			temp = temp[context[2][i]];

			if (not temp and i ~= #context[2]) then
				flag = -1;
				break;
			elseif type(temp) == "function" then
				flag = -2;
				break;
			end
		end

		if flag then
			local message = "Default CF read error, this shouldn't be possible to encounter.";

			if flag == -1 then
				message = "Malformed path on CF read.";
			end

			if flag == -2 then
				message = "Trying to read function value on CF read, try call_in_CF instead.";
			end

			error(message);
			return;
		end
		
		ToMOSRotating(context[1]):SendMessage("return_from_activity", temp);
	elseif message == "write_to_CF" then
		local temp = CF;
		local flag = false;
		
		for i = 1, #context[1] - 1 do
			temp = temp[context[1][i]];

			if (not temp) then
				flag = -1
				break
			elseif type(temp) == "function" then
				flag = -2
				break
			end
		end

		if flag then
			local message = "Default CF write error, this shouldn't be possible to encounter.";

			if flag == -1 then
				message = "Malformed path on CF write.";
			end

			if flag == -2 then
				message = "Trying to overwrite function with value on CF write.";
			end

			error(message);
			return;
		end
		
		temp[context[1][#context[1]]] = context[2];
	elseif message == "read_from_GS" then
		ToMOSRotating(context[1]):SendMessage("return_from_activity", self.GS[context[2]]);
	elseif message == "write_to_GS" then
		local flag = false;
		local keyType = type(context[1]);
		local valueType = type(context[2]);

		if keyType ~= "string" then
			flag = -1;
		elseif type == "function" then
			flag = -2;
		elseif type == "table" or type == "userdata" then
			flag = -3;
		end

		if flag then
			local message = "Default GS write error, this shouldn't be possible to encounter.";

			if flag == -1 then
				message = "A key to the GS must be a string, as it is a key-value registry for save game data.";
			elseif flag == -2 then
				message = "Do not try to transfer functions, which you have evidently attempted to do.";
			elseif flag == -3 then
				message = "Do not try to write tables or userdata to the GS. The GS is a registry for stringifiable values.";
			end

			error(message);
			return;
		end
		
		self.GS[context[1]] = context[2];
	elseif message == "call_in_CF" then
		local temp = CF;
		local flag = false;
		
		for i = 1, #context[2] do
			temp = temp[context[2][i]];

			if (not temp) then
				flag = -1;
				break;
			elseif type(temp) ~= "function" then
				flag = -2;
				break;
			end
		end

		if flag then
			local message = "Default CF call error, this shouldn't be possible to encounter.";

			if flag == -1 then
				message = "Malformed path on CF remote call.";
			end

			if flag == -2 then
				message = "Trying to execute non-function value on CF remote call.";
			end

			error(message);
			return;
		end
		
		local target = context[1];
		local result = { temp(unpack(context[3])) };

		if target and target.ClassName and IsMovableObject(target) then
			ToMovableObject(target):SendMessage("return_from_activity", result);
		end
	elseif self.mode and self.mode.onMessage then
		self.mode.onMessage(self, message, context);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:CraftEnteredOrbit(orbitedCraft)
	if self.mode and self.mode.craftEnteredOrbit then
		self.mode.craftEnteredOrbit(self, orbitedCraft);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:saveObject(name, object)
	local saved = {};

	if object then
		for key, value in pairs(object) do
			saved[key] = value;
		end

		if object.save then
			object:save(self, saved);
		end
	end

	self.saveLoadHandler:SaveTableAsString(name, saved);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:loadObject(name)
	local object = self.saveLoadHandler:ReadSavedStringAsTable(name);

	if not object.scriptPath then
		return nil;
	end

	setmetatable(object, { __index = dofile(object.scriptPath) });

	if object.hydrate then
		object:hydrate(self);
	end

	return object;
end
-----------------------------------------------------------------------
-- Scene is case sensitive!
-----------------------------------------------------------------------
function VoidWanderers:launchScene(scene)
	print("VoidWanderers:launchScene: " .. scene);

	MovableMan:PurgeAllMOs();
	SceneMan:LoadScene(scene, true);

	for actor in MovableMan.AddedActors do
		if actor.ClassName ~= "ADoor" then
			actor.ToDelete = true;
		end
	end
end
-----------------------------------------------------------------------
-- Launches a new mode without leaving current activity.
-----------------------------------------------------------------------
function VoidWanderers:launchMode(name, isNewGame)
	print("VoidWanderers:launchMode: " .. name);

	if self.mode and self.mode.close then
		self.mode.close(self);
	end

	self.mode = dofile(self.basePath .. "Modes/" .. name .. ".lua");
	self.mode.start(self, isNewGame);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:loadForm(formToLoad)
	if self.form then
		self.form:Close(self.document, self);
	end

	self.form = dofile(self.formPath .. formToLoad);
	self.document.ui = self.form:Load(self.document, self);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:loadSaveData()
	local gsRead = self.saveLoadHandler:ReadSavedStringAsTable("gameState")

	if next(gsRead) ~= nil then
		CF.UpdateGameState(gsRead);
		return gsRead;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VoidWanderers:makeFreshGameState(playerFaction, cpus)
	local gameState = {};

	gameState["Time"] = tostring(0);
	gameState["Difficulty"] = self.Difficulty;
	gameState["FogOfWar"] = self:GetFogOfWarEnabled() and "True" or "False";
	gameState["AISkillPlayer"] = tostring(self:GetTeamAISkill(Activity.TEAM_1));
	gameState["AISkillCPU"] = tostring(self:GetTeamAISkill(Activity.TEAM_2));
	gameState["PlayerGold"] = tostring(math.floor(self:GetStartingGold()));
	gameState["PlayerFaction"] = playerFaction;
	gameState["Planet"] = tostring(CF.Planet[1]);
	gameState["Location"] = tostring(CF.Location[1]);

	local brainDataIndices = {
		"SkillPoints", "Level", "Toughness",
		"Field", "Telekinesis", "Scanner",
		"Heal", "SelfHeal", "Fix",
		"Splitter", "QuantumStorage", "QuantumCapacity",
		"Exp",
	};

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		for index, brainDataName in ipairs(brainDataIndices) do
			local dataName = "Brain" .. player .. brainDataName;
			gameState[dataName] = gameState[dataName] or 0;
		end
	end

	CF.UnlockRandomQuantumItems(gameState, 1);

	local locpos = CF.LocationPos[gameState["Location"]];
	gameState["ShipX"] = tostring(locpos.X);
	gameState["ShipY"] = tostring(locpos.Y);

	-- Set vessel attributes
	local vessel = self.Difficulty == GameActivity.MAXDIFFICULTY and "Mule" or "Lynx";
	gameState["PlayerVesselStorageCapacity"] = tostring(CF.VesselStartStorageCapacity[vessel]);
	gameState["PlayerVesselClonesCapacity"] = tostring(CF.VesselStartClonesCapacity[vessel]);
	gameState["PlayerVesselLifeSupport"] = tostring(CF.VesselStartLifeSupport[vessel]);
	gameState["PlayerVesselCommunication"] = tostring(CF.VesselStartCommunication[vessel]);
	gameState["PlayerVesselSpeed"] = tostring(CF.VesselStartSpeed[vessel]);
	gameState["PlayerVesselTurrets"] = tostring(CF.VesselStartTurrets[vessel]);
	gameState["PlayerVesselTurretStorage"] = tostring(CF.VesselStartTurretStorage[vessel]);
	gameState["PlayerVesselBombBays"] = tostring(CF.VesselStartBombBays[vessel]);
	gameState["PlayerVesselBombStorage"] = tostring(CF.VesselStartBombStorage[vessel]);
	gameState["PlayerVessel"] = vessel;

	gameState["Scene"] = CF.VesselScene[gameState["PlayerVessel"]];
	gameState["Mode"] = "Vessel";

	-- Difficulty related variables
	if self.Difficulty <= GameActivity.CAKEDIFFICULTY then
		gameState["MissionDifficultyBonus"] = -2;
	elseif self.Difficulty <= GameActivity.EASYDIFFICULTY then
		gameState["MissionDifficultyBonus"] = -1;
	elseif self.Difficulty <= GameActivity.MEDIUMDIFFICULTY then
		gameState["MissionDifficultyBonus"] = -0;
	elseif self.Difficulty <= GameActivity.HARDDIFFICULTY then
		gameState["MissionDifficultyBonus"] = 1;
	elseif self.Difficulty <= GameActivity.NUTSDIFFICULTY then
		gameState["MissionDifficultyBonus"] = 2;
	else
		gameState["MissionDifficultyBonus"] = 3;
	end

	local activecpus = 0;

	for i = 1, CF.MaxCPUPlayers do
		local cpu = cpus[i];
		
		if cpu then
			gameState["Participant" .. i .. "Faction"] = cpu;
			gameState["Participant" .. i .. "Active"] = "True";
			gameState["Participant" .. i .. "Type"] = "CPU";

			if cpu == playerFaction then
				gameState["Participant" .. i .. "Reputation"] = 500;
			else
				local computedReputation = 0;

				if CF.FactionNatures[playerFaction] ~= CF.FactionNatures[cpu] then
					computedReputation = computedReputation + CF.ReputationHuntThreshold * (self.Difficulty / 100);
				end

				if CF.FactionIngroupPreference[cpu] then
					computedReputation = computedReputation + CF.ReputationHuntThreshold * (self.Difficulty / 100) * 2;
				end

				gameState["Participant" .. i .. "Reputation"] = math.floor(computedReputation * (0.9 + 0.2 * math.random()));
			end

			activecpus = activecpus + 1;
		end
	end

	gameState["ActiveCPUs"] = activecpus;

	CF.GenerateRandomMissions(gameState);

	local repBudget = 800;
	local playerFaction = CF.GetPlayerFaction(gameState, 1);

	local pistols = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.PISTOL, repBudget);
	local rifles = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.RIFLE, repBudget * 2);
	local shotguns = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.SHOTGUN, repBudget * 2);
	local snipers = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.SNIPER, repBudget * 2);
	local shields = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.SHIELD, repBudget);
	local diggers = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.DIGGER, repBudget * 0);
	local grenades = CF.MakeListOfMostPowerfulWeapons(playerFaction, CF.WeaponTypes.GRENADE, repBudget);

	local actors = CF.MakeListOfMostPowerfulActorsOfClass(playerFaction, CF.ActorTypes.ANY, "AHuman", repBudget * 2);

	if not actors then
		-- Pricy humans, alright.
		actors = CF.MakeListOfMostPowerfulActorsOfClass(playerFaction, CF.ActorTypes.ANY, "AHuman", math.huge);

		if not actors then
			-- No humans? That's cool...
			actors = CF.MakeListOfMostPowerfulActorsOfClass(playerFaction, CF.ActorTypes.ANY, "ACrab", math.huge);

			if not actors then
				-- No limbed actors??? That's hip!
				actors = CF.MakeListOfMostPowerfulActorsOfClass(playerFaction, CF.ActorTypes.ANY, "Any", math.huge);
			end
		end
	end

	-- Assign initial player actors in storage
	local cloneCapacity = tonumber(gameState["PlayerVesselClonesCapacity"]);
	local actorPrefix = "ClonesStorage";

	if cloneCapacity <= 0 then
		actorPrefix = "Actor";
		-- TODO make them spawn, obviously
	end

	if actorPrefix == "Actor" or cloneCapacity < 4 then
		cloneCapacity = 4;
	end

	for i = 1, cloneCapacity do
		local chosenActor = actors[math.random(#actors)];
		gameState[actorPrefix .. i .. "Preset"] = CF.ActPresets[playerFaction][chosenActor["Actor"]];
		gameState[actorPrefix .. i .. "Class"] = CF.ActClasses[playerFaction][chosenActor["Actor"]];
		gameState[actorPrefix .. i .. "Module"] = CF.ActModules[playerFaction][chosenActor["Actor"]];
		gameState[actorPrefix .. i .. "Identity"] = i - 1;

		local item = nil;
		local slt = 1;
		local list = nil;
		local count = 1;

		::insert::
		if list then
			if count <= 1 then
				item = list[math.random(#list)];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Preset"] = CF.ItmPresets[playerFaction][item["Item"]];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Class"] = CF.ItmClasses[playerFaction][item["Item"]];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Module"] = CF.ItmModules[playerFaction][item["Item"]];
				slt = slt + 1;
			else
				gameState[actorPrefix .. i .. "Item" .. slt .. "Preset"] = CF.ItmPresets[playerFaction][item["Item"]];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Class"] = CF.ItmClasses[playerFaction][item["Item"]];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Module"] = CF.ItmModules[playerFaction][item["Item"]];
				count = count - 1;
				goto insert;
			end
		end
		
		if slt == 1 then
			-- coin flip unless guy one, or guy two and no shotguns
			if rifles and (math.random(2) == 1 or i == 1 or (i == 2 and not shotguns)) then
				list = rifles;
				goto insert;
			-- coin flip unless we're guy two
			elseif shotguns and (math.random(2) == 1 or i == 2) then
				list = shotguns;
				goto insert;
			-- coin flip
			elseif snipers and (math.random(2) == 1) then
				list = snipers;
				goto insert
			-- last chance
			elseif pistols then
				list = pistols;
				goto insert;
			-- give up
			else
				slt = 2;
			end
		end
		if slt == 2 then
			-- grab one or two pistols if we have none
			-- grab one if we do have one and we're akimbo inclined
			if pistols and (list ~= pistols or math.random(2) == 1) then
				if list ~= pistols then
					count = math.random(2);
					list = pistols;
					item = list[math.random(#list)];
					goto insert;
				else
					list = pistols;
					goto insert;
				end
			-- grab a shield if no pistols or no akimbo inclination and no real gun
			elseif shields then
				list = shields;
				goto insert;
			-- give up
			else
				slt = 3;
			end
		end
		if slt == 3 then
			-- coin flip unless he's the last guy
			if diggers and (math.random(2) == 1 or i == 4) then
				list = diggers;
				goto insert;
			-- grenade otherwise
			elseif grenades then
				list = grenades;
				goto insert;
			-- give up
			else
				slt = 4;
			end
		end
		if slt == 4 then
			if grenades then
				count = math.random(2);
				list = grenades;
				item = list[math.random(#list)];
				goto insert;
			end
		end
	end

	-- Give the starting brains some small arms
	if CF.BrainClasses[playerFaction] ~= "ACrab" then
		for i = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local list = { CF.WeaponTypes.PISTOL, CF.WeaponTypes.PISTOL, CF.WeaponTypes.TOOL };

			for j = 1, #list do
				local weapons = CF.MakeListOfMostPowerfulWeapons(playerFaction, list[j], math.huge);

				if weapons ~= nil then
					local factionIndex = weapons[#weapons].Faction;
					local itemIndex = weapons[#weapons].Item;
					
					gameState["Brain" .. i .. "Item" .. j .. "Preset"] = CF.ItmPresets[playerFaction][itemIndex];
					gameState["Brain" .. i .. "Item" .. j .. "Class"] = CF.ItmClasses[playerFaction][itemIndex];
					gameState["Brain" .. i .. "Item" .. j .. "Module"] = CF.ItmModules[playerFaction][itemIndex];
				end
			end
		end
	end

	return gameState;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
