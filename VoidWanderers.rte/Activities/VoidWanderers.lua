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

	self.saveLoadHandler = dofile("VoidWanderers.rte/Activities/Saves/SaveLoadHandler.lua");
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
	self.saveSalvage = dofile("VoidWanderers.rte/Activities/Saves/SaveSalvage.lua");
	self.saveSlots = dofile("VoidWanderers.rte/Activities/Saves/SaveSlots.lua");
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	self.refits = dofile("VoidWanderers.rte/Activities/Utility/Refits.lua");
	self.factions = dofile("VoidWanderers.rte/Activities/Utility/Factions.lua");
	self.spawning = dofile("VoidWanderers.rte/Activities/Utility/Spawning.lua");
	self.economy = dofile("VoidWanderers.rte/Activities/Utility/Economy.lua");
	self.storage = dofile("VoidWanderers.rte/Activities/Utility/Storage.lua");
	self.locations = dofile("VoidWanderers.rte/Activities/Utility/Locations.lua");
	self.scaling = dofile("VoidWanderers.rte/Activities/Utility/Scaling.lua");
	self.garrisons = dofile("VoidWanderers.rte/Activities/Utility/Garrisons.lua");
	self.missionBoard = dofile("VoidWanderers.rte/Activities/Utility/MissionBoard.lua");

	self.legacyCF = dofile("VoidWanderers.rte/Activities/Saves/LegacyCF.lua");
	self.legacyCF.install(self);
	dofile("VoidWanderers.rte/Activities/Registry/PresetRegistry.lua").load(self);
	
	--What a campaign is, apart from the player's vessel and the units, clones and items, which are saved as themselves.
	self.campaignProperties = {
		"playTimer", "blackMarketTimer",
		"playerSkill", "cpuSkill", "fogOfWarEnabled", "hardcoreId",
		"playerGold", "playerFaction", "deadPlayers", "lostBrains",
		"planet", "location", "destination",
		"locationDifficulty", "locationInhabitants", "locationAlert",
		"isOnMission", "areBrainsOnMission", "deployedTroops",
		"participants", "contracts", "contractDifficultyBonus", "missionReport",
		"pirateFees", "blackMarkets", "unlocks",
	};

	--A loaded game is a new activity, which has of the one that loaded it only the master Lua state's globals, so the slot it is
	--to be saved in is handed over in one.
	self.saveSlotChoice = not isNewGame and VoidWanderersSaveSlotChoice or nil;
	VoidWanderersSaveSlotChoice = nil;

	local seating = not isNewGame and VoidWanderersSeating or nil;
	VoidWanderersSeating = nil;

	-- If this is a new game, IE restart or initial start, then open the correct form and scene
	-- Otherwise, the engine has already restored the saved scene and its MOs, so only the tactics script resumes
	if isNewGame then
		print("VoidWanderers:StartActivity: Detected new game");
		self.formToLoad = self:LoadNumber("IsEditor") == 1 and "SceneSelect.lua" or "Start.lua";
		self.sceneToLaunch = "Void Wanderers";
		self.modeToLaunch = "Strategy";
	else
		print("VoidWanderers:StartActivity: Detected load game");

		if seating and seating.savedStrings then
			self:takeSeats(seating);
		end

		for name, value in pairs(self.saveLoadHandler:ReadSavedStringAsTable("campaign")) do
			self[name] = value;
		end

		self.locationAlert = self.locationAlert or {};
		self.offSceneHolderInScene = true;
		self.magazineCapacitiesToRestore = true;
		self.goldCarriedToRestore = true;
		self.strengthToRestore = true;
		self.modeToResume = "Tactics";

		if seating and not seating.savedStrings then
			self:offerSeats(seating);
		end
	end
end
-----------------------------------------------------------------------
-- A loaded game has the players it was saved with, and the engine lets no others in. For whoever is at the load form to play it
-- instead, their own activity is saved before the game is loaded. The loaded game then hands over what it saved, and loads that
-- activity, which has its players and screens, and which puts the scene the game left as a preset in place of its own.
-- TODO: For the next release, LoadGame should take the players who are to play the game.
-----------------------------------------------------------------------
function VoidWanderers:playing()
	local playing = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		playing[player + 1] = self:PlayerActive(player) and self:PlayerHuman(player);
	end

	return playing;
end

function VoidWanderers:prepareSeating(saveName)
	if self.saveSlots.saveGame(self.saveSlots.seatsName) then
		VoidWanderersSeating = { saveName = saveName, playing = self:playing() };
	end
end

function VoidWanderers:offerSeats(seating)
	local areOthers = false;

	for i, isPlaying in ipairs(self:playing()) do
		areOthers = areOthers or isPlaying ~= seating.playing[i];
	end

	if not areOthers then
		return;
	end

	seating.savedStrings = {};

	for _, name in ipairs{ "campaign", "playerVesselData", "missionData", "sceneScriptData", self.legacyCF.renamedSaveKeys.sceneScriptData, "encounterData", "vesselData", "reportData", "controlledActors" } do
		seating.savedStrings[name] = self:LoadString(name);
	end

	seating.difficulty = self.Difficulty;
	seating.sceneName = SceneMan.Scene.PresetName;
	seating.saveSlotChoice = self.saveSlotChoice;

	VoidWanderersSeating = seating;
	self.isAwaitingSeats = true;
	self.saveToLoad = {
		name = self.saveSlots.seatsName,
		onFailure = function()
			self.isAwaitingSeats = false;
		end,
	};
end

function VoidWanderers:takeSeats(seating)
	for name, value in pairs(seating.savedStrings) do
		self:SaveString(name, value);
	end

	self.Difficulty = seating.difficulty;
	self.saveSlotChoice = seating.saveSlotChoice;

	SceneMan:LoadScene(self.saveSlots.scenePreset(seating.saveName), true, true);
	--Missions and saves know the scene by the name it had before it was saved.
	SceneMan.Scene.PresetName = seating.sceneName;
end

function VoidWanderers:PauseActivity(pause)
	print("PAUSE! -- VoidWanderers:PauseActivity()!");

	--Real time goes on while the game is paused.
	if self.playTimer then
		if pause then
			self.playTimeAtPause = self.playTimer.ElapsedRealTimeS;
		elseif self.playTimeAtPause then
			self.playTimer.ElapsedRealTimeS = self.playTimeAtPause;
			self.playTimeAtPause = nil;
		end
	end
end

function VoidWanderers:EndActivity()
	print("END! -- VoidWanderers:EndActivity()!");
	self.legacyCF.uninstall(self);
end

function VoidWanderers:UpdateActivity()
	if self.isAwaitingSeats then
		self:requestLoad();
		return;
	end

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

	if self.strengthToRestore then
		self.strengthToRestore = nil;

		for _, actor in ipairs(self:savedActors()) do
			if actor:NumberValueExists("VW_Strength") then
				local strength = actor:GetNumberValue("VW_Strength");
				self.units.strengthenUnsaved(actor, strength);

				for attachable in actor.Attachables do
					self.units.strengthenUnsaved(attachable, strength);
				end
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

	if self.sceneToLaunch then
		self:requestLaunch();
		return;
	end

	if self.modeToResume then
		self:launchMode(self.modeToResume, false);
		self.modeToResume = nil;
		self.saveSlots.remove(self.saveSlots.seatsName);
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

	self:requestLoad();
end

function VoidWanderers:requestLaunch()
	--Loading a scene deletes the old one's pathfinders without waiting for the requests still being worked on, which go on using
	--them. Requests are started in order, so once this one is answered, all those before it have been started, and resetting the
	--pathfinding waits for the started ones to finish. It must be answered in the update it is made in, before the actors make
	--more, or else another is made. Clearing the areas has the scene, which updates in between, wait for those being worked on.
	--TODO: For the next release, loading a scene should wait for the background threads, as starting an activity does.
	local request = {};
	self.launchRequest = request;

	SceneMan.Scene:CalculatePathAsync(function()
		if self.launchRequest ~= request then
			return;
		end

		self.launchRequest = nil;
		SceneMan.Scene:ResetPathFinding();

		--An error out of a pathing callback is not caught by the engine, and ends the game.
		local launched, result = pcall(self.launch, self);

		if not launched then
			ConsoleMan:PrintString("ERROR: " .. tostring(result));
		end
	end, Vector(), Vector(), false, 0);

	SceneMan.Scene:ClearNavigatableAreas("");
end

function VoidWanderers:launch()
	local function canLeaveScene(actor)
		return MovableMan:ValidMO(actor) and actor.Team == Activity.TEAM_1 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab");
	end

	if self.actorsToDeploy then
		self.deployedActors = {};

		for _, actor in ipairs(self.actorsToDeploy) do
			if canLeaveScene(actor) then
				table.insert(self.deployedActors, self:takeOutOfScene(actor));
			end
		end

		self.actorsToDeploy = nil;
	end

	if self.actorsToLeaveAboard then
		for _, actor in ipairs(self.actorsToLeaveAboard) do
			if canLeaveScene(actor) then
				actor:SetNumberValue("VW_AboardX", actor.Pos.X);
				actor:SetNumberValue("VW_AboardY", actor.Pos.Y);
				self:holdOffScene(self:takeOutOfScene(actor));
			end
		end

		self.actorsToLeaveAboard = nil;
	end

	self:launchScene(self.sceneToLaunch);
	self.sceneToLaunch = nil;

	if self.modeToLaunch then
		self:launchMode(self.modeToLaunch, true);
		self.modeToLaunch = nil;
	end
end

function VoidWanderers:requestLoad()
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
		end, Vector(), Vector(), false, 0);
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
		VoidWanderersSeating = nil;

		if saveToLoad.onFailure then
			saveToLoad.onFailure();
		end
	end
end

function VoidWanderers:OnSave()
	print("SAVE! -- VoidWanderers:OnSave()!");

	local campaign = {};

	for _, name in ipairs(self.campaignProperties) do
		campaign[name] = self[name];
	end

	self.saveLoadHandler:SaveTableAsString("campaign", campaign);
	self:saveObject("playerVesselData", self.playerVessel);
	self:saveObject("missionData", self.mission);
	self:saveObject("sceneScriptData", self.sceneScript);
	self:saveObject(self.legacyCF.renamedSaveKeys.sceneScriptData, nil);
	self:saveObject("encounterData", self.encounter);
	self:saveObject("vesselData", self.vessel ~= self.playerVessel and self.vessel or nil);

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

	--The dead are among the particles, and are saved from there as actors.
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Particles, MovableMan.AddedParticles } do for object in set do
		if IsActor(object) then
			table.insert(unvisited, ToActor(object));
		end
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
-- The bridges to the activity serve scripts in other Lua states; the rest is the mode's.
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
	self.saveLoadHandler:SaveTableAsString(name, object or {});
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

function VoidWanderers:launchMode(name, isNewScene)
	print("VoidWanderers:launchMode: " .. name);

	if self.mode and self.mode.close then
		self.mode.close(self);
	end

	self.mode = dofile(self.basePath .. name .. "/" .. name .. ".lua");
	self.mode.start(self, isNewScene);
end

function VoidWanderers:makeVessel(vessel)
	vessel.scriptPath = "VoidWanderers.rte/Activities/Tactics/Vessel.lua";

	return setmetatable(vessel, { __index = dofile(vessel.scriptPath) });
end

function VoidWanderers:makePlayerVessel(presetId, position)
	local vessel = self:makeVessel({
		team = Activity.TEAM_1,
		presetId = presetId,
		position = position,
		mounts = {},
		storedTurrets = {},
		storedBombs = {},
	});

	for _, stat in ipairs(vessel.stats) do
		vessel[stat.key] = self.registry.presets.Vessel[presetId]["Start" .. stat.preset];
	end

	return vessel;
end

function VoidWanderers:describeItem(choice)
	local offer = self.registry.factionOffers[self.playerFaction].Device[choice.Item];

	return { Preset = offer.preset, Class = offer.class, Module = offer.module };
end

--What a player's brain starts with.
function VoidWanderers:brainItems()
	local brainItems = {};

	if self.registry.presets.Faction[self.playerFaction].Brain.class ~= "ACrab" then
		for _, weaponType in ipairs{ self.constants.WeaponTypes.PISTOL, self.constants.WeaponTypes.PISTOL, self.constants.WeaponTypes.TOOL } do
			local weapons = self.factions.makeListOfMostPowerfulWeapons(self, self.playerFaction, weaponType, math.huge);

			if weapons then
				table.insert(brainItems, self:describeItem(weapons[#weapons]));
			end
		end
	end

	return brainItems;
end

--The first faction is the player's own.
function VoidWanderers:startCampaign(factions, difficulty, playerSkill, cpuSkill)
	local playerFaction = factions[1];
	local locations = self.registry.presets.Location;

	self.playTimer = Timer();
	self.blackMarketTimer = Timer();
	self.Difficulty = difficulty;
	self.playerSkill = playerSkill;
	self.cpuSkill = cpuSkill;
	self.playerGold = difficulty <= GameActivity.CAKEDIFFICULTY and 1000 or difficulty <= GameActivity.EASYDIFFICULTY and 750 or 500;
	self.playerFaction = playerFaction;
	self.deadPlayers = {};
	self.lostBrains = {};
	self.location = locations[self.constants.StartLocation] and self.constants.StartLocation or locations[1].id;
	self.planet = locations[self.location].Planet;
	self.locationAlert = {};
	self.isOnMission = false;
	self.areBrainsOnMission = false;
	self.missionReport = {};
	self.pirateFees = {};
	self.blackMarkets = {};
	self.unlocks = { Blueprint = {}, Blackprint = {}, Quantum = {} };
	self.playerVessel = self:makePlayerVessel("Lynx", self.locations.positionOf(self, self.location).Floored);

	self.economy.unlockRandomQuantumItems(self, 1);

	if difficulty <= GameActivity.CAKEDIFFICULTY then
		self.contractDifficultyBonus = -2;
	elseif difficulty <= GameActivity.EASYDIFFICULTY then
		self.contractDifficultyBonus = -1;
	elseif difficulty <= GameActivity.MEDIUMDIFFICULTY then
		self.contractDifficultyBonus = 0;
	elseif difficulty <= GameActivity.HARDDIFFICULTY then
		self.contractDifficultyBonus = 1;
	elseif difficulty <= GameActivity.NUTSDIFFICULTY then
		self.contractDifficultyBonus = 2;
	else
		self.contractDifficultyBonus = 3;
	end

	self.participants = {};

	for i, faction in ipairs(factions) do
		local reputation = 500;

		if faction ~= playerFaction then
			local preset = self.registry.presets.Faction[faction];
			local hostility = 0;

			if self.registry.presets.Faction[playerFaction].Nature ~= preset.Nature then
				hostility = hostility + 1;
			end

			if preset.IngroupPreference then
				hostility = hostility + 2;
			end

			reputation = math.floor(self.constants.ReputationHuntThreshold * (difficulty / 100) * hostility * (0.9 + 0.2 * math.random()));
		end

		self.participants[i] = { faction = faction, reputation = reputation };
	end

	self.missionBoard.generateRandomMissions(self);

	local repBudget = 800;
	local pistols = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.PISTOL, repBudget);
	local rifles = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.RIFLE, repBudget * 2);
	local shotguns = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.SHOTGUN, repBudget * 2);
	local snipers = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.SNIPER, repBudget * 2);
	local shields = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.SHIELD, repBudget);
	local diggers = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.DIGGER, repBudget * 0);
	local grenades = self.factions.makeListOfMostPowerfulWeapons(self, playerFaction, self.constants.WeaponTypes.GRENADE, repBudget);

	local actors = self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "AHuman", repBudget * 2)
		or self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "AHuman", math.huge)
		or self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "ACrab", math.huge)
		or self.factions.makeListOfMostPowerfulActorsOfClass(self, playerFaction, self.constants.ActorTypes.ANY, "Any", math.huge);

	local offers = self.registry.factionOffers[playerFaction];

	local units = {};

	for i = 1, math.max(4, self.playerVessel.clonesCapacity) do
		local offer = offers.Actor[actors[math.random(#actors)].Actor];
		local unit = { Preset = offer.preset, Class = offer.class, Module = offer.module, Identity = i - 1, Items = {} };

		local primary = rifles and (math.random(2) == 1 or i == 1 or i == 2 and not shotguns) and rifles
			or shotguns and (math.random(2) == 1 or i == 2) and shotguns
			or snipers and math.random(2) == 1 and snipers
			or pistols;
		local secondary = pistols and (primary ~= pistols or math.random(2) == 1) and pistols or shields;
		local tool = diggers and (math.random(2) == 1 or i == 4) and diggers or grenades;

		local weapon = primary and primary[math.random(#primary)];
		local sidearm = secondary and secondary[math.random(#secondary)];

		if weapon and sidearm then
			sidearm = self.spawning.matchSidearm(self, weapon, sidearm);
		end

		for _, choice in pairs{ weapon or false, sidearm or false, tool and tool[math.random(#tool)] or false, grenades and grenades[math.random(#grenades)] or false } do
			if choice then
				table.insert(unit.Items, self:describeItem(choice));
			end
		end

		table.insert(units, unit);
	end

	local hasCloneStorage = self.playerVessel.clonesCapacity > 0;
	self.arrivals = { crew = hasCloneStorage and {} or units, clones = hasCloneStorage and units or {}, items = {}, brains = {} };
end
