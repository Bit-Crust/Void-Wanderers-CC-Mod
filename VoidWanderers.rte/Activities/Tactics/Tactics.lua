local tactics = {};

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
	self.pursuit = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Pursuit.lua");
	self.pursuit:Initialize(self);
	self.naming = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Naming.lua");
	self.naming:Initialize(self);
	self.brains = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Brains.lua");
	self.brains:Initialize(self);
	self.unitDisplay = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/UnitDisplay.lua");
	self.unitDisplay:Initialize(self);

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
				self.vessel:boardArrivals(self);
			end

			self.vessel:boardCrew(self);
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

			local alertIncrement = self.constants.AlertPerDeployment;

			if contract then
				alertIncrement = alertIncrement + self.constants.AlertPerContract;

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

			if not self.locations.isAdrift(self, self.location) then
				self.locationAlert[self.location] = (self.locationAlert[self.location] or 0) + alertIncrement;
			end

			local location = self.registry.presets.Location[self.location];
			local sceneScriptPath = location.SceneScriptPath or self.registry.presets.LocationKind[location.Kind].SceneScriptPath;

			self.mission = setmetatable(mission, { __index = dofile(mission.scriptPath) });
			self.mission:create(self);

			if sceneScriptPath then
				self.sceneScript = setmetatable({ scriptPath = sceneScriptPath }, { __index = dofile(sceneScriptPath) });
				self.sceneScript:create(self);
			end

			self.missionHandler:ScatterCrates();

			if self.fogOfWarEnabled then
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), Activity.TEAM_1);

				if not self.vessel then
					for x = 0, SceneMan.SceneWidth - 1, self.constants.FogOfWarResolution do
						local altitude = Vector(0, 0);
						SceneMan:CastTerrainPenetrationRay(Vector(x, 0), Vector(0, SceneMan.Scene.Height), altitude, 50, 0);

						if altitude.Y > 1 then
							SceneMan:RevealUnseenBox(x - 10, 0, self.constants.FogOfWarResolution + 20, altitude.Y + 10, Activity.TEAM_1);
						end
					end
				end

				for actor in MovableMan.AddedActors do
					if actor.Team == Activity.TEAM_1 and not IsADoor(actor) and actor.CanRevealUnseen then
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

	local seated = self.brains:Start(isNewScene);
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

	self.brains:AssignUnits();
end

function tactics.update(self)
	self:ClearObjectivePoints();

	self.economy.changePlayerGold(self, 0);

	self.unitDisplay:Update();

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

	tracy.ZoneBeginN("Pursuit");
	self.pursuit:Update();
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

	self.brains:Update();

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

	self.experienceHandler:Update();
	self.missionHandler:Update();
	self.naming:Update();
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
