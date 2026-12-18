function VoidWanderers:isCompatibleScene(scene)
	return (scene.PresetName == "Void Wanderers" and scene.ModuleName == "VoidWanderers.rte");
end

function VoidWanderers:IsCompatibleScene(scene)
	return self:isCompatibleScene(scene);
end

--v6.2.2 has no IsCompatibleScene; it calls SceneTest with the scene in the global TestScene, and clearing that rejects the scene.
function VoidWanderers:SceneTest()
	if not self:isCompatibleScene(TestScene) then
		TestScene = nil;
	end
end

function VoidWanderers:StartActivity(isNewGame)
	print("VoidWanderers:StartActivity");
	
	self.BuyMenuEnabled = false;

	self.saveLoadHandler = dofile("VoidWanderers.rte/Activities/Utility/SaveLoadHandler.lua");
	self.saveLoadHandler:Initialize(false);
	
	self.firePressState = {};
	self.pressStates = {
		NOT_PRESSED = 0,
		FRESH = 1,
		STALE = 2,
	};

	self.basePath = self.ModuleName .. "/Activities/";
	self.formPath = self.basePath .. "Strategy/Forms/";

	self.constants = dofile("VoidWanderers.rte/Activities/Utility/Constants.lua");
	self.drawing = dofile("VoidWanderers.rte/Activities/Utility/Drawing.lua");
	self.formatting = dofile("VoidWanderers.rte/Activities/Utility/Formatting.lua");
	self.dataFiles = dofile("VoidWanderers.rte/Activities/Utility/DataFiles.lua");
	self.sceneAreas = dofile("VoidWanderers.rte/Activities/Utility/SceneAreas.lua");
	self.saveSalvage = dofile("VoidWanderers.rte/Activities/Utility/SaveSalvage.lua");
	self.saveSlots = dofile("VoidWanderers.rte/Activities/Utility/SaveSlots.lua");
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	self.factions = dofile("VoidWanderers.rte/Activities/Utility/Factions.lua");
	self.spawning = dofile("VoidWanderers.rte/Activities/Utility/Spawning.lua");
	self.economy = dofile("VoidWanderers.rte/Activities/Utility/Economy.lua");
	self.storage = dofile("VoidWanderers.rte/Activities/Utility/Storage.lua");
	self.locations = dofile("VoidWanderers.rte/Activities/Utility/Locations.lua");
	self.missionBoard = dofile("VoidWanderers.rte/Activities/Utility/MissionBoard.lua");

	self.legacyCF = dofile("VoidWanderers.rte/Activities/Utility/LegacyCF.lua");
	self.legacyCF.install(self);
	dofile("VoidWanderers.rte/Activities/Utility/Registry.lua").load(self);
	
	--A loaded game is a new activity, which has of the one that loaded it only the master Lua state's globals, so the slot it is
	--to be saved in is handed over in one.
	self.saveSlotChoice = not isNewGame and VoidWanderersSaveSlotChoice or nil;
	VoidWanderersSaveSlotChoice = nil;

	-- If this is a new game, IE restart or initial start, then open the correct form and scene
	-- Otherwise, the engine has already restored the saved scene and its MOs, so only the tactics script resumes
	if isNewGame then
		print("VoidWanderers:StartActivity: Detected new game");
		self.formToLoad = self:LoadNumber("IsEditor") == 1 and "SceneSelect.lua" or "Start.lua";
		self.sceneToLaunch = "Void Wanderers";
		self.modeToLaunch = "Strategy";
	else
		print("VoidWanderers:StartActivity: Detected load game");
		local gameState = self.saveLoadHandler:ReadSavedStringAsTable("gameState");

		if next(gameState) ~= nil then
			self.GS = gameState;
			self:updateGameState();
		end

		self.offSceneHolderInScene = true;
		self.magazineCapacitiesToRestore = true;
		self.goldCarriedToRestore = true;
		self.modeToResume = "Tactics";
	end
end

function VoidWanderers:PauseActivity(pause)
	print("PAUSE! -- VoidWanderers:PauseActivity()!");
end

function VoidWanderers:EndActivity()
	print("END! -- VoidWanderers:EndActivity()!");
	self.legacyCF.uninstall(self);
end

function VoidWanderers:UpdateActivity()
	if self.magazineCapacitiesToRestore then
		self.magazineCapacitiesToRestore = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Items, MovableMan.AddedItems } do for object in set do
			self:restoreMagazineCapacities(object);
		end end
	end

	if self.goldCarriedToRestore then
		self.goldCarriedToRestore = nil;

		for _, actor in ipairs(self:savedActors()) do
			if actor:NumberValueExists("VW_GoldCarried") then
				actor.GoldCarried = actor:GetNumberValue("VW_GoldCarried");
				actor:RemoveNumberValue("VW_GoldCarried");
			end
		end
	end

	if self.pathlessGoerModes then
		for _, actor in ipairs(self:savedActors()) do
			actor.AIMode = self.pathlessGoerModes[actor.UniqueID] or actor.AIMode;
		end

		self.pathlessGoerModes = nil;
	end

	--The engine saves only what is in the scene, so the off-scene holder is put in it to be saved, and is taken out of it, as saved
	--or as loaded, before the scene updates it.
	if self.offSceneHolderInScene then
		self.offSceneHolderInScene = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.PresetName == "Off-Scene Holder" then
				self.offSceneHolder = MovableMan:RemoveActor(actor);

				--Adding an actor to the scene gives every actor in its inventory its team (MovableMan::AddActorToTeamRoster calling
				--Actor::SetTeam), and the holder has none, so each held actor is given back the team it was held with.
				for held in self.offSceneHolder.Inventory do
					held.Team = held:GetNumberValue("VW_HeldTeam");
				end

				break;
			end
		end end
	end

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
		self.storage.clearDeployed(self);
		self.deployedActors = {};
		local returningUnits = 0;

		for _, actor in ipairs(deploymentToSerialize) do
			if MovableMan:ValidMO(actor) and actor.Team == Activity.TEAM_1 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				returningUnits = returningUnits + 1;
				self.GS["Deployed" .. returningUnits .. "Preset"] = actor.PresetName;
				self.GS["Deployed" .. returningUnits .. "Class"] = actor.ClassName;
				self.GS["Deployed" .. returningUnits .. "Module"] = actor.ModuleName;
				self.GS["Deployed" .. returningUnits .. "XP"] = actor:GetNumberValue("VW_XP");
				self.GS["Deployed" .. returningUnits .. "Identity"] = actor:GetNumberValue("Identity");
				self.GS["Deployed" .. returningUnits .. "Player"] = actor:GetNumberValue("VW_BrainOfPlayer");
				self.GS["Deployed" .. returningUnits .. "Prestige"] = actor:GetNumberValue("VW_Prestige");
				self.GS["Deployed" .. returningUnits .. "Name"] = actor:GetStringValue("VW_Name");
				
				for _, limbName in ipairs(self.units.limbIDs[actor.ClassName]) do
					self.GS["Deployed" .. returningUnits .. limbName] = self.units.getLimbData(actor, limbName);
				end

				local pre, cls, mdl = self.units.getInventory(self, actor);
				self.GS["Deployed" .. returningUnits .. "Item#"] = #pre;

				for j = 1, #pre do
					self.GS["Deployed" .. returningUnits .. "Item" .. j .. "Preset"] = pre[j];
					self.GS["Deployed" .. returningUnits .. "Item" .. j .. "Class"] = cls[j];
					self.GS["Deployed" .. returningUnits .. "Item" .. j .. "Module"] = mdl[j];
				end

				self.deployedActors[returningUnits] = self:takeOutOfScene(actor);
			end
		end

		self.GS["Deployed#"] = returningUnits;
		self.deploymentToSerialize = nil;
	end

	local onboardToSerialize = self.onboardToSerialize;

	if onboardToSerialize then
		self.storage.clearOnboard(self);
		local returningUnits = 0;

		for _, actor in ipairs(onboardToSerialize) do
			if MovableMan:ValidMO(actor) and actor.Team == Activity.TEAM_1 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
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
				
				for _, limbName in ipairs(self.units.limbIDs[actor.ClassName]) do
					self.GS["Onboard" .. returningUnits .. limbName] = self.units.getLimbData(actor, limbName);
				end

				local pre, cls, mdl = self.units.getInventory(self, actor);
				self.GS["Onboard" .. returningUnits .. "Item#"] = #pre;

				for j = 1, #pre do
					self.GS["Onboard" .. returningUnits .. "Item" .. j .. "Preset"] = pre[j];
					self.GS["Onboard" .. returningUnits .. "Item" .. j .. "Class"] = cls[j];
					self.GS["Onboard" .. returningUnits .. "Item" .. j .. "Module"] = mdl[j];
				end

				self:holdOffScene(self:takeOutOfScene(actor));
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
		self.mode.openForm(self, self.formToLoad);
		self.formToLoad = nil;
	end

	self.mode.update(self);

	local saveSlotChoice = self.saveSlotChoice;

	if saveSlotChoice then
		self.saveSlotChoice = nil;

		if saveSlotChoice.slot then
			self.saveSlots.writeSlot(self, saveSlotChoice.slot);
		end

		self.saveSlots.remove(self.saveSlots.pendingName);
	end

	--Loading a game starts its activity at once, deleting this one while the engine is still calling into its script, after which
	--it reads that script's path, now freed, to time it (LuaStateWrapper::RunScriptFunctionObject); every hook of an activity,
	--global script or object is called so. A pathing request's callback is called by MovableMan's update, holding nothing of the
	--activity, so the load is made from one.
	--TODO: For the next release, loading a game should only ever be requested, by Lua, menu or key alike, and fulfilled by the
	--engine between updates, as a restart is.
	local saveToLoad = self.saveToLoad;

	if saveToLoad then
		self.saveToLoad = nil;

		SceneMan.Scene:CalculatePathAsync(function()
			self:loadSave(saveToLoad);
		end, Vector(), Vector(), GetPathFindingFlyingJumpHeight(), 0);
	end
end

function VoidWanderers:loadSave(saveToLoad)
	--The callbacks of this activity's other pathing requests are called after this one, in the same update, so those it made
	--from this Lua state are dropped once the objects they would be given are deleted.
	local staleCallbackIds = {};

	for id in pairs(_AsyncPathCallbacks) do
		table.insert(staleCallbackIds, id);
	end

	--An error out of a pathing callback is not caught by the engine, and ends the game.
	local loaded, result = pcall(self.saveSlots.load, saveToLoad.name);

	if loaded and result then
		for _, id in ipairs(staleCallbackIds) do
			_AsyncPathCallbacks[id] = nil;
		end
	else
		if not loaded then
			ConsoleMan:PrintString("ERROR: " .. tostring(result));
		end

		VoidWanderersSaveSlotChoice = nil;

		if saveToLoad.onFailure then
			saveToLoad.onFailure();
		end
	end
end

function VoidWanderers:OnSave()
	print("SAVE! -- VoidWanderers:OnSave()!");

	if self.GS then
		self.storage.writeBackups(self);
		self.saveLoadHandler:SaveTableAsString("gameState", self.GS);
	end

	self:saveObject("missionData", self.mission);
	self:saveObject("sceneScriptData", self.sceneScript);
	self:saveObject(self.legacyCF.renamedSaveKeys.sceneScriptData, nil);
	self:saveObject("encounterData", self.encounter);
	self:saveObject("vesselData", self.vessel);

	if self.reportData then
		self.saveLoadHandler:SaveTableAsString("reportData", self.reportData);
	end

	local controlledActors = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		controlledActors[player + 1] = self:GetControlledActor(player);
	end

	self.saveLoadHandler:SaveTableAsString("controlledActors", controlledActors);

	if self.offSceneHolder and not self.offSceneHolderInScene then
		MovableMan:AddActor(self.offSceneHolder);
		self.offSceneHolderInScene = true;
	end

	--The gold an actor carries is not saved, but its number values are.
	--TODO: For the next release, saving a scene's actors (Scene::SaveSceneObject) should write their GoldCarried.
	for _, actor in ipairs(self:savedActors()) do
		actor:SetNumberValue("VW_GoldCarried", actor.GoldCarried);
	end

	--Saving an actor in GOTO or SQUAD mode with no MOMoveTarget reads the end of its move path without checking that it has one
	--(Scene::SaveSceneObject calling Actor::GetMovePathEnd), and so does saving one in an inventory. Before its path is first worked
	--out, it has none, and on Linux the game aborts. Those actors are saved in SENTRY and get their mode back on the next update.
	--TODO: For the next release, saving an actor should check that it has a move path before reading its end.
	self.pathlessGoerModes = self.pathlessGoerModes or {};

	for _, actor in ipairs(self:savedActors()) do
		if (actor.AIMode == Actor.AIMODE_GOTO or actor.AIMode == Actor.AIMODE_SQUAD) and not actor.MOMoveTarget and actor.MovePathSize == 0 then
			self.pathlessGoerModes[actor.UniqueID] = actor.AIMode;
			actor.AIMode = Actor.AIMODE_SENTRY;
		end
	end
end

function VoidWanderers:savedActors()
	local actors = {};
	local unvisited = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		table.insert(unvisited, actor);
	end end

	while #unvisited > 0 do
		local actor = table.remove(unvisited);
		table.insert(actors, actor);

		for item in actor.Inventory do
			if IsActor(item) then
				table.insert(unvisited, ToActor(item));
			end
		end
	end

	return actors;
end
-----------------------------------------------------------------------
-- The activity and GS bridges serve scripts in other Lua states; the rest is the mode's.
-----------------------------------------------------------------------
function VoidWanderers:OnMessage(message, context)
	if message == "read_from_activity" then
		local value = self;

		for _, key in ipairs(context[2]) do
			value = value[key];

			if value == nil then
				break;
			end
		end

		if type(value) == "function" then
			error("Read a function across states; send call_in_activity instead.");
		end

		ToMOSRotating(context[1]):SendMessage("return_from_activity", value);
	elseif message == "read_from_GS" then
		ToMOSRotating(context[1]):SendMessage("return_from_activity", self.GS[context[2]]);
	elseif message == "write_to_GS" then
		local flag = false;
		local keyType = type(context[1]);
		local valueType = type(context[2]);

		if keyType ~= "string" then
			flag = -1;
		elseif valueType == "function" then
			flag = -2;
		elseif valueType == "table" or valueType == "userdata" then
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
	elseif message == "call_in_activity" then
		local callee = self;

		for _, key in ipairs(context[2]) do
			callee = callee and callee[key];
		end

		if type(callee) ~= "function" then
			error("No function at " .. table.concat(context[2], ".") .. " to call across states.");
		end

		local target = context[1];
		local result = { callee(self, unpack(context[3])) };

		if target and target.ClassName and IsMovableObject(target) then
			ToMovableObject(target):SendMessage("return_from_activity", result);
		end
	elseif self.mode and self.mode.onMessage then
		self.mode.onMessage(self, message, context);
	end
end

function VoidWanderers:CraftEnteredOrbit(orbitedCraft)
	if self.mode and self.mode.craftEnteredOrbit then
		self.mode.craftEnteredOrbit(self, orbitedCraft);
	end
end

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

function VoidWanderers:loadObject(name)
	local object = self.saveLoadHandler:ReadSavedStringAsTable(name);
	local movedScriptPath = self.legacyCF.movedScriptPaths[object.scriptPath];

	if movedScriptPath ~= nil then
		object.scriptPath = movedScriptPath or nil;
	end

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
-- TODO: For the next release, loading a scene should wait for the pathing requests still being worked on, which go on using the
-- old scene's pathfinders after they are deleted. Lua can see only the requests of the engine's own, by IsWaitingOnNewMovePath.
-----------------------------------------------------------------------
function VoidWanderers:launchScene(scene)
	print("VoidWanderers:launchScene: " .. scene);

	for _, panel in pairs(self.panels or {}) do
		panel:Destroy();
	end

	MovableMan:PurgeAllMOs();
	SceneMan:LoadScene(scene, true);

	for actor in MovableMan.AddedActors do
		if actor.ClassName ~= "ADoor" then
			actor.ToDelete = true;
		end
	end
end
-----------------------------------------------------------------------
-- Takes whoever goes to another scene out of this one, as the same object or a clone of it as the constants say.
-- The same object's scripts are told to let go of what they hold of this scene before the next scene's objects take that memory,
-- which MovableMan:IsActor would accept as the same object.
-- TODO: For the next release, Clone should give the original's scripts OnSave first, so a clone keeps what they would save.
-----------------------------------------------------------------------
function VoidWanderers:takeOutOfScene(actor)
	if not self.constants.MoveUnitsAcrossScenes then
		return ToActor(actor):Clone();
	end

	actor:AddScript("VoidWanderers.rte/Actors/Shared/Transfer.lua");
	actor:SendMessage("VW_LeavingScene");

	if MovableMan:IsActor(actor) then
		return MovableMan:RemoveActor(actor);
	end

	--The dead are among the particles, out of which Lua's ownership comes only as a MovableObject.
	--TODO: For the next release, the To casts should hand over Lua's ownership when the reference they are given has it.
	return MovableMan:RemoveParticle(actor);
end

function VoidWanderers:putIntoScene(object)
	local actor = ToActor(object);

	if IsAHuman(actor) and ToAHuman(actor).Head == nil then
		actor.DeathSound = nil;
		actor.Status = Actor.DEAD;
	end

	--Both the same object and a clone point at the objects their way led to, and the one they kept from hitting, of the scene left.
	actor:ClearAIWaypoints();
	actor:ClearMovePath();
	actor:SetWhichMOToNotHit(nil, -1);
	actor.AIMode = Actor.AIMODE_SENTRY;
	actor.Vel = actor.Vel * 0;
	actor.AngularVel = actor.AngularVel * 0;

	--What was taken out of an inventory is owned by Lua only as a MovableObject, which AddActor won't adopt.
	MovableMan:AddMO(object);

	--The engine lets go of a controlled actor that is out of the scene without handing it to the AI, and a clone is made under
	--the same control, so either would go on taking its player's input. One brought back in the update it left is still theirs.
	--What the engine still has as controlled may be of the scene left, so it is looked up before it is read.
	if actor:IsPlayerControlled() then
		local controlled = self:GetControlledActor(actor:GetController().Player);

		if not (MovableMan:IsActor(controlled) and controlled.UniqueID == actor.UniqueID) then
			actor:SetControllerMode(Controller.CIM_AI, Activity.PLAYER_NONE);
		end
	end
end

function VoidWanderers:holdOffScene(actor)
	actor:SetNumberValue("VW_HeldTeam", actor.Team);
	self.offSceneHolder = self.offSceneHolder or CreateActor("Off-Scene Holder", "VoidWanderers.rte");
	self.offSceneHolder:AddInventoryItem(actor);
end
-----------------------------------------------------------------------
-- Takes out of the off-scene holder the first actor it holds that is accepted, as a MovableObject owned by Lua.
-----------------------------------------------------------------------
function VoidWanderers:takeFromOffScene(accepts)
	local holder = self.offSceneHolder;

	if not holder then
		return nil;
	end

	local actor = self:takeFromInventory(holder, accepts);

	if actor then
		actor:RemoveNumberValue("VW_HeldTeam");
	end

	if holder:IsInventoryEmpty() then
		self.offSceneHolder = nil;
	end

	return actor;
end
-----------------------------------------------------------------------
-- Gives every firearm in, on or held by an object a magazine of its preset's capacity, keeping the rounds it has.
-- A saved magazine is loaded with the capacity of the rounds it had, so it reads as full and cannot be reloaded, and as also empty
-- when it had none. The capacity cannot be set, so the magazine is replaced.
-- TODO: For the next release, Magazine::Save should keep the capacity apart from the round count.
-----------------------------------------------------------------------
function VoidWanderers:restoreMagazineCapacities(object)
	if IsActor(object) then
		for item in ToActor(object).Inventory do
			self:restoreMagazineCapacities(item);
		end
	end

	if IsMOSRotating(object) then
		for attachable in ToMOSRotating(object).Attachables do
			self:restoreMagazineCapacities(attachable);
		end
	end

	if IsHDFirearm(object) then
		local firearm = ToHDFirearm(object);
		local magazine = firearm.Magazine;

		if magazine then
			local fresh = CreateMagazine(magazine.PresetName, magazine.ModuleName);

			if fresh and fresh.Capacity ~= magazine.Capacity then
				fresh.RoundCount = magazine.RoundCount;
				firearm.Magazine = fresh;
			end
		end
	end
end
-----------------------------------------------------------------------
-- Takes from an inventory the first item that is accepted, as a MovableObject owned by Lua.
-- A function that adopts what it is given accepts only a reference Lua owns, which a To cast's never is, so what is taken is to
-- be handed on as it is, through MovableMan:AddMO or AddInventoryItem, and cast only to be read or changed.
-- TODO: For the next release, the To casts should hand over Lua's ownership when the reference they are given has it.
-----------------------------------------------------------------------
function VoidWanderers:takeFromInventory(actor, accepts)
	local index = 0;

	for item in actor.Inventory do
		if accepts(item) then
			return actor:RemoveInventoryItemAtIndex(index);
		end

		index = index + 1;
	end

	return nil;
end

function VoidWanderers:launchMode(name, isNewGame)
	print("VoidWanderers:launchMode: " .. name);

	if self.mode and self.mode.close then
		self.mode.close(self);
	end

	self.mode = dofile(self.basePath .. name .. "/" .. name .. ".lua");
	self.mode.start(self, isNewGame);
end

function VoidWanderers:updateGameState()
	local gameState = self.GS;
	local registry = self.registry;

	for _, key in ipairs{ "Location", "Destination" } do
		gameState[key] = self.legacyCF.renamedLocations[gameState[key]] or gameState[key];

		if registry.locations[gameState[key]] == nil then
			gameState[key] = nil;
		end
	end

	if registry.planets[gameState["Planet"]] == nil then
		gameState["Planet"] = registry.planetIds[1];
		gameState["Location"] = nil;
	end

	--A board can hold fewer missions than the maximum when locations run out, so only an empty board or an unknown location is outdated.
	local missionsOutdated = gameState["Mission1Location"] == nil;

	for i = 1, self.constants.MaxMissions do
		local location = gameState["Mission" .. i .. "Location"];

		if location ~= nil and registry.locations[location] == nil then
			missionsOutdated = true;
			break;
		end
	end

	if missionsOutdated then
		self.missionBoard.generateRandomMissions(self);
	end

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

	if #self.economy.getAvailableQuantumItems(self) == 0 then
		self.economy.unlockRandomQuantumItems(self);
	end

	for i = 1, self.constants.MaxMissionReportLines do
		local report = gameState["MissionReport" .. i];

		if not report then
			break;
		end

		if string.find(report, "Completion streak") then
			gameState["MissionReport" .. i] = "Completion streak: 0";
			break;
		end
	end

	local vessel = registry.vessels[gameState["PlayerVessel"]];

	if vessel then
		gameState["PlayerVesselTurrets"] = gameState["PlayerVesselTurrets"] or vessel.turrets.start;
		gameState["PlayerVesselTurretStorage"] = gameState["PlayerVesselTurretStorage"] or vessel.turretStorage.start;
		gameState["PlayerVesselBombBays"] = gameState["PlayerVesselBombBays"] or vessel.bombBays.start;
		gameState["PlayerVesselBombStorage"] = gameState["PlayerVesselBombStorage"] or vessel.bombStorage.start;
	end
end

function VoidWanderers:makeFreshGameState(playerFaction, cpus)
	local gameState = {};
	self.GS = gameState;

	gameState["Time"] = tostring(0);
	gameState["Difficulty"] = self.Difficulty;
	gameState["FogOfWar"] = self:GetFogOfWarEnabled() and "True" or "False";
	gameState["AISkillPlayer"] = tostring(self:GetTeamAISkill(Activity.TEAM_1));
	gameState["AISkillCPU"] = tostring(self:GetTeamAISkill(Activity.TEAM_2));
	gameState["PlayerGold"] = tostring(math.floor(self:GetStartingGold()));
	gameState["PlayerFaction"] = playerFaction;
	gameState["Location"] = self.registry.locations[self.constants.StartLocation] and self.constants.StartLocation or self.registry.locationIds[1];
	gameState["Planet"] = self.registry.locations[gameState["Location"]].planet;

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

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			gameState["Brain" .. player .. "Unmade"] = "True";
		end
	end

	self.economy.unlockRandomQuantumItems(self, 1);

	local locpos = self.registry.locations[gameState["Location"]].position;
	gameState["ShipX"] = tostring(locpos.X);
	gameState["ShipY"] = tostring(locpos.Y);

	gameState["PlayerVessel"] = self.Difficulty == GameActivity.MAXDIFFICULTY and "Mule" or "Lynx";
	local vessel = self.registry.vessels[gameState["PlayerVessel"]];
	gameState["PlayerVesselStorageCapacity"] = tostring(vessel.storageCapacity.start);
	gameState["PlayerVesselClonesCapacity"] = tostring(vessel.clonesCapacity.start);
	gameState["PlayerVesselLifeSupport"] = tostring(vessel.lifeSupport.start);
	gameState["PlayerVesselCommunication"] = tostring(vessel.communication.start);
	gameState["PlayerVesselSpeed"] = tostring(vessel.speed.start);
	gameState["PlayerVesselTurrets"] = tostring(vessel.turrets.start);
	gameState["PlayerVesselTurretStorage"] = tostring(vessel.turretStorage.start);
	gameState["PlayerVesselBombBays"] = tostring(vessel.bombBays.start);
	gameState["PlayerVesselBombStorage"] = tostring(vessel.bombStorage.start);

	gameState["Scene"] = vessel.scene;
	gameState["Mode"] = "Vessel";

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

	for i = 1, self.constants.MaxCPUPlayers do
		local cpu = cpus[i];
		
		if cpu then
			gameState["Participant" .. i .. "Faction"] = cpu;
			gameState["Participant" .. i .. "Active"] = "True";
			gameState["Participant" .. i .. "Type"] = "CPU";

			if cpu == playerFaction then
				gameState["Participant" .. i .. "Reputation"] = 500;
			else
				local computedReputation = 0;

				if self.registry.factions[playerFaction].nature ~= self.registry.factions[cpu].nature then
					computedReputation = computedReputation + self.constants.ReputationHuntThreshold * (self.Difficulty / 100);
				end

				if self.registry.factions[cpu].ingroupPreference then
					computedReputation = computedReputation + self.constants.ReputationHuntThreshold * (self.Difficulty / 100) * 2;
				end

				gameState["Participant" .. i .. "Reputation"] = math.floor(computedReputation * (0.9 + 0.2 * math.random()));
			end

			activecpus = activecpus + 1;
		end
	end

	gameState["ActiveCPUs"] = activecpus;

	self.missionBoard.generateRandomMissions(self);

	local repBudget = 800;
	local playerFaction = self.factions.getPlayerFaction(self, 1);

	local pistols = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.PISTOL, repBudget);
	local rifles = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.RIFLE, repBudget * 2);
	local shotguns = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.SHOTGUN, repBudget * 2);
	local snipers = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.SNIPER, repBudget * 2);
	local shields = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.SHIELD, repBudget);
	local diggers = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.DIGGER, repBudget * 0);
	local grenades = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.GRENADE, repBudget);

	local actors = self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "AHuman", repBudget * 2);

	if not actors then
		actors = self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "AHuman", math.huge);

		if not actors then
			actors = self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "ACrab", math.huge);

			if not actors then
				actors = self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "Any", math.huge);
			end
		end
	end

	local cloneCapacity = tonumber(gameState["PlayerVesselClonesCapacity"]);
	local actorPrefix = "ClonesStorage";

	if cloneCapacity <= 0 then
		actorPrefix = "Onboard";
	end

	if actorPrefix == "Onboard" or cloneCapacity < 4 then
		cloneCapacity = 4;
	end

	for i = 1, cloneCapacity do
		local chosenActor = self.registry.factions[playerFaction].actors[actors[math.random(#actors)].Actor];
		gameState[actorPrefix .. i .. "Preset"] = chosenActor.preset;
		gameState[actorPrefix .. i .. "Class"] = chosenActor.class;
		gameState[actorPrefix .. i .. "Module"] = chosenActor.module;
		gameState[actorPrefix .. i .. "Identity"] = i - 1;

		local item = nil;
		local slt = 1;
		local list = nil;
		local count = 1;

		::insert::
		if list then
			if count <= 1 then
				item = list[math.random(#list)];
				local chosenItem = self.registry.factions[playerFaction].items[item.Item];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Preset"] = chosenItem.preset;
				gameState[actorPrefix .. i .. "Item" .. slt .. "Class"] = chosenItem.class;
				gameState[actorPrefix .. i .. "Item" .. slt .. "Module"] = chosenItem.module;
				slt = slt + 1;
			else
				local chosenItem = self.registry.factions[playerFaction].items[item.Item];
				gameState[actorPrefix .. i .. "Item" .. slt .. "Preset"] = chosenItem.preset;
				gameState[actorPrefix .. i .. "Item" .. slt .. "Class"] = chosenItem.class;
				gameState[actorPrefix .. i .. "Item" .. slt .. "Module"] = chosenItem.module;
				count = count - 1;
				goto insert;
			end
		end
		
		if slt == 1 then
			if rifles and (math.random(2) == 1 or i == 1 or (i == 2 and not shotguns)) then
				list = rifles;
				goto insert;
			elseif shotguns and (math.random(2) == 1 or i == 2) then
				list = shotguns;
				goto insert;
			elseif snipers and (math.random(2) == 1) then
				list = snipers;
				goto insert;
			elseif pistols then
				list = pistols;
				goto insert;
			else
				slt = 2;
			end
		end
		if slt == 2 then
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
			elseif shields then
				list = shields;
				goto insert;
			else
				slt = 3;
			end
		end
		if slt == 3 then
			if diggers and (math.random(2) == 1 or i == 4) then
				list = diggers;
				goto insert;
			elseif grenades then
				list = grenades;
				goto insert;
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

	if self.registry.factions[playerFaction].brain.class ~= "ACrab" then
		for i = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local list = { self.constants.WeaponTypes.PISTOL, self.constants.WeaponTypes.PISTOL, self.constants.WeaponTypes.TOOL };

			for j = 1, #list do
				local weapons = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, list[j], math.huge);

				if weapons ~= nil then
					local weapon = self.registry.factions[playerFaction].items[weapons[#weapons].Item];
					gameState["Brain" .. i .. "Item" .. j .. "Preset"] = weapon.preset;
					gameState["Brain" .. i .. "Item" .. j .. "Class"] = weapon.class;
					gameState["Brain" .. i .. "Item" .. j .. "Module"] = weapon.module;
				end
			end
		end
	end

	return gameState;
end
