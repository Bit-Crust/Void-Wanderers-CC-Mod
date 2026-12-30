local tactics = {};

local function givePlayerBrain(self, actor, player, takeControl)
	self:SetPlayerBrain(actor, player);
	self.playerBrains[player + 1] = MOHandle(actor);

	if takeControl then
		self:SwitchToActor(actor, player, self:GetTeamOfPlayer(player));
	end

	actor:SendMessage("VW_SkillsChanged");
	self.units.setBrain(actor, true);
	self:GetBanner(GUIBanner.RED, player):ClearText();
end

--A medikit revives the dead as a living copy. A dead actor just loaded is not marked as dead until its health is looked at.
local function findRevivedBrain(self, player)
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if
			actor:GetNumberValue("VW_BrainOfPlayer") - 1 == player
			and actor.Team == self:GetTeamOfPlayer(player)
			and actor.Health > 0
			and not actor:IsDead()
			and not actor.ToDelete
		then
			return actor;
		end
	end end

	return nil;
end

local function makePlayerBrain(self, player, arrival)
	local brain = self.spawning.makeBrain(self, self.playerFaction, false);
	brain.Team = Activity.TEAM_1;
	brain.AIMode = Actor.AIMODE_SENTRY;
	brain:SetNumberValue("VW_BrainOfPlayer", player + 1);
	brain:SetNumberValue("VW_ShieldEnabled", 1);

	for name, value in pairs(arrival.Values or {}) do
		brain:SetNumberValue(name, value);
	end

	for _, item in ipairs(arrival.Items) do
		local object = self.spawning.makeItem(item.Class, item.Preset, item.Module);

		if object then
			brain:AddInventoryItem(object);
		end
	end

	return brain;
end

local function brainPoint(self, player)
	if self.isOnMission then
		return self.landingZone:FindUnitPoint();
	end

	local commanderPoints = self.sceneAreas.centers(self.sceneData, self.sceneAreas.pointAreaName("Garrison", self.vessel.set, "Commander"));

	return commanderPoints[player % #commanderPoints + 1];
end

local function hasLivingBrain(actor)
	return actor.Health > 0 and not (IsAHuman(actor) and ToAHuman(actor).Head == nil);
end

--The dead are among the particles, and are loaded there.
local function findBodies(isBrain)
	local bodies = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Particles, MovableMan.AddedParticles } do for object in set do
		if IsActor(object) and isBrain(object) then
			local actor = ToActor(object);
			table.insert(bodies, hasLivingBrain(actor) and 1 or #bodies + 1, actor);
		end
	end end

	return bodies;
end

--Takes a player's brain, living or dead, out of wherever it is, as an object owned by Lua. A body without a head is only a body.
local function takeBrain(self, isBrain)
	local bodies = findBodies(isBrain);
	local carriers = self:savedActors();

	if self.offSceneHolder then
		for object in self.offSceneHolder.Inventory do
			table.insert(carriers, ToActor(object));
		end
	end

	local brain = nil;

	for _, body in ipairs(bodies) do
		if IsAHuman(body) and ToAHuman(body).Head == nil then
			body:RemoveNumberValue("VW_BrainOfPlayer");
			self.units.setBrain(body, false);
		elseif not brain then
			brain = self:takeOutOfScene(body);
		end
	end

	brain = brain or self:takeFromOffScene(isBrain);

	for _, carrier in ipairs(carriers) do
		brain = brain or self:takeFromInventory(carrier, isBrain);
	end

	return brain;
end

--Whoever plays a campaign that is started or resumed has a brain, whatever became of theirs before: their own if there is still a
--body with it, or else a new one. It is where the other brains are, unless its body lies in the scene, but one lost on a mission is
--only given back in the ship. The brain of one who is not playing is held off scene until they are. Returns whose brains were given to
--them.
local function seatBrains(self)
	local areBrainsHere = not self.isOnMission or self.areBrainsOnMission;
	local arrivals = self.arrivals and self.arrivals.brains or {};
	local seated = {};

	self.deadPlayers = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local isPlaying = self:PlayerActive(player) and self:PlayerHuman(player);
		local isInPlace = false;
		local bodyPos = nil;

		local function isBrain(object)
			return object:GetNumberValue("VW_BrainOfPlayer") - 1 == player;
		end

		for _, body in ipairs(findBodies(isBrain)) do
			isInPlace = isInPlace or hasLivingBrain(body);
			bodyPos = bodyPos or body.Pos * 1;
		end

		for _, actor in ipairs(self:savedActors()) do
			if actor.Team == Activity.TEAM_1 then
				for item in actor.Inventory do
					isInPlace = isInPlace or isBrain(item) and hasLivingBrain(ToActor(item));
				end
			end
		end

		if self.offSceneHolder and not areBrainsHere then
			for object in self.offSceneHolder.Inventory do
				isInPlace = isInPlace or isBrain(object) and not object:NumberValueExists("VW_Absent");
			end
		end

		if not (isPlaying and (isInPlace or self.isOnMission and self.lostBrains[player + 1])) then
			local brain = takeBrain(self, isBrain);

			if not brain then
				--What is left of a body without a head is not where a new one is put.
				bodyPos = nil;

				if arrivals[player + 1] or isPlaying then
					brain = makePlayerBrain(self, player, arrivals[player + 1] or { Items = self:brainItems(), Values = self.lostBrains[player + 1] });
					self.lostBrains[player + 1] = nil;
				end
			end

			if brain then
				local actor = ToActor(brain);
				actor:RemoveNumberValue("VW_AboardX");
				actor:RemoveNumberValue("VW_AboardY");
				actor:RemoveNumberValue("VW_Absent");

				if actor.Health <= 0 then
					actor:RemoveWounds(actor.WoundCount);
					actor.Health = actor.MaxHealth;
					actor.Status = Actor.STABLE;
				end

				if not isPlaying then
					actor:SetNumberValue("VW_Absent", 1);
					self:holdOffScene(brain);
				elseif areBrainsHere then
					actor.Team = self:GetTeamOfPlayer(player);
					actor.Pos = bodyPos or brainPoint(self, player);
					self:putIntoScene(brain);
					seated[player + 1] = true;
				else
					self:holdOffScene(brain);
				end
			end
		end
	end

	return seated;
end

--Puts a new campaign's crew, clones and items where the vessel keeps them.
local function boardArrivals(self)
	for _, unit in ipairs(self.arrivals.crew) do
		local actor = self.storage.makeClone(self, unit);

		if actor then
			actor:RemoveNumberValue("VW_PreEquippedItemsPending");
			self.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
			actor.Pos = unit.Position or self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
			self:putIntoScene(actor);
		end
	end

	for _, clone in ipairs(self.arrivals.clones) do
		self.storage.storeClone(self, self.storage.makeClone(self, clone));
	end

	for _, item in ipairs(self.arrivals.items) do
		for _ = 1, item.Count do
			self.storage.storeItem(self, self.spawning.makeItem(item.Class, item.Preset, item.Module));
		end
	end
end

--Those who stayed aboard are put back where they stood, and those who come back from a scene onto the landing deck.
local function boardCrew(self)
	local function isUnit(object)
		return (object.ClassName == "AHuman" or object.ClassName == "ACrab") and not object:NumberValueExists("VW_Absent");
	end

	local unit = self:takeFromOffScene(isUnit);

	while unit do
		if unit:NumberValueExists("VW_AboardX") then
			unit.Pos = Vector(unit:GetNumberValue("VW_AboardX"), unit:GetNumberValue("VW_AboardY"));
			unit:RemoveNumberValue("VW_AboardX");
			unit:RemoveNumberValue("VW_AboardY");
		else
			unit.Pos = self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
		end

		self:putIntoScene(unit);
		unit = self:takeFromOffScene(isUnit);
	end

	for _, actor in ipairs(self.deployedActors or {}) do
		actor.Pos = self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
		self:putIntoScene(actor);
	end

	self.deployedActors = nil;
end

--The engine's update comes before the activity's and tries the whole team for each player it finds without a unit, sounding an
--error for every one already taken, so units are handed out before its first. A panel is for whoever would be left without one.
local function assignUnits(self)
	local held = {};
	local unitless = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local controlled = self:GetControlledActor(player);

		--What the engine still has as controlled may be of the scene left, its memory since taken by an actor of this one.
		if MovableMan:IsActor(controlled) and controlled:IsPlayerControlled() and controlled:GetController().Player == player then
			held[controlled.UniqueID] = true;
		elseif self.units.isPlayerAlive(self, player) then
			table.insert(unitless, player);
		end
	end

	for _, player in ipairs(unitless) do
		local unit = nil;
		local panel = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if
				actor.Team == Activity.TEAM_1
				and actor:IsControllable()
				and actor.PlayerControllable
				and not actor:IsDead()
				and not held[actor.UniqueID]
				and not self:IsOtherPlayerBrain(actor, player)
			then
				if actor:IsInGroup("Control Panels") then
					panel = panel or actor;
				else
					unit = unit or actor;
				end
			end
		end end

		unit = unit or panel;

		if unit then
			self:SwitchToActor(unit, player, Activity.TEAM_1);
			held[unit.UniqueID] = true;
		end
	end
end

--What becomes of whoever loses their brain. In a hardcore game they are out until it is revived. In any other its body is gibbed,
--they go on with what units there are, and a brain with all that it had learned awaits them aboard the ship.
local function loseBrain(self, player, body)
	self.playerBrains[player + 1] = nil;
	self:SetPlayerBrain(nil, player);

	if self.hardcoreId then
		self.deadPlayers[player + 1] = true;
		return;
	end

	local controlled = self:GetControlledActor(player);
	local hasUnit = MovableMan:IsActor(controlled) and controlled:IsPlayerControlled() and not (body and controlled.UniqueID == body.UniqueID);

	self.lostBrains[player + 1] = self.brainRecords[player + 1] or {};
	self.brainLossTimers[player + 1] = Timer();
	self.brainLossTimers[player + 1]:SetSimTimeLimitS(self.constants.BrainReturnDelay);

	--The engine makes whoever had a brain and has none let go of their unit and watch, but not whoever never had one.
	self:SetPlayerHadBrain(player, not hasUnit);

	if body and MovableMan:ValidMO(body) then
		--Gibbing would play it again.
		body.DeathSound = nil;
		body:GibThis();
	end

	FrameMan:SetScreenText(self.isOnMission and "BRAIN LOST\nReturn to the ship to restore it" or "BRAIN LOST", self:ScreenOfPlayer(player), 0, self.constants.BrainReturnDelay * 1000, true);
end

--Once its death has been seen, a brain lost in the ship is replaced, and whoever lost theirs elsewhere is given another unit.
local function moveOnFromLosses(self)
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local timer = self.brainLossTimers[player + 1];

		if timer and timer:IsPastSimTimeLimit() then
			local isWatching = self:GetViewState(player) == Activity.OBSERVE;
			self.brainLossTimers[player + 1] = nil;

			if not self.isOnMission then
				local brain = makePlayerBrain(self, player, { Items = self:brainItems(), Values = self.lostBrains[player + 1] });
				self.lostBrains[player + 1] = nil;
				brain.Pos = brainPoint(self, player);
				self:putIntoScene(brain);
				givePlayerBrain(self, brain, player, isWatching);
				brain:FlashWhite(500);
			elseif isWatching then
				self:SetPlayerHadBrain(player, false);
				self:SetViewState(Activity.NORMAL, player);
				self:GetBanner(GUIBanner.RED, player):ClearText();
				assignUnits(self);
			end
		end
	end
end

--Only a brain that was in this scene can have died in it; one left aboard is not looked for on the ground. One carried off to
--orbit is gone with its craft.
local function trackBrains(self)
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local handle = self.playerBrains[player + 1];

		if self:PlayerActive(player) and self:PlayerHuman(player) and self.deadPlayers[player + 1] then
			local brain = findRevivedBrain(self, player);

			if brain then
				self.deadPlayers[player + 1] = nil;
				givePlayerBrain(self, brain, player, true);
			end
		elseif self.units.isPlayerAlive(self, player) and handle then
			local brain = handle();
			local team = self:GetTeamOfPlayer(player);

			if handle.dead or brain and brain.Status >= Actor.DYING then
				loseBrain(self, player, brain);
			else
				if brain then
					local record = {};

					for _, name in ipairs(self.units.brainValues) do
						if brain:NumberValueExists(name) then
							record[name] = brain:GetNumberValue(name);
						end
					end

					self.brainRecords[player + 1] = record;
				end

				--The engine gives a craft's team to whatever it carries, and whoever takes it in is not to change sides.
				if brain and brain.Team ~= team then
					brain.Team = team;
				end

				--A craft takes in a copy and deletes the original, which the engine then forgets as the player's brain and takes the
				--player's control away. Whatever holds the brain is made the player's brain instead, as the engine's evacuation
				--expects, unless it is a craft of another team, which SetPlayerBrain and SwitchToActor would give the player's team.
				local holder;

				for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
					if not holder and not actor.ToDelete and actor:HasObjectInGroup(handle.tag) then
						holder = actor;
					end
				end end

				local engineBrain = self:GetPlayerBrain(player);

				if holder and holder.Team == team then
					if not engineBrain or engineBrain.UniqueID ~= holder.UniqueID then
						self:SetPlayerBrain(holder, player);

						if not self:GetControlledActor(player) then
							self:SwitchToActor(holder, player, team);
						end
					end
				elseif holder and self:PlayerHadBrain(player) then
					--Without a brain, units are still given to whoever never had one.
					self:SetPlayerBrain(nil, player);
					self:SetPlayerHadBrain(player, false);
				end
			end
		end
	end

	moveOnFromLosses(self);
end

function tactics.start(self, isNewScene)
	print("VoidWanderers:Tactics:start");

	self.selection = dofile("VoidWanderers.rte/Activities/Utility/Selection.lua");
	self.missionPoints = dofile("VoidWanderers.rte/Activities/Utility/MissionPoints.lua");

	self.missionHandler = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/MissionHandler.lua");
	self.missionHandler:Initialize(self);
	self.experienceHandler = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/ExperienceHandler.lua");
	self.experienceHandler:Initialize(self);
	self.soundHandler = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/SoundHandler.lua");
	self.soundHandler:Initialize(self);
	self.command = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Command.lua");
	self.command:Initialize(self);

	self.panels = {};

	for key, name in pairs({ ship = "Ship", storage = "Storage", clones = "Clones", itemShop = "ItemShop", cloneShop = "CloneShop", beam = "Beam", turrets = "Turrets", lz = "LZ", bombs = "Bombs" }) do
		self.panels[key] = setmetatable(dofile("VoidWanderers.rte/Activities/Tactics/Panels/" .. name .. ".lua"), { __index = dofile("VoidWanderers.rte/Activities/Tactics/Panels/Panel.lua") });
		self.panels[key]:Initialize(self);
	end

	self.atShop = false;

	self.holdTimer = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.holdTimer[player + 1] = Timer();
		self:SetViewState(Activity.NORMAL, player);
	end
	
	self.AllowsUserSaving = not self.hardcoreId;
	self.BuyMenuEnabled = false;
	self.shopsCreated = false;

	self.damageExperienceTimer = Timer();
	self.damageExperienceTimer:SetSimTimeLimitS(self.constants.DamageExperienceInterval);

	self.teleportEffectTimer = Timer();

	self.sceneTimer = Timer();

	local sceneModule = SceneMan.Scene.ModuleName;

	--A scene resumed from a save is read into the save's module; its preset name is set back to the original's, which unqualified lookup finds first.
	--TODO: For the next release, a scene resumed from a save should keep the module of the scene it was saved from.
	if PresetMan:IsModuleUserdata(sceneModule) then
		sceneModule = PresetMan:GetPreset("Scene", SceneMan.Scene.PresetName, -1).ModuleName;
	end

	self.sceneData = self.sceneAreas.read(self, SceneMan.Scene, sceneModule);

	if isNewScene then
		self.vessel = nil;
		self.mission = nil;
		self.sceneScript = nil;
		self.encounter = nil;
		self.reportData = {};

		--A vessel on the ground has none of what keeps one in space alive, so a site's vessels are only places.
		local location = self.registry.presets.Location[self.location];
		local isPlayers = not self.isOnMission;
		local inSpace = isPlayers or location and self.registry.presets.LocationKind[location.Kind].Adrift;
		local set = inSpace and self.sceneAreas.setsWith(self.sceneData, "Garrison", "Base")[1];

		if set then
			self.vessel = isPlayers and self.playerVessel or self:makeVessel({ team = Activity.TEAM_2 });
			self.vessel.set = set;
			self.vessel:create(self);
		end
	else
		self.playerVessel = self:loadObject("playerVesselData");
		self.vessel = self.isOnMission and self:loadObject("vesselData") or not self.isOnMission and self.playerVessel or nil;
		self.mission = self:loadObject("missionData");
		self.sceneScript = self:loadObject("sceneScriptData") or self:loadObject(self.legacyCF.renamedSaveKeys.sceneScriptData);
		self.encounter = self:loadObject("encounterData");
		self.reportData = self.saveLoadHandler:ReadSavedStringAsTable("reportData");
	end

	-- Display gold like normal since the buy menu is disabled
	self:SetTeamFunds(self.economy.getPlayerGold(self), Activity.TEAM_1);

	self:SetTeamAISkill(Activity.TEAM_1, self.playerSkill);

	for team = Activity.TEAM_1 + 1, Activity.MAXTEAMCOUNT - 1 do
		self:SetTeamAISkill(team, self.cpuSkill);
	end

	if not self.isOnMission then
		print("VoidWanderers:Tactics:StartActivity:Vessel");

		if self.location ~= "Station Ypsilon-2" then
			local newLoc = Vector(48, 48):DegRotate(self.blackMarketTimer.ElapsedSimTimeS * 0.01);
			newLoc = Vector(math.floor(newLoc.X), math.floor(newLoc.Y));
			self.registry.presets.Location["Station Ypsilon-2"].Position = newLoc;
		end

		self.soundHandler:StartMusic(self.constants.MusicTypes.SHIP_CALM);

		if isNewScene then
			if self.arrivals then
				boardArrivals(self);
			end

			boardCrew(self);
		end

		self.panels.ship:Create();
		self.panels.storage:Create();
		self.panels.clones:Create();
		self.panels.beam:Create();
		self.panels.turrets:Create();

		local location = self.registry.presets.Location[self.location];

		if isNewScene and location and not location.Planet then
			self.location = nil;
		end
	end

	if self.isOnMission then
		print("VoidWanderers:Tactics:StartActivity:Mission");
		self.soundHandler:StartMusic(self.constants.MusicTypes.MISSION_CALM);

		self.pts = self.missionPoints.readPtsData(self, self.sceneData);

		local contract = self.missionBoard.contractAt(self, self.location);
		local missionPreset = nil;

		if isNewScene then
			local uncontracted = self.locations.uncontractedMissions(self, self.registry.presets.Location[self.location]);
			missionPreset = self.registry.presets.Mission[contract and contract.mission or uncontracted[math.random(#uncontracted)]];
		end

		local deploymentRequirement = missionPreset and self.missionPoints.requirementOf(missionPreset, "Deployment");
		self.missionDeploySet = self.mission and self.mission.deploySet or self.missionPoints.getRandomMissionPointsSet(self.pts, "Deployment", deploymentRequirement and deploymentRequirement.PointTypes);

		self.landingZone = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/LandingZone.lua");
		self.landingZone:Initialize(self);
		self.bombing = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Bombing.lua");
		self.bombing:Initialize(self);
		self.panels.lz:Create();
		self.panels.lz:Open();
		self.panels.bombs:Create();

		if isNewScene then
			self.deployedTroops = #self.deployedActors;

			for _, actor in ipairs(self.deployedActors) do
				actor.Pos = self.landingZone:FindUnitPoint();
				self:putIntoScene(actor);
			end

			self.deployedActors = nil;

			for actor in MovableMan.Actors do
				if actor.ClassName == "ADoor" then
					actor.Team = Activity.TEAM_2;
				end
			end

			local mission = {};
			mission.deploySet = self.missionDeploySet;
			mission.stage = self.constants.MissionStages.ACTIVE;
			mission.advanceMissions = true;
			mission.status = "";
			mission.difficulty = self.locations.difficultyAt(self, self.location);
			mission.reputationReward = 0;
			mission.goldReward = 0;

			mission.scriptPath = missionPreset.ScriptPath;
			mission.pointSets = {};

			for _, requirement in ipairs(missionPreset.Requirements) do
				local kind = requirement.PointSetKind;
				local isContracted = false;

				for _, set in ipairs(kind == "Garrison" and contract and self.missionPoints.completeSets(self.pts, kind, requirement.PointTypes) or {}) do
					isContracted = isContracted or set == contract.garrison;
				end

				mission.pointSets[kind] = kind == "Deployment" and self.missionDeploySet or isContracted and contract.garrison or self.missionPoints.getRandomMissionPointsSet(self.pts, kind, requirement.PointTypes);
			end

			local securityIncrement = self.constants.SecurityIncrementPerDeployment;

			if contract then
				securityIncrement = securityIncrement + self.constants.SecurityIncrementPerMission;

				mission.difficulty = self.missionBoard.getFullMissionDifficulty(self, contract);
				mission.goldReward = self.missionBoard.goldRewardOf(self, contract);
				mission.reputationReward = self.missionBoard.calculateReward(self, missionPreset.ReputationRewardPerDifficulty, mission.difficulty);

				mission.missionContractor = contract.contractor;
				local contractorFaction = self.factions.getPlayerFaction(self, mission.missionContractor);
				local contractorTech = self.factions.getTechLevelFromDifficulty(self, contractorFaction, mission.difficulty);
				self.spawning.createAIUnitPresets(self, mission.missionContractor, contractorTech);

				mission.missionTarget = contract.target;
				local targetFaction = self.factions.getPlayerFaction(self, mission.missionTarget);
				local targetTech = self.factions.getTechLevelFromDifficulty(self, targetFaction, mission.difficulty);
				self.spawning.createAIUnitPresets(self, mission.missionTarget, targetTech);
			end

			mission.garrisonDensity = self.garrisons.density(missionPreset, mission.difficulty);

			local isLocationSecurityTracking = self.registry.presets.Location[self.location].Security ~= nil;
			local security = self.locations.getLocationSecurity(self, self.location);
			
			if isLocationSecurityTracking then
				self.locations.setLocationSecurity(self, self.location, security + securityIncrement);
			end

			local location = self.registry.presets.Location[self.location];
			local sceneScriptPath = location.SceneScriptPath or self.registry.presets.LocationKind[location.Kind].SceneScriptPath;

			self.mission = setmetatable(mission, { __index = dofile(mission.scriptPath) });
			self.mission:create(self);

			if sceneScriptPath then
				self.sceneScript = setmetatable({ scriptPath = sceneScriptPath }, { __index = dofile(sceneScriptPath) });
				self.sceneScript:create(self);
			end

			local crts = self.missionPoints.getPointsArray(self.pts, "Deployment", self.missionDeploySet, "Crate");
			local amount = math.min(math.ceil(self.constants.CratesRate * #crts), #crts);
			local crtspos = self.selection.randomSampleOfList(crts, amount);

			for i = 1, #crtspos do
				local cachePreset = math.random() < self.constants.ActorCratesRate and "Crate" or "Case";
				local cacheClass = (cachePreset == "Case" and math.random() < 0.01) and "AHuman" or "Attachable";
				local cache = nil;

				if cacheClass == "AHuman" then
					cache = CreateAHuman(cachePreset, self.ModuleName);
				else
					cache = CreateAttachable(cachePreset, self.ModuleName);
				end

				if cache then
					cache.Pos = crtspos[i] + Vector(math.random(-10, 10), math.random(-3, 3));
					cache.RotAngle = math.random() * 0.6 - 0.3;

					if math.random() < self.constants.CrateRandomLocationsRate then
						local materialThreshold = 100;
						local airPenalty = 50;
						local surroundingStrength = 0;
						local paddingX = SceneMan.SceneWrapsX and 0 or 50;
						local paddingY = SceneMan.SceneWrapsY and 0 or 50;
						local potentialX = math.random(paddingX, SceneMan.SceneWidth - paddingX);
						local potentialY = math.random(paddingY, SceneMan.SceneHeight - paddingY);
						local terrCheck = SceneMan:GetTerrMatter(potentialX, potentialY);

						if terrCheck == rte.airID then
							potentialY = potentialY + SceneMan:FindAltitude(Vector(potentialX, potentialY), 0, 0);
							potentialY = math.random(potentialY, SceneMan.SceneHeight - 50);
							terrCheck = SceneMan:GetTerrMatter(potentialX, potentialY);
						end

						if terrCheck ~= rte.airID then
							surroundingStrength = surroundingStrength + SceneMan:GetMaterialFromID(terrCheck).StructuralIntegrity;
							local radius = cache.Radius;
							local dots = 5;

							for i = 1, dots do
								local theta = (math.pi * 2) * (i / dots);
								local checkX = potentialX + radius * math.cos(theta);
								local checkY = potentialY + radius * math.sin(theta);
								terrCheck = SceneMan:GetTerrMatter(checkX, checkY);
								surroundingStrength = surroundingStrength + SceneMan:GetMaterialFromID(terrCheck).StructuralIntegrity;

								if terrCheck == rte.airID then
									surroundingStrength = surroundingStrength + airPenalty;
								end
							end

							if surroundingStrength < materialThreshold * (1 + dots) then
								cache.Pos = Vector(potentialX, potentialY);
								cache.RotAngle = math.random() * math.pi * 2;
							end
						end
					end

					cache.PinStrength = cache.GibImpulseLimit * 0.1;

					MovableMan:AddMO(cache);
				end
			end

			if self.fogOfWarEnabled then
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), Activity.TEAM_2);
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), Activity.TEAM_1);

				if not self.vessel then
					for x = 0, SceneMan.SceneWidth - 1, self.constants.FogOfWarResolution do
						local altitude = Vector(0, 0);
						SceneMan:CastTerrainPenetrationRay(Vector(x, 0), Vector(0, SceneMan.Scene.Height), altitude, 50, 0);

						if altitude.Y > 1 then
							SceneMan:RevealUnseenBox(x - 10, 0, self.constants.FogOfWarResolution + 20, altitude.Y + 10, Activity.TEAM_2);
							SceneMan:RevealUnseenBox(x - 10, 0, self.constants.FogOfWarResolution + 20, altitude.Y + 10, Activity.TEAM_1);

							if false and math.random(1, 1000) <= 4 then
								local onScreen = false;
								local platonicCrab = ToACrab(PresetMan:GetPreset("ACrab", "Crab", "Base.rte"));
								local platonicMegaCrab = ToACrab(PresetMan:GetPreset("ACrab", "Mega Crab", "Base.rte"));
								platonicCrab = math.random(1, 100) >= 100 and platonicMegaCrab or platonicCrab;

								for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
									onScreen = FrameMan.PlayerScreenWidth / 2 >= platonicCrab.Radius + SceneMan:ShortestDistance(Vector(x, 0), Vector(CameraMan:GetOffset(player).X + FrameMan.PlayerScreenWidth / 2, 0), true).Magnitude;
									
									if onScreen then
										break;
									end
								end
							
								if not onScreen then
									local crab = platonicCrab:Clone();

									if crab then
										crab.Pos = altitude + Vector(0, -128);
										MovableMan:AddActor(crab);
									end
								end
							end
						end
					end
				end

				for actor in MovableMan.AddedActors do
					if not IsADoor(actor) and actor.CanRevealUnseen then
						for angle = 0, math.pi * 2, 0.05 do
							SceneMan:CastSeeRay(actor.Team, actor.EyePos, Vector(150 + FrameMan.PlayerScreenWidth * 0.5, 0):RadRotate(angle), Vector(), 25, self.constants.FogOfWarResolution);
						end
					end
				end
			end

			for team = Activity.TEAM_2, Activity.MAXTEAMCOUNT - 1 do
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), team);
			end
		end
	end

	local previouslyControlledActors = not isNewScene and self.saveLoadHandler:ReadSavedStringAsTable("controlledActors") or {};

	self.lostBrains = self.lostBrains or {};
	self.brainRecords = {};
	self.brainLossTimers = {};

	local isComingAboard = not self.isOnMission and not self.hardcoreId;
	local seated = (self.arrivals or not isNewScene or isComingAboard) and seatBrains(self) or {};
	self.playerBrains = {};

	--The engine gives a loaded game's brains to its players in no order, and lets nobody control another's, so all are taken back
	--before any is given. It denies units to whoever had a brain and has none, so one whose brain is not in this scene never had any.
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self.units.isPlayerAlive(self, player) then
			self:SetPlayerBrain(nil, player);
			self:SetPlayerHadBrain(player, false);
		end
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self.deadPlayers[player + 1] then
			--A loaded game forgets who had a brain, and the engine gives actors to whoever never did.
			self:SetPlayerBrain(nil, player);
			self:SetPlayerHadBrain(player, true);
		elseif self.units.isPlayerAlive(self, player) then
			for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Particles, MovableMan.AddedParticles } do for object in set do
				if IsActor(object) and object:GetNumberValue("VW_BrainOfPlayer") - 1 == player then
					local actor = ToActor(object);
					givePlayerBrain(self, actor, player, (isNewScene or seated[player + 1]) and not actor:IsDead());
				end
			end end
		end
	end

	self.arrivals = nil;

	if not isNewScene then
		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			-- Game forgets many important things, have to reaffirm
			self.units.setBrain(actor, self.units.isBrain(actor));
			self.units.setAlly(actor, self.units.isAlly(actor));
		end end

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local actor = previouslyControlledActors[player + 1];

			if self:PlayerActive(player) and self:PlayerHuman(player) and not seated[player + 1] and type(actor) == "userdata" and IsActor(actor) then
				self:SwitchToActor(actor, player, Activity.TEAM_1);
			end

			--The engine leaves a screen wherever the last activity had it, the scene's top left corner at first. The scroll target is
			--walked over in steps short enough that the engine does not take any for a jump across the seam of a wrapping scene, which
			--it would answer by shifting the screen a scene's width away.
			local controlled = self:PlayerActive(player) and self:GetControlledActor(player);
			local screen = self:ScreenOfPlayer(player);

			if controlled and screen >= 0 then
				local from = CameraMan:GetScrollTarget(screen);
				local leap = controlled.Pos - from;
				local steps = math.max(1, math.ceil(4 * math.max(math.abs(leap.X) / SceneMan.SceneWidth, math.abs(leap.Y) / SceneMan.SceneHeight)));

				for step = 1, steps do
					CameraMan:SetScrollTarget(from + leap * (step / steps), 1, screen);
				end

				CameraMan:SetOffset(Vector(controlled.Pos.X - FrameMan.PlayerScreenWidth / 2, controlled.Pos.Y - FrameMan.PlayerScreenHeight / 2), screen);
			end
		end
	end

	assignUnits(self);

	self.loadoutIcons = {
		{ path = "VoidWanderers.rte/GUIs/Icons/Elite.png", groups = { "Artifacts" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Breacher.png", groups = { "Tools - Breaching" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Digger.png", groups = { "Tools - Diggers" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Builder.png", groups = { "Tools - Constructors" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Explosives.png", groups = { "Weapons - Explosive" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Sniper.png", groups = { "Weapons - Sniper" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Melee.png", groups = { "Weapons - Melee" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Shield.png", groups = { "Shields" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Scanner.png", names = { "Scanner" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Engineer.png", names = { "Disarmer" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Medic.png", names = { "Medikit", "Medical Dart Gun", "First Aid Kit", "Medical Healer Mk3" } },
	};

	self.namingActor = nil;
	self.namingPlayer = nil;
	self.keyString = {
		[9] = "\n",
		[32] = " ",
		[33] = "!",
		[34] = '"',
		[35] = "#",
		[36] = "$",
		[37] = "%",
		[38] = "&",
		[39] = "'",
		[40] = "(",
		[41] = ")",
		[42] = "*",
		[43] = "+",
		[44] = ",",
		[45] = "-",
		[46] = ".",
		[47] = "/",
		[48] = "0",
		[49] = "1",
		[50] = "2",
		[51] = "3",
		[52] = "4",
		[53] = "5",
		[54] = "6",
		[55] = "7",
		[56] = "8",
		[57] = "9",
		[58] = ":",
		[59] = "",
		[60] = "<",
		[61] = "=",
		[62] = ">",
		[63] = "?",
		[64] = "@",
		[91] = "[",
		[92] = "\\",
		[93] = "]",
		[94] = "^",
		[95] = "_",
		[96] = "`",
		[97] = "a",
		[98] = "b",
		[99] = "c",
		[100] = "d",
		[101] = "e",
		[102] = "f",
		[103] = "g",
		[104] = "h",
		[105] = "i",
		[106] = "j",
		[107] = "k",
		[108] = "l",
		[109] = "m",
		[110] = "n",
		[111] = "o",
		[112] = "p",
		[113] = "q",
		[114] = "r",
		[115] = "s",
		[116] = "t",
		[117] = "u",
		[118] = "v",
		[119] = "w",
		[120] = "x",
		[121] = "y",
		[122] = "z",
	};
	self.nameString = {};
	self.actorList = {};
	self.killClaimRange = 50 + (FrameMan.PlayerScreenWidth + FrameMan.PlayerScreenHeight) * 0.3;
end

function tactics.update(self)
	self:ClearObjectivePoints();

	self.economy.changePlayerGold(self, 0);
	
	for i = 1, #self.actorList do
		local hit = self.actorList[i];
		local victim = hit and MovableMan:FindObjectByUniqueID(hit.VictimID);
		
		if hit and not (victim and MovableMan:IsActor(victim)) then
			local killerCandidates = {};
			local killerDistances = {};

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_1 and (IsAHuman(actor) or IsACrab(actor)) and not self.units.isAlly(actor) then
					local dist = SceneMan:ShortestDistance(actor.ViewPoint, hit.ViewPoint, true);

					if dist:MagnitudeIsLessThan(self.killClaimRange) then
						local obstructionTotal = 0;

						if dist:MagnitudeIsGreaterThan(actor.Radius) then
							local checkPos = { actor.ViewPoint + dist * 0.2, hit.ViewPoint - dist * 0.2 };

							for i = 1, #checkPos do
								local materialStruck = SceneMan:GetMaterialFromID(SceneMan:GetTerrMatter(checkPos[i].X, checkPos[i].Y));
								obstructionTotal = obstructionTotal + math.floor(materialStruck.StructuralIntegrity ^ 0.5);
							end
						end

						table.insert(killerCandidates, actor);
						table.insert(killerDistances, dist.Magnitude + obstructionTotal);
					end
				end
			end

			for i, killer in ipairs(killerCandidates) do
				local distanceProportion = killerDistances[i] / self.killClaimRange;
				local healthProportion = killer.Health / killer.MaxHealth;
				local riskFactor = 3 - math.min(healthProportion + distanceProportion, 2);
				local powerDampingFactor = 10 + math.abs(killer:GetGoldValue(0, 0.2, 0.2));
				local sharedGain = math.ceil(hit.Value / #killerCandidates / powerDampingFactor * riskFactor);
				
				if sharedGain > 0 then
					if self.units.isPlayerBrain(killer) then
						local levelUp = self.experienceHandler:AwardBrainExperience(sharedGain, killer:GetNumberValue("VW_BrainOfPlayer") - 1);
						local effect = self.spawning.createTextEffect("+" .. sharedGain .. " exp" .. (levelUp and "\nLEVEL UP!" or ""));

						if effect then
							effect.Pos = killer.AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
							MovableMan:AddParticle(effect);
						end
					elseif not self.units.isBrain(killer) then
						self.experienceHandler:GiveXP(killer, sharedGain);
					end
				end
			end
		end

		self.actorList[i] = nil;
	end

	local namingActor = self.namingActor and self.namingActor:actor();

	for actor in MovableMan.Actors do
		local actorTeam = actor.Team;
		local isFriendly = actorTeam == Activity.TEAM_1;

		if not isFriendly then
			if actor.Pos.Y > 0 then
				local fragValue = 0;
				
				if not actor:NumberValueExists("VW_FragValue") then
					local veterancy = actor:GetNumberValue("VW_Veterancy");
					local prestige = actor:GetNumberValue("VW_Prestige");
					fragValue = math.abs(actor:GetGoldValue(0, 1, 1)) * (1 + veterancy / #self.units.veterancyThresholds) * math.sqrt(1 + prestige) / 2;

					actor:SetNumberValue("VW_FragValue", fragValue);
				else
					fragValue = actor:GetNumberValue("VW_FragValue");
				end

				self.actorList[#self.actorList + 1] = {
					VictimID = actor.UniqueID,
					Team = actorTeam,
					Value = fragValue,
					ViewPoint = actor.ViewPoint,
				};
			end
		elseif
			actor:IsPlayerControlled()
			and self.units.isCommander(actor)
			and actor:GetController():IsState(Controller.PRESS_PRIMARY)
			and IsAHuman(actor)
			and ToAHuman(actor).EquippedItem
			and not ToAHuman(actor).EquippedItem.ToDelete
			and ToAHuman(actor).EquippedItem.ModuleName == "VoidWanderers.rte"
		then
			local human = ToAHuman(actor);
			
			local object = human.EquippedItem;
			local kind = object.PresetName;
			local delete = false;

			if kind == "Blueprint" or kind == "Blackprint" then
				local print = object;
				local text = print:GetStringValue("VW_Text");
				local class = print:GetStringValue("VW_ClassUnlock");
				local preset = print:GetStringValue("VW_PresetUnlock");
				local module = print:GetStringValue("VW_ModuleUnlock");
				local alreadyUnlocked = self.factions.isEntityUnlocked(self, kind, class, preset, module);

				if text == "" or alreadyUnlocked then
					text = "Nothing of value was found." .. (alreadyUnlocked and ("\\n" .. preset .. " already unlocked.") or "");
				else
					self.factions.unlockEntity(self, kind, class, preset, module);
					human:FlashWhite(50);
				end

				local effect = self.spawning.createTextEffect(text);
				effect.Pos = actor.AboveHUDPos + Vector(0, -8);
				MovableMan:AddParticle(effect);
			end

			if delete then
				object.ToDelete = true;
			end
		end

		local isVisible = not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1);
		--The engine hides only other teams' HUDs in the unseen, and allies are of the players' team without revealing it.
		if not isVisible and actor.HUDVisible then
			actor.HUDVisible = false;
			actor:SetNumberValue("VW_HUDUnseen", 1);
		elseif isVisible and actor:NumberValueExists("VW_HUDUnseen") then
			actor.HUDVisible = true;
			actor:RemoveNumberValue("VW_HUDUnseen");
		end

		if self.constants.EnableIcons then
			if
				actor.HUDVisible
				and (isFriendly or SettingsMan.ShowEnemyHUD)
				and isVisible
			then
				local cont = actor:GetController();
				local pieMenuOpen = cont:IsState(Controller.PIE_MENU_ACTIVE);
				local prestige = actor:GetNumberValue("VW_Prestige");
				local veterancy = actor:GetNumberValue("VW_Veterancy");
				local name = actor:GetStringValue("VW_Name");
				local velOffset = actor.Vel * rte.PxTravelledPerFrame;
				local offsetY = (actor:IsPlayerControlled() and actor.ItemInReach) and -8 or -1;
				local nameToDisplay = (name and name ~= "") or (namingActor and namingActor.UniqueID == actor.UniqueID);
				local badgeToDisplay = not self.units.isBrain(actor) and (actor.Team == Activity.TEAM_1 or veterancy > 0 or prestige > 0);

				local iconColumnDrawn = false;

				if isFriendly and not pieMenuOpen then
					local iconPos = (actor.Pos + velOffset + Vector(-8, -math.ceil(actor.Height * 0.5) + 8)).Floored;

					if self.units.isAlly(actor) or self.units.isBrain(actor) and not self.units.isPlayerBrain(actor) then
						local path = self.units.isBrain(actor) and "VoidWanderers.rte/GUIs/Icons/Brain.png" or "VoidWanderers.rte/GUIs/Icons/Ally.png";
						PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, iconPos, path, 0, false, false);
					else
						iconPos = iconPos + Vector(-13, 0);
						local step = Vector(0, nameToDisplay and 13 or -13);

						for _, icon in ipairs(self.loadoutIcons) do
							local carried = false;

							for _, group in ipairs(icon.groups or {}) do
								carried = carried or actor:HasObjectInGroup(group);
							end

							for _, name in ipairs(icon.names or {}) do
								carried = carried or actor:HasObject(name);
							end

							if carried then
								PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, iconPos, icon.path, 0, false, false);
								iconPos = iconPos + step;
								iconColumnDrawn = true;
							end
						end
					end
				end

				if nameToDisplay or badgeToDisplay then
					local aboveHeadPos = (actor.Pos + velOffset + Vector(iconColumnDrawn and -34 or -20, 8 - actor.Height * 0.5)).Floored;
					local actorPlayer = actor:GetController().Player;

					if actorPlayer == Activity.PLAYER_NONE then
						PrimitiveMan:DrawTextPrimitive(actorPlayer, (actor.AboveHUDPos + velOffset + Vector(1, offsetY - 7)).Floored, name, false, 1);

						if badgeToDisplay then
							self.drawing.drawBadge(actorPlayer, aboveHeadPos, veterancy, prestige);
						end
					else
						for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
							local screen = self:ScreenOfPlayer(player);

							if screen >= 0 then
								if actorPlayer == player then
									local camOff = CameraMan:GetOffset(screen);
									local postfix = prestige > 0 and ("+" .. prestige) or "";
									local pos;

									pos = camOff + Vector(27, self.units.isBrain(actor) and 35 or 24);
									PrimitiveMan:DrawTextPrimitive(screen, pos, name, false, 0);

									if badgeToDisplay then
										pos = camOff + Vector(27, 12) + Vector(56, 0);
										PrimitiveMan:DrawTextPrimitive(screen, pos, postfix, false, 0);

										local capped = self.units.veterancyThresholds[veterancy + 1] == nil;
										local topLeft = camOff + Vector(27, 16);
										local bottomRight = camOff + Vector(28, 17) + Vector(50, 6);
										local progress = capped and 1 or (actor:GetNumberValue("VW_XP") - (self.units.veterancyThresholds[veterancy] or 0)) / (self.units.veterancyThresholds[veterancy + 1] - (self.units.veterancyThresholds[veterancy] or 0));
										local palette = { 118, 71, 80 };

										self.drawing.drawBadge(screen, camOff + Vector(19, 20), veterancy, prestige);
										self.drawing.drawProgressBar(screen, topLeft.X, topLeft.Y, bottomRight.X, bottomRight.Y, progress, palette);
									end
								else
									PrimitiveMan:DrawTextPrimitive(screen, (actor.AboveHUDPos + velOffset + Vector(1, offsetY - 7)).Floored, name, false, 1);

									if badgeToDisplay then
										self.drawing.drawBadge(screen, aboveHeadPos, veterancy, prestige);
									end
								end
							end
						end
					end
				end
			end
		end

		self.experienceHandler:LevelUp(actor);

		local actorMaxxed = actor:GetNumberValue("VW_Veterancy") >= #self.units.veterancyThresholds;
		local pie = actor.PieMenu:GetFirstPieSliceByPresetName("Claim Prestige PieSlice");

		if actorMaxxed and not pie then
			pie = CreatePieSlice("Claim Prestige PieSlice", "VoidWanderers.rte");

			if not actor.PieMenu:AddPieSliceIfPresetNameIsUnique(pie, self) then
				pie = nil;
			end
		end

		if pie then
			pie.Enabled = actorMaxxed;
			
			if not actorMaxxed then
				actor.PieMenu:RemovePieSlice(pie);
			end
		end

		if actorMaxxed and actor:NumberValueExists("VW_AttemptPrestige") then
			actor:RemoveNumberValue("VW_AttemptPrestige");
			actor:RemoveWounds(actor.WoundCount);
			actor.Health = actor.MaxHealth;

			actor:SetNumberValue("VW_XP", 0);
			self.experienceHandler:SetVeterancy(actor, 0, actor:GetNumberValue("VW_Prestige") + 1);

			local cont = actor:GetController();

			if cont:IsMouseControlled() or cont:IsKeyboardOnlyControlled() then
				self.namingActor = MOHandle(actor);
				self.namingPlayer = cont.Player;
			end
		end
	end

	tracy.ZoneBeginN("Encounter");
	if self.encounter then
		if not self.encounter.encounterConcluded then
			self.encounter:update(self);
		end

		if self.encounter.encounterConcluded then
			self.encounter = nil;
			self.vessel:restoreSystems();
			self.vessel:stowTurrets();
		end
	end
	tracy.ZoneEnd();

	tracy.ZoneBeginN("Scene Script");
	if self.sceneScript then
		self.sceneScript:update(self);
	end
	tracy.ZoneEnd();

	self.command:Update();

	if self.mission then
		self.bombing:Update();
		self.panels.bombs:Update();
		self.panels.lz:Open();
		self.panels.lz:Update();
	end

	tracy.ZoneBeginN("Mission");
	if self.mission then
		local mission = self.mission;

		if mission.update then
			mission:update(self);
		end

		if mission.objective and mission.stage == self.constants.MissionStages.ACTIVE then
			mission.stage = mission:objective(self) or mission.stage;
		end

		if mission.stage ~= self.constants.MissionStages.ACTIVE then
			if not mission.resultTimer then
				mission.resultTimer = Timer();
				mission.resultTimer:SetSimTimeLimitS(self.constants.MissionResultShowInterval);

				if mission.stage == self.constants.MissionStages.COMPLETED then
					mission.status = "MISSION COMPLETED";
					self.soundHandler:StartMusic(self.constants.MusicTypes.VICTORY);
					self.missionHandler:GiveMissionRewards();
				else
					mission.status = "MISSION FAILED";
					self.soundHandler:StartMusic(self.constants.MusicTypes.DEFEAT);
				end
			end

			if not mission.resultTimer:IsPastSimTimeLimit() then
				self.drawing.showScreenText(mission.status);
			end
		end
	end
	tracy.ZoneEnd();

	tracy.ZoneBeginN("Connection Glitches");
	if self.isOnMission then
		local count = 0;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == Activity.TEAM_1 and not self.units.isAlly(actor) then
				if self.units.isCommonUnit(actor) then
					count = count + 1;

					if not self.areBrainsOnMission and actor:GetNumberValue("VW_Prestige") == 0 and count > self.playerVessel.communication and self.sceneTimer.ElapsedSimTimeS % 4 < 1 then
						local cont = actor:GetController();

						if cont:IsState(Controller.BODY_JUMP) then
							cont:SetState(Controller.BODY_JUMP, false);
							cont:SetState(Controller.BODY_JUMPSTART, false);
							cont:SetState(Controller.BODY_CROUCH, true);
						elseif cont:IsState(Controller.BODY_CROUCH) then
							cont:SetState(Controller.BODY_JUMP, true);
							cont:SetState(Controller.BODY_CROUCH, false);
						end

						if cont:IsState(Controller.MOVE_LEFT) then
							cont:SetState(Controller.MOVE_LEFT, false);
							cont:SetState(Controller.MOVE_RIGHT, true);
						elseif cont:IsState(Controller.MOVE_RIGHT) then
							cont:SetState(Controller.MOVE_RIGHT, false);
							cont:SetState(Controller.MOVE_LEFT, true);
						end

						if cont:IsState(Controller.WEAPON_PICKUP) then
							cont:SetState(Controller.WEAPON_PICKUP, false);
							cont:SetState(Controller.WEAPON_DROP, true);
						elseif cont:IsState(Controller.WEAPON_DROP) then
							cont:SetState(Controller.WEAPON_DROP, false);
							cont:SetState(Controller.WEAPON_PICKUP, true);
						end

						self:AddObjectivePoint("CONNECTION LOST", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWUP);
					end
				end
			end
		end end
	end
	tracy.ZoneEnd();

	trackBrains(self);

	if self.ActivityState ~= Activity.OVER and self.units.countLivingPlayers(self) == 0 then
		self.WinnerTeam = Activity.TEAM_2;
		ActivityMan:EndActivity();

		if self.hardcoreId then
			self.saveSlots.removeHardcore(self);
		end

		self.soundHandler:StartMusic(self.constants.MusicTypes.DEFEAT);
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT do
		if self:GetPlayerBrain(player) then
			self:GetBanner(GUIBanner.RED, player):ClearText();
		end
	end
	
	if self.vessel then
		self.vessel:update(self);

		local isTradeStar = self.locations.isOfKind(self, self.location, "Trade Star");
		local isBlackMarket = self.locations.isOfKind(self, self.location, "Black Market");
		local isShopLocation = isTradeStar or isBlackMarket;

		if isShopLocation then
			if not self.atShop then
				self.atShop = true;
				self.panels.itemShop:Create();
				self.panels.cloneShop:Create();
				self.soundHandler:StartMusic(self.constants.MusicTypes.COMMERCE);
			end

			self.panels.itemShop:Open();
			self.panels.itemShop:Update();
			self.panels.cloneShop:Open();
			self.panels.cloneShop:Update();
		else
			if self.atShop then
				self.atShop = false;
				self.panels.itemShop:Close();
				self.panels.cloneShop:Close();
				self.soundHandler:StartMusic(self.constants.MusicTypes.SHIP_CALM);
			end
		end

		if self.vessel.team == Activity.TEAM_1 and self.destination ~= nil and not self.encounter and not self.vessel.flightDisabled then
			local position = self.playerVessel.position;
			local destination = self.locations.positionOf(self, self.destination);
			local distance = SceneMan:ShortestDistance(position, destination, true).Magnitude;

			if distance <= 0.5 then
				self.location = self.destination;
				self.destination = nil;
				self.playerVessel.position = Vector(destination.X, destination.Y);
			else
				if self.constants.RandomEncountersEnabled then
					local potentialEncounters = {};

					for _, preset in ipairs(self.registry.presets.Encounter) do
						if not preset.isEligible or preset.isEligible(self) == true then
							table.insert(potentialEncounters, preset.id);
						end
					end

					if next(potentialEncounters) and math.random() < self.constants.RandomEncounterProbability then
						local name = potentialEncounters[math.random(#potentialEncounters)];
						local encounter = {};
						encounter.encounterName = name;
						encounter.scriptPath = self.registry.presets.Encounter[name].ScriptPath;
						encounter.encounterConcluded = false;

						self.encounter = setmetatable(encounter, { __index = dofile(encounter.scriptPath) });
						self.encounter:create(self);
					end
				end

				if not self.encounter then
					self.playerVessel.position = position + (destination - position) / distance * (self.playerVessel.speed / self.constants.KmPerPixel);
				end
			end
		end
	end

	if self.damageExperienceTimer:IsPastSimTimeLimit() then
		self.damageExperienceTimer:Reset();

		for actor in MovableMan.Actors do
			if self.units.isCommonUnit(actor) and actor.Team == Activity.TEAM_1 then
				local damage = (actor.PrevHealth - actor.Health) / actor.MaxHealth;
				local gains = damage * math.sqrt(25 + (actor.Vel + actor.PrevVel).Magnitude);

				if gains >= 1 then
					self.experienceHandler:GiveXP(actor, gains);
				end
			end
		end
	end
	
	self.missionHandler:Update();
	
	namingActor = self.namingActor and self.namingActor:actor();
	local namingPlayer = self.namingPlayer;
	if namingActor and namingPlayer then
		local screen = self:ScreenOfPlayer(namingPlayer);
		CameraMan:SetScrollTarget(
			namingActor.AboveHUDPos + namingActor.Vel * rte.PxTravelledPerFrame + Vector(1, 22),
			1,
			screen
		);
		local controlledActor = self:GetControlledActor(namingPlayer);

		if controlledActor then
			local controller = controlledActor:GetController();

			for i = 0, Controller.CONTROLSTATECOUNT - 1 do
				controller:SetState(i, false);
			end
		end

		if not controlledActor or controlledActor.UniqueID ~= namingActor.UniqueID then
			self:SwitchToActor(namingActor, namingPlayer, namingActor.Team);
		else
			if UInputMan:AnyPress() then
				for i = 1, #self.keyString do
					if (i == Key.DELETE) and UInputMan:KeyPressed(i) then
						self.nameString = {};
					elseif (i == Key.BACKSPACE) and UInputMan:KeyPressed(i) then
						self.nameString[#self.nameString] = nil;
					elseif (i == Key.RETURN) and UInputMan:KeyPressed(i) then
						if
							self.nameString == nil
							or #self.nameString == 0
							or self.nameString[#self.nameString] == ""
						then
							namingActor:RemoveStringValue("VW_Name");
						else
							namingActor:SetStringValue("VW_Name", self.nameString[#self.nameString]);
						end

						namingActor:FlashWhite(100);
						self.namingActor = nil;
						self.nameString = {};
					elseif self.keyString[i] and UInputMan:KeyPressed(i) then
						self.nameString[#self.nameString + 1] = (self.nameString[#self.nameString] or "")
							.. (UInputMan.FlagShiftState and string.upper(self.keyString[i]) or self.keyString[i]);
					end
				end
			end
		end

		local nameString = #self.nameString ~= 0 and self.nameString[#self.nameString] or "";
		FrameMan:ClearScreenText(screen);
		FrameMan:SetScreenText("> NAME YOUR UNIT <\n" .. nameString, screen, 0, 1, true);
	else
		self.namingActor = nil;
		self.nameString = {};
	end

	self:YSortObjectivePoints();

	tracy.ZoneBeginN("Per set set up");
	for _, set in pairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if _ == 1 and actor:NumberValueExists("VW_Passable") then
			actor.IgnoresActorHits = actor:GetNumberValue("VW_Passable") == 1;
			actor:RemoveNumberValue("VW_Passable");
		end

		if IsAHuman(actor) or IsACrab(actor) then
			actor.RestThreshold = -1;

			if IsAHuman(actor) then
				if actor:HasScript("VoidWanderers.rte/Actors/Shared/Carry.lua") then
					actor:EnableScript("VoidWanderers.rte/Actors/Shared/Carry.lua");
				else
					actor:AddScript("VoidWanderers.rte/Actors/Shared/Carry.lua");
				end
			end
		end

		if self.units.isCommonUnit(actor) and actor.Team == Activity.TEAM_1 then
			if actor:GetNumberValue("VW_Prestige") ~= 0 then
				if actor:HasScript("Base.rte/Actors/Shared/Scripts/SelfHeal.lua") then
					actor:EnableScript("Base.rte/Actors/Shared/Scripts/SelfHeal.lua");
				else
					actor:AddScript("Base.rte/Actors/Shared/Scripts/SelfHeal.lua");
				end
			end
		end
	end end

	for particle in MovableMan.Particles do
		if IsActor(particle) and not particle:NumberValueExists("VW_Passable") then
			local actor = ToActor(particle);

			if actor:IsDead() then
				actor:SetNumberValue("VW_Passable", actor.IgnoresActorHits and 1 or 0);
				actor.IgnoresActorHits = true;
			end
		end
	end

	for actor in MovableMan.AddedActors do
		if actor.Pos.Y <= 0 then
			local dir = 0;

			for i = 1, 10 do
				local dist = Vector();
				local otherActor = MovableMan:GetClosestActor(actor.Pos, actor.Diameter, dist, actor);

				if otherActor then
					if dir == 0 then
						dir = dist.X < 0 and 1 or -1;
					end

					actor.Pos.X = actor.Pos.X + actor.Radius * dir;
				else
					break;
				end
			end
		end
	end
	tracy.ZoneEnd();
end

function tactics.craftEnteredOrbit(self, orbitedCraft)
	if self.mission and self.mission.craftEnteredOrbit then
		self.mission:craftEnteredOrbit(self, orbitedCraft);
	end

	if orbitedCraft.Team == Activity.TEAM_1 then
		--The engine pays the craft's team for whatever reaches orbit, but the campaign keeps its own gold.
		self:SetTeamFunds(self.economy.getPlayerGold(self), Activity.TEAM_1);

		for screen = 0, Activity.MAXPLAYERCOUNT - 1 do
			FrameMan:ClearScreenText(screen);
		end
	end
end

return tactics;
