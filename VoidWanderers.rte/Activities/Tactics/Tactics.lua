local tactics = {};

local function givePlayerBrain(self, actor, player, takeControl)
	self:SetPlayerBrain(actor, player);
	self.playerBrains[player + 1] = MOHandle(actor);

	if takeControl then
		self:SwitchToActor(actor, player, self:GetTeamOfPlayer(player));
	end

	self.units.setPlayerBrainSkills(self, actor, player);
	self.units.restoreBrainStateBackup(self, actor, player);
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

--Only a brain that was in this scene can have died in it; one left aboard is not looked for on the ground. One carried off to
--orbit is gone with its craft.
local function trackBrains(self)
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local handle = self.playerBrains[player + 1];

		if self:PlayerActive(player) and self:PlayerHuman(player) and self.gameState["Brain" .. player .. "Dead"] then
			local brain = findRevivedBrain(self, player);

			if brain then
				self.gameState["Brain" .. player .. "Dead"] = nil;
				givePlayerBrain(self, brain, player, true);
			end
		elseif self.units.isPlayerAlive(self, player) and handle then
			local brain = handle();
			local team = self:GetTeamOfPlayer(player);

			if handle.dead or brain and brain:IsDead() then
				self.gameState["Brain" .. player .. "Dead"] = "True";
				self.playerBrains[player + 1] = nil;
				self:SetPlayerBrain(nil, player);
			else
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
	self.freeCam = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/FreeCam.lua");
	self.freeCam:Initialize(self);

	self.panels = {};

	for key, name in pairs({ ship = "Ship", storage = "Storage", clones = "Clones", itemShop = "ItemShop", cloneShop = "CloneShop" }) do
		self.panels[key] = dofile("VoidWanderers.rte/Activities/Tactics/Panels/" .. name .. ".lua");
		self.panels[key]:Initialize(self);
	end

	self.atShop = false;

	self.holdTimer = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.holdTimer[player + 1] = Timer();
	end
	
	self.AllowsUserSaving = not self.gameState["Hardcore"];
	self.BuyMenuEnabled = false;
	self.shopsCreated = false;

	self.damageExperienceTimer = Timer();
	self.damageExperienceTimer:SetSimTimeLimitS(self.constants.DamageExperienceInterval);

	self.teleportEffectTimer = Timer();

	self.sceneTimer = Timer();

	self.playerFaction = self.gameState["PlayerFaction"];
	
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
		local location = self.registry.presets.Location[self.gameState["Location"]];
		local isPlayers = self.gameState["Mode"] == "Vessel";
		local inSpace = isPlayers or location and self.registry.presets.LocationKind[location.Kind].Adrift;
		local set = inSpace and self.sceneAreas.setsWith(self.sceneData, "Garrison", "Base")[1];

		if set then
			local scriptPath = "VoidWanderers.rte/Activities/Tactics/Vessel.lua";
			local vessel = { scriptPath = scriptPath, set = set, team = isPlayers and Activity.TEAM_1 or Activity.TEAM_2 };

			self.vessel = setmetatable(vessel, { __index = dofile(scriptPath) });
			self.vessel:create(self);
		end
	else
		self.vessel = self:loadObject("vesselData");
		self.mission = self:loadObject("missionData");
		self.sceneScript = self:loadObject("sceneScriptData") or self:loadObject(self.legacyCF.renamedSaveKeys.sceneScriptData);
		self.encounter = self:loadObject("encounterData");
		self.reportData = self.saveLoadHandler:ReadSavedStringAsTable("reportData");
	end

	-- Display gold like normal since the buy menu is disabled
	self:SetTeamFunds(self.economy.getPlayerGold(self), Activity.TEAM_1);

	self:SetTeamAISkill(Activity.TEAM_1, tonumber(self.gameState["AISkillPlayer"]) or 50);
	self.Difficulty = tonumber(self.gameState["Difficulty"]) or 50;
	
	local cpuSkill = tonumber(self.gameState["AISkillCPU"]);
	if cpuSkill then
		for team = Activity.TEAM_1 + 1, Activity.MAXTEAMCOUNT - 1 do
			self:SetTeamAISkill(team, cpuSkill);
		end
	end

	if self.gameState["Mode"] == "Vessel" then
		print("VoidWanderers:Tactics:StartActivity:Vessel");

		if self.gameState["Location"] ~= "Station Ypsilon-2" then
			local newLoc = Vector(48, 48):DegRotate(self.gameState["BlackMarketTimer"].ElapsedSimTimeS * 0.01);
			newLoc = Vector(math.floor(newLoc.X), math.floor(newLoc.Y));
			self.registry.presets.Location["Station Ypsilon-2"].Position = newLoc;
		end

		self.soundHandler:StartMusic(self.constants.MusicTypes.SHIP_CALM);

		if tonumber(self.gameState["Onboard#"]) ~= 0 then
			for i = 1, tonumber(self.gameState["Onboard#"]) or self.constants.MaxSavedActors do
				local actor = self:takeFromOffScene(function(object)
					return object.ClassName == "AHuman" or object.ClassName == "ACrab";
				end);

				if actor then
					local x = self.gameState["Onboard" .. i .. "X"];
					local y = self.gameState["Onboard" .. i .. "Y"];

					if x and y then
						actor.Pos = Vector(tonumber(x), tonumber(y));
					else
						actor.Pos = self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
					end

					self:putIntoScene(actor);
				elseif self.gameState["Onboard" .. i .. "Preset"] then
					local limbData = {};

					for _, limbName in ipairs(self.units.limbIDs[self.gameState["Onboard" .. i .. "Class"]]) do
						limbData[limbName] = self.gameState["Onboard" .. i .. limbName];
					end

					local actor = self.spawning.makeActor(self,
						self.gameState["Onboard" .. i .. "Class"],
						self.gameState["Onboard" .. i .. "Preset"],
						self.gameState["Onboard" .. i .. "Module"],
						self.gameState["Onboard" .. i .. "XP"],
						self.gameState["Onboard" .. i .. "Identity"],
						self.gameState["Onboard" .. i .. "Player"],
						self.gameState["Onboard" .. i .. "Prestige"],
						self.gameState["Onboard" .. i .. "Name"],
						limbData
					);

					if actor then
						actor.AIMode = Actor.AIMODE_SENTRY;
						actor:ClearAIWaypoints();
						actor.Team = Activity.TEAM_1;

						for j = 1, self.constants.MaxSavedItemsPerActor do
							if self.gameState["Onboard" .. i .. "Item" .. j .. "Preset"] then
								local itm = self.spawning.makeItem(
									self.gameState["Onboard" .. i .. "Item" .. j .. "Class"],
									self.gameState["Onboard" .. i .. "Item" .. j .. "Preset"],
									self.gameState["Onboard" .. i .. "Item" .. j .. "Module"]
								);
								if itm then
									actor:AddInventoryItem(itm);
								end
							end
						end
						
						local x = self.gameState["Onboard" .. i .. "X"];
						local y = self.gameState["Onboard" .. i .. "Y"];

						if x and y then
							actor.Pos = Vector(tonumber(x), tonumber(y));
						else
							actor.Pos = self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
						end

						if IsAHuman(actor) and ToAHuman(actor).Head == nil then
							actor.DeathSound = nil;
							actor.Status = Actor.DEAD;
						end

						MovableMan:AddActor(actor);
						self.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
					end
				else
					break;
				end
			end

			self.storage.clearOnboard(self);
		end

		if tonumber(self.gameState["Deployed#"]) ~= 0 then
			for i = 1, tonumber(self.gameState["Deployed#"]) or self.constants.MaxSavedActors do
				if self.deployedActors and self.deployedActors[i] then
					local actor = self.deployedActors[i];
					self.deployedActors[i] = nil;

					local x = self.gameState["Deployed" .. i .. "X"];
					local y = self.gameState["Deployed" .. i .. "Y"];

					if x and y then
						actor.Pos = Vector(tonumber(x), tonumber(y));
					else
						actor.Pos = self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
					end

					self:putIntoScene(actor);
				elseif self.gameState["Deployed" .. i .. "Preset"] then
					local limbData = {};

					for _, limbName in ipairs(self.units.limbIDs[self.gameState["Deployed" .. i .. "Class"]]) do
						limbData[limbName] = self.gameState["Deployed" .. i .. limbName];
					end

					local actor = self.spawning.makeActor(self,
						self.gameState["Deployed" .. i .. "Class"],
						self.gameState["Deployed" .. i .. "Preset"],
						self.gameState["Deployed" .. i .. "Module"],
						self.gameState["Deployed" .. i .. "XP"],
						self.gameState["Deployed" .. i .. "Identity"],
						self.gameState["Deployed" .. i .. "Player"],
						self.gameState["Deployed" .. i .. "Prestige"],
						self.gameState["Deployed" .. i .. "Name"],
						limbData
					);

					if actor then
						actor.AIMode = Actor.AIMODE_SENTRY;
						actor:ClearAIWaypoints();

						actor.Team = Activity.TEAM_1;
						for j = 1, self.constants.MaxSavedItemsPerActor do
							if self.gameState["Deployed" .. i .. "Item" .. j .. "Preset"] then
								local itm = self.spawning.makeItem(
									self.gameState["Deployed" .. i .. "Item" .. j .. "Class"],
									self.gameState["Deployed" .. i .. "Item" .. j .. "Preset"],
									self.gameState["Deployed" .. i .. "Item" .. j .. "Module"]
								);
								if itm then
									actor:AddInventoryItem(itm);
								end
							end
						end
						local x = self.gameState["Deployed" .. i .. "X"];
						local y = self.gameState["Deployed" .. i .. "Y"];

						if x and y then
							actor.Pos = Vector(tonumber(x), tonumber(y));
						else
							actor.Pos = self.spawning.findFreePoint(self.vessel.beamArea, self.constants.UnitClearance);
						end

						if IsAHuman(actor) and ToAHuman(actor).Head == nil then
							actor.DeathSound = nil;
							actor.Status = Actor.DEAD;
						end

						if IsActor(actor) then
							MovableMan:AddActor(actor);
							self.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
						end
					end
				else
					break;
				end
			end

			self.storage.clearDeployed(self);
		end

		self.panels.ship:Create();
		self.panels.storage:Create();
		self.panels.clones:Create();

		self.turrets = self.storage.getTurretsArray(self);

		local location = self.registry.presets.Location[self.gameState["Location"]];

		if isNewScene and location and not location.Planet then
			self.gameState["Location"] = nil;
		end
	end

	if self.gameState["Mode"] == "Mission" then
		print("VoidWanderers:Tactics:StartActivity:Mission");
		self.soundHandler:StartMusic(self.constants.MusicTypes.MISSION_CALM);

		self.pts = self.missionPoints.readPtsData(self, self.sceneData);

		local contract = self.missionBoard.contractAt(self, self.gameState["Location"]);
		local missionPreset = nil;

		if isNewScene then
			local uncontracted = self.locations.uncontractedMissions(self, self.registry.presets.Location[self.gameState["Location"]]);
			missionPreset = self.registry.presets.Mission[contract and self.gameState["Mission" .. contract .. "Type"] or uncontracted[math.random(#uncontracted)]];
		end

		local deploymentRequirement = missionPreset and self.missionPoints.requirementOf(missionPreset, "Deployment");
		self.missionDeploySet = self.mission and self.mission.deploySet or self.missionPoints.getRandomMissionPointsSet(self.pts, "Deployment", deploymentRequirement and deploymentRequirement.PointTypes);

		self.landingZone = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/LandingZone.lua");
		self.landingZone:Initialize(self);
		self.bombing = dofile("VoidWanderers.rte/Activities/Tactics/Handlers/Bombing.lua");
		self.bombing:Initialize(self);

		if tonumber(self.gameState["Deployed#"]) ~= 0 then
			self.gameState["MissionDeployedTroops"] = 0;

			for i = 1, tonumber(self.gameState["Deployed#"]) or self.constants.MaxSavedActors do
				if self.deployedActors and self.deployedActors[i] then
					local actor = self.deployedActors[i];
					self.deployedActors[i] = nil;

					local x = self.gameState["Deployed" .. i .. "X"];
					local y = self.gameState["Deployed" .. i .. "Y"];

					if x and y then
						actor.Pos = Vector(tonumber(x), tonumber(y));
					else
						actor.Pos = self.landingZone:FindUnitPoint();
					end

					self:putIntoScene(actor);
					self.gameState["MissionDeployedTroops"] = tonumber(self.gameState["MissionDeployedTroops"]) + 1;
				elseif self.gameState["Deployed" .. i .. "Preset"] then
					local limbData = {};

					for _, limbName in ipairs(self.units.limbIDs[self.gameState["Deployed" .. i .. "Class"]]) do
						limbData[limbName] = self.gameState["Deployed" .. i .. limbName];
					end

					local actor = self.spawning.makeActor(self,
						self.gameState["Deployed" .. i .. "Class"],
						self.gameState["Deployed" .. i .. "Preset"],
						self.gameState["Deployed" .. i .. "Module"],
						self.gameState["Deployed" .. i .. "XP"],
						self.gameState["Deployed" .. i .. "Identity"],
						self.gameState["Deployed" .. i .. "Player"],
						self.gameState["Deployed" .. i .. "Prestige"],
						self.gameState["Deployed" .. i .. "Name"],
						limbData
					);

					if actor then
						actor.AIMode = Actor.AIMODE_SENTRY;
						actor:ClearAIWaypoints();
						actor.Team = Activity.TEAM_1;

						for j = 1, self.constants.MaxSavedItemsPerActor do
							if self.gameState["Deployed" .. i .. "Item" .. j .. "Preset"] then
								local itm = self.spawning.makeItem(
									self.gameState["Deployed" .. i .. "Item" .. j .. "Class"],
									self.gameState["Deployed" .. i .. "Item" .. j .. "Preset"],
									self.gameState["Deployed" .. i .. "Item" .. j .. "Module"]
								);

								if itm then
									actor:AddInventoryItem(itm);
								end
							end
						end

						local x = self.gameState["Deployed" .. i .. "X"];
						local y = self.gameState["Deployed" .. i .. "Y"];

						if x and y then
							actor.Pos = Vector(tonumber(x), tonumber(y));
						else
							actor.Pos = self.landingZone:FindUnitPoint();
						end

						if IsAHuman(actor) and ToAHuman(actor).Head == nil then
							actor.DeathSound = nil;
							actor.Status = Actor.DEAD;
						end

						MovableMan:AddActor(actor);
						self.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
					end

					self.gameState["MissionDeployedTroops"] = tonumber(self.gameState["MissionDeployedTroops"]) + 1;
				else
					break;
				end
			end

			self.storage.clearDeployed(self);
		end

		if isNewScene then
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
			mission.difficulty = self.locations.difficultyAt(self, self.gameState["Location"]);
			mission.reputationReward = 0;
			mission.goldReward = 0;

			mission.scriptPath = missionPreset.ScriptPath;
			mission.pointSets = {};

			for _, requirement in ipairs(missionPreset.Requirements) do
				local kind = requirement.PointSetKind;
				mission.pointSets[kind] = kind == "Deployment" and self.missionDeploySet or self.missionPoints.getRandomMissionPointsSet(self.pts, kind, requirement.PointTypes);
			end

			local securityIncrement = self.constants.SecurityIncrementPerDeployment;

			if contract then
				securityIncrement = securityIncrement + self.constants.SecurityIncrementPerMission;

				mission.difficulty = self.missionBoard.getFullMissionDifficulty(self, self.gameState["Location"], contract);
				mission.goldReward = self.missionBoard.calculateReward(self, missionPreset.GoldRewardPerDifficulty, mission.difficulty);
				mission.reputationReward = self.missionBoard.calculateReward(self, missionPreset.ReputationRewardPerDifficulty, mission.difficulty);

				mission.missionContractor = tonumber(self.gameState["Mission" .. contract .. "SourcePlayer"]);
				local contractorFaction = self.factions.getPlayerFaction(self, mission.missionContractor);
				local contractorTech = self.factions.getTechLevelFromDifficulty(self, contractorFaction, mission.difficulty);
				self.spawning.createAIUnitPresets(self, mission.missionContractor, contractorTech);

				mission.missionTarget = tonumber(self.gameState["Mission" .. contract .. "TargetPlayer"]);
				local targetFaction = self.factions.getPlayerFaction(self, mission.missionTarget);
				local targetTech = self.factions.getTechLevelFromDifficulty(self, targetFaction, mission.difficulty);
				self.spawning.createAIUnitPresets(self, mission.missionTarget, targetTech);
			end

			local isLocationSecurityTracking = self.registry.presets.Location[self.gameState["Location"]].Security ~= nil;
			local security = self.locations.getLocationSecurity(self, self.gameState["Location"]);
			
			if isLocationSecurityTracking then
				self.locations.setLocationSecurity(self, self.gameState["Location"], security + securityIncrement);
			end

			local location = self.registry.presets.Location[self.gameState["Location"]];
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

			if self:GetFogOfWarEnabled() then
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

	self.playerBrains = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self.gameState["Brain" .. player .. "Dead"] then
			--A loaded game forgets who had a brain, and the engine gives actors to whoever never did.
			self:SetPlayerBrain(nil, player);
			self:SetPlayerHadBrain(player, true);
		elseif self.units.isPlayerAlive(self, player) then
			if self.vessel and self.gameState["Brain" .. player .. "Unmade"] then
				self.gameState["Brain" .. player .. "Unmade"] = nil;

				local brain = self.spawning.makeBrain(self, self.gameState["PlayerFaction"], false);
				local commanderPoints = self.sceneAreas.centers(self.sceneData, self.sceneAreas.pointAreaName("Garrison", self.vessel.set, "Commander"));
				brain.Pos = commanderPoints[player % #commanderPoints + 1] + Vector(0, 20);
				brain.Team = Activity.TEAM_1;
				brain.AIMode = Actor.AIMODE_SENTRY;
				brain:SetNumberValue("VW_BrainOfPlayer", player + 1);

				for i = 1, self.constants.MaxSavedItemsPerActor do
					local prefix = "Brain" .. player .. "Item" .. i;

					if self.gameState[prefix .. "Preset"] then
						local item = self.spawning.makeItem(self.gameState[prefix .. "Class"], self.gameState[prefix .. "Preset"], self.gameState[prefix .. "Module"]);

						if item then
							brain:AddInventoryItem(item);
						end

						self.gameState[prefix .. "Class"] = nil;
						self.gameState[prefix .. "Preset"] = nil;
						self.gameState[prefix .. "Module"] = nil;
					end
				end

				MovableMan:AddActor(brain);
			end

			--The engine denies units to whoever had a brain and has none, so one whose brain is not in this scene never had any.
			self:SetPlayerBrain(nil, player);
			self:SetPlayerHadBrain(player, false);

			for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Particles, MovableMan.AddedParticles } do for object in set do
				if IsActor(object) and object:GetNumberValue("VW_BrainOfPlayer") - 1 == player then
					local actor = ToActor(object);
					givePlayerBrain(self, actor, player, isNewScene and not actor:IsDead());
				end
			end end
		end
	end

	if not isNewScene then
		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			-- Game forgets many important things, have to reaffirm
			self.units.setBrain(actor, self.units.isBrain(actor));
			self.units.setAlly(actor, self.units.isAlly(actor));
		end end

		local previouslyControlledActors = self.saveLoadHandler:ReadSavedStringAsTable("controlledActors");

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local actor = previouslyControlledActors[player + 1];

			if type(actor) == "userdata" and IsActor(actor) then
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

	self.freeCam:AssignUnits();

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

	--A controlled actor opens its pie menu and inventory carousel from its own controller's input, before its scripts could stop it.
	--Disabling that controller before MovableMan updates it keeps panels from either; the engine re-enables it at will, so this is every frame.
	--Disabled for now: in actor select mode the panel is still the controlled actor, and the disabled controller makes noise.
	--for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
	--	local actor = self:GetControlledActor(player);
	--
	--	if actor and actor:IsInGroup("Control Panels") then
	--		actor:GetController().Disabled = true;
	--	end
	--end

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
					self.gameState["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. module] = 1;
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
			self.vessel:stowTurrets(self);
		end
	end
	tracy.ZoneEnd();

	tracy.ZoneBeginN("Scene Script");
	if self.sceneScript then
		self.sceneScript:update(self);
	end
	tracy.ZoneEnd();

	if self.mission then
		self.bombing:Update();
	end

	self.command:Update();
	self.freeCam:Update();

	tracy.ZoneBeginN("Mission");
	if self.mission then
		local mission = self.mission;
		mission:update(self);

		if mission.missionContractor and mission.stage ~= self.constants.MissionStages.ACTIVE then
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
	if self.gameState["Mode"] ~= "Vessel" then
		local count = 0;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == Activity.TEAM_1 and not self.units.isAlly(actor) then
				if self.units.isCommonUnit(actor) then
					count = count + 1;

					if self.gameState["BrainsOnMission"] ~= "True" and actor:GetNumberValue("VW_Prestige") == 0 and count > tonumber(self.gameState["PlayerVesselCommunication"]) and self.sceneTimer.ElapsedSimTimeS % 4 < 1 then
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

		if self.gameState["Hardcore"] then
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

		local isTradeStar = self.locations.isOfKind(self, self.gameState["Location"], "Trade Star");
		local isBlackMarket = self.locations.isOfKind(self, self.gameState["Location"], "Black Market");
		local isShopLocation = isTradeStar or isBlackMarket;

		if isShopLocation then
			if not self.atShop then
				self.atShop = true;
				self.panels.itemShop:Create();
				self.panels.cloneShop:Create();
				self.soundHandler:StartMusic(self.constants.MusicTypes.COMMERCE);
			end

			self.panels.itemShop:Update();
			self.panels.cloneShop:Update();
		else
			if self.atShop then
				self.atShop = false;
				self.panels.itemShop:Destroy();
				self.panels.cloneShop:Destroy();
				self.soundHandler:StartMusic(self.constants.MusicTypes.SHIP_CALM);
			end
		end

		if self.vessel.team == Activity.TEAM_1 and self.gameState["Destination"] ~= nil and not self.encounter and not self.vessel.flightDisabled then
			local flightSpeed = tonumber(self.gameState["PlayerVesselSpeed"]);
			local dx = tonumber(self.gameState["DestX"]);
			local dy = tonumber(self.gameState["DestY"]);

			local sx = tonumber(self.gameState["ShipX"]);
			local sy = tonumber(self.gameState["ShipY"]);

			local i = SceneMan:ShortestDistance(Vector(sx, sy), Vector(dx, dy), true).Magnitude;
			self.gameState["Distance"] = i;

			if i <= 0.5 then
				self.gameState["Location"] = self.gameState["Destination"];
				self.gameState["Destination"] = nil;

				local location = self.registry.presets.Location[self.gameState["Location"]];
				local locpos = location and location.Position or Vector();

				self.gameState["ShipX"] = locpos.X;
				self.gameState["ShipY"] = locpos.Y;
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
					self.gameState["ShipX"] = sx + (dx - sx) / i * (flightSpeed / self.constants.KmPerPixel);
					self.gameState["ShipY"] = sy + (dy - sy) / i * (flightSpeed / self.constants.KmPerPixel);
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
