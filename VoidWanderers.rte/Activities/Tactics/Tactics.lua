local tactics = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
--Held devices are dropped during the first DYING update, which may not have happened yet.
local function setCorpsePartsHittable(part, hittable)
	if part:IsHeldDevice() then
		return;
	end

	if hittable then
		if part:NumberValueExists("VW_Unhittable") then
			part:RemoveNumberValue("VW_Unhittable");
			part.GetsHitByMOs = true;
		end
	elseif part.GetsHitByMOs then
		part.GetsHitByMOs = false;
		part:SetNumberValue("VW_Unhittable", 1);
	end

	for attachable in part.Attachables do
		setCorpsePartsHittable(attachable, hittable);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
local function drawIcon(self, preset, pos)
	if preset then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			PrimitiveMan:DrawBitmapPrimitive(self:ScreenOfPlayer(player), pos, self.Icon, 0, preset);
		end
	end
end
-----------------------------------------------------------------------
-- Start
-----------------------------------------------------------------------
function tactics.start(self, isNewGame)
	print("VoidWanderers:Tactics:start");

	isNewGame = (isNewGame == nil) and true or isNewGame;
	
	self.selection = dofile("VoidWanderers.rte/Activities/Tactics/Selection.lua");
	self.missionPoints = dofile("VoidWanderers.rte/Activities/Tactics/MissionPoints.lua");

	self.missionHandler = dofile("VoidWanderers.rte/Activities/Tactics/MissionHandler.lua");
	self.missionHandler:Initialize(self);
	self.experienceHandler = dofile("VoidWanderers.rte/Activities/Tactics/ExperienceHandler.lua");
	self.experienceHandler:Initialize(self);
	self.vesselHandler = dofile("VoidWanderers.rte/Activities/Tactics/VesselHandler.lua");
	self.vesselHandler:Initialize(self);
	self.soundHandler = dofile("VoidWanderers.rte/Activities/Tactics/SoundHandler.lua");
	self.soundHandler:Initialize(self);

	self.panels = {};

	for key, name in pairs({ ship = "Ship", storage = "Storage", clones = "Clones", beam = "Beam", turrets = "Turrets", itemShop = "ItemShop", cloneShop = "CloneShop", lz = "LZ", bombs = "Bombs", brain = "Brain" }) do
		self.panels[key] = dofile("VoidWanderers.rte/Activities/Tactics/Panels/Panel_" .. name .. ".lua");
		self.panels[key]:Initialize(self);
	end

	self.vesselData = {};
	self.pinnedCorpses = {};
	self.mission = nil;
	self.ambience = nil;
	self.encounter = nil;

	self.playersWithBrains = {};
	self.HoldTimer = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		self.playersWithBrains[player + 1] = false;
		
		self.HoldTimer[player + 1] = Timer();
		self.HoldTimer[player + 1]:Reset();
	end
	
	self.AllowsUserSaving = true;
	self.BuyMenuEnabled = false;
	self.ShopsCreated = false;

	self.TickTimer = Timer();
	self.TickTimer:Reset();
	self.TickInterval = self.constants.TickInterval;

	self.TeleportEffectTimer = Timer();
	self.TeleportEffectTimer:Reset();

	self.SceneTimer = Timer();
	self.SceneTimer:Reset();

	self.PlayerFaction = self.GS["PlayerFaction"];
	
	-- Load generic level data
	self.SceneConfig = self.dataFiles.readDataFile("Mods/VoidWanderers.rte/Scenes/Data/" .. SceneMan.Scene.PresetName .. ".dat");
	local vesselArea = SceneMan.Scene:GetArea("Vessel");
	
	if vesselArea then
		if not isNewGame then
			self.vesselData = self.saveLoadHandler:ReadSavedStringAsTable("vesselData");

			for i, tag in pairs(self.vesselData.engines) do
				self.vesselData.engines[i] = MOHandle(tag);
			end
		else
			self.vesselData = {};
			self.vesselData["initialized"] = true;
			self.vesselData["team"] = self.GS["Mode"] == "Vessel" and 0 or 1;
			self.vesselData["artificialGravity"] = Vector(0, rte.PxTravelledPerFrame / (1 + SceneMan.Scene.GlobalAcc.Y));
			self.vesselData["ship"] = vesselArea;
			self.vesselData["spaceDeck"] = SceneMan.Scene:GetArea("Vessel Spacedeck") or Area("Vessel Spacedeck");
			self.vesselData["throttle"] = self.vesselData["team"] == 0 and 1 or 0;
			self.vesselData["lifeSupportEnabled"] = true;
			self.vesselData["beamEnabled"] = true;
			self.vesselData["itemStorageEnabled"] = true;
			self.vesselData["cloneStorageEnabled"] = true;
			self.vesselData["bridgeEnabled"] = true;
			self.vesselData["flightDisabled"] = false;
			self.vesselData["flightAimless"] = false;

			self.vesselData["dialogDefaultTimer"] = Timer();

			-- Create emitters
			self.vesselData["engines"] = {};
			for i = 1, 10 do
				local x, y;

				x = tonumber(self.SceneConfig["Engine" .. i .. "X"]);
				y = tonumber(self.SceneConfig["Engine" .. i .. "Y"]);

				if x and y then
					local em = CreateAEmitter("Vessel Main Thruster");

					if em then
						em.Pos = Vector(x, y);
						MovableMan:AddParticle(em);
						self.vesselData["engines"][i] = MOHandle(em);
						em:EnableEmission(not self.vesselData["flightDisabled"]);
						em.Throttle = self.vesselData["throttle"];
					else
						break;
					end
				else
					break;
				end
			end
		end
	end

	self.vesselData["spaceDeck"] = SceneMan.Scene:GetArea("Vessel Spacedeck") or Area("Vessel Spacedeck");

	-- Load pre-spawned enemy locations. These locations also used during assaults to place teleported units
	self.EnemySpawn = {};

	for i = 1, 32 do
		local x, y;
		x = tonumber(self.SceneConfig["EnemySpawn" .. i .. "X"]);
		y = tonumber(self.SceneConfig["EnemySpawn" .. i .. "Y"]);

		if x and y then
			self.EnemySpawn[i] = Vector(x, y);
		else
			break;
		end
	end
	
	-- Display gold like normal since the buy menu is disabled
	self:SetTeamFunds(self.economy.getPlayerGold(self), self.constants.PlayerTeam);
	--self.FogOfWarEnabled = self.GS["FogOfWar"] == "True";

	self:SetTeamAISkill(self.constants.PlayerTeam, tonumber(self.GS["AISkillPlayer"]) or 50);
	self.Difficulty = tonumber(self.GS["Difficulty"]) or 50;
	
	local cpuSkill = tonumber(self.GS["AISkillCPU"]);
	if cpuSkill then
		for team = Activity.TEAM_1 + 1, Activity.MAXTEAMCOUNT - 1 do
			self:SetTeamAISkill(team, cpuSkill);
		end
	end

	-- Read brain location data
	if self.GS["Mode"] == "Vessel" then
		print("VoidWanderers:Tactics:StartActivity:Vessel");

		--self.dialog = {message="This is a test, heed my warning!This is a test, heed my warning!This is a test, heed my warning!", options={"This is option 1.This is option 1.This is option 1.This is option 1.This is option 1." , "This is OPTIONS"}}

		if self.GS["Location"] ~= "Station Ypsilon-2" then
			local newLoc = Vector(48, 48):DegRotate(tonumber(self.GS["Time"]) * 0.01);
			newLoc = Vector(math.floor(newLoc.X), math.floor(newLoc.Y));
			self.registry.LocationPos["Station Ypsilon-2"] = newLoc;
		end

		self.soundHandler:StartMusic(self.constants.MusicTypes.SHIP_CALM);

		self.BrainPos = {};
		for i = 1, 4 do
			local x = tonumber(self.SceneConfig["BrainSpawn" .. i .. "X"]);
			local y = tonumber(self.SceneConfig["BrainSpawn" .. i .. "Y"]);
			self.BrainPos[i] = Vector(x, y);
		end

		self.AwayTeamPos = {};
		for i = 1, 16 do
			local x, y;

			x = tonumber(self.SceneConfig["AwayTeamSpawn" .. i .. "X"]);
			y = tonumber(self.SceneConfig["AwayTeamSpawn" .. i .. "Y"]);

			if x and y then
				self.AwayTeamPos[i] = Vector(x, y);
			else
				break;
			end
		end

		local dest = 1;

		-- Spawn previously saved actors
		if tonumber(self.GS["Onboard#"]) ~= 0 then
			for i = 1, tonumber(self.GS["Onboard#"]) or self.constants.MaxSavedActors do
				local actor = self:takeFromOffScene(function(object)
					return object.ClassName == "AHuman" or object.ClassName == "ACrab";
				end);

				if actor then
					local x = self.GS["Onboard" .. i .. "X"];
					local y = self.GS["Onboard" .. i .. "Y"];

					if x and y then
						actor.Pos = Vector(tonumber(x), tonumber(y));
					else
						actor.Pos = self.AwayTeamPos[dest];
						dest = dest + 1;

						if dest > #self.AwayTeamPos then
							dest = 1;
						end
					end

					self:putIntoScene(actor);
				elseif self.GS["Onboard" .. i .. "Preset"] then
					local limbData = {};

					for _, limbName in ipairs(self.units.limbIDs[self.GS["Onboard" .. i .. "Class"]]) do
						limbData[limbName] = self.GS["Onboard" .. i .. limbName];
					end

					local actor = self.spawning.makeActor(self,
						self.GS["Onboard" .. i .. "Class"],
						self.GS["Onboard" .. i .. "Preset"],
						self.GS["Onboard" .. i .. "Module"],
						self.GS["Onboard" .. i .. "XP"],
						self.GS["Onboard" .. i .. "Identity"],
						self.GS["Onboard" .. i .. "Player"],
						self.GS["Onboard" .. i .. "Prestige"],
						self.GS["Onboard" .. i .. "Name"],
						limbData
					);

					if actor then
						actor.AIMode = Actor.AIMODE_SENTRY;
						actor:ClearAIWaypoints();
						actor.Team = self.constants.PlayerTeam;

						for j = 1, self.constants.MaxSavedItemsPerActor do
							if self.GS["Onboard" .. i .. "Item" .. j .. "Preset"] then
								local itm = self.spawning.makeItem(
									self.GS["Onboard" .. i .. "Item" .. j .. "Class"],
									self.GS["Onboard" .. i .. "Item" .. j .. "Preset"],
									self.GS["Onboard" .. i .. "Item" .. j .. "Module"]
								);
								if itm then
									actor:AddInventoryItem(itm);
								end
							end
						end
						
						local x = self.GS["Onboard" .. i .. "X"];
						local y = self.GS["Onboard" .. i .. "Y"];

						if x and y then
							actor.Pos = Vector(tonumber(x), tonumber(y));
						else
							actor.Pos = self.AwayTeamPos[dest];
							dest = dest + 1;

							if dest > #self.AwayTeamPos then
								dest = 1;
							end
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

		-- Spawn previously deployed actors
		if tonumber(self.GS["Deployed#"]) ~= 0 then
			for i = 1, tonumber(self.GS["Deployed#"]) or self.constants.MaxSavedActors do
				if self.deployedActors and self.deployedActors[i] then
					local actor = self.deployedActors[i];
					self.deployedActors[i] = nil;

					local x = self.GS["Deployed" .. i .. "X"];
					local y = self.GS["Deployed" .. i .. "Y"];

					if x and y then
						actor.Pos = Vector(tonumber(x), tonumber(y));
					else
						actor.Pos = self.AwayTeamPos[dest];
						dest = dest + 1;

						if dest > #self.AwayTeamPos then
							dest = 1;
						end
					end

					self:putIntoScene(actor);
				elseif self.GS["Deployed" .. i .. "Preset"] then
					local limbData = {};

					for _, limbName in ipairs(self.units.limbIDs[self.GS["Deployed" .. i .. "Class"]]) do
						limbData[limbName] = self.GS["Deployed" .. i .. limbName];
					end

					local actor = self.spawning.makeActor(self,
						self.GS["Deployed" .. i .. "Class"],
						self.GS["Deployed" .. i .. "Preset"],
						self.GS["Deployed" .. i .. "Module"],
						self.GS["Deployed" .. i .. "XP"],
						self.GS["Deployed" .. i .. "Identity"],
						self.GS["Deployed" .. i .. "Player"],
						self.GS["Deployed" .. i .. "Prestige"],
						self.GS["Deployed" .. i .. "Name"],
						limbData
					);

					if actor then
						actor.AIMode = Actor.AIMODE_SENTRY;
						actor:ClearAIWaypoints();

						actor.Team = self.constants.PlayerTeam;
						for j = 1, self.constants.MaxSavedItemsPerActor do
							if self.GS["Deployed" .. i .. "Item" .. j .. "Preset"] then
								local itm = self.spawning.makeItem(
									self.GS["Deployed" .. i .. "Item" .. j .. "Class"],
									self.GS["Deployed" .. i .. "Item" .. j .. "Preset"],
									self.GS["Deployed" .. i .. "Item" .. j .. "Module"]
								);
								if itm then
									actor:AddInventoryItem(itm);
								end
							end
						end
						local x = self.GS["Deployed" .. i .. "X"];
						local y = self.GS["Deployed" .. i .. "Y"];

						if x and y then
							actor.Pos = Vector(tonumber(x), tonumber(y));
						else
							actor.Pos = self.AwayTeamPos[dest];
							dest = dest + 1;

							if dest > #self.AwayTeamPos then
								dest = 1;
							end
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
		self.panels.beam:Create();
		self.panels.turrets:Create();

		-- If we're on temp-location then cancel this location
		if isNewGame and self.locations.isLocationHasAttribute(self, self.GS["Location"], self.constants.LocationAttributeTypes.TEMPLOCATION) then
			self.GS["Location"] = nil;
		end
	end

	if not isNewGame then
		self.reportData = self.saveLoadHandler:ReadSavedStringAsTable("reportData");
	else
		self.reportData = {};
	end
	
	if self.GS["Mode"] == "Mission" then
		print("VoidWanderers:Tactics:StartActivity:Mission");
		self.soundHandler:StartMusic(self.constants.MusicTypes.MISSION_CALM);

		self.Pts = self.missionPoints.readPtsData(self, self.GS["Location"], self.SceneConfig);

		if not isNewGame then
			self.mission = self:loadObject("missionData");
		end

		self.MissionDeploySet = self.mission and self.mission.deploySet or self.missionPoints.getRandomMissionPointsSet(self.Pts, "Deploy");

		-- Init LZs
		self.panels.lz:Create();

		-- Spawn player troops
		local dest = 1;
		local dsts = self.missionPoints.getPointsArray(self.Pts, "Deploy", self.MissionDeploySet, "PlayerUnit");

		if tonumber(self.GS["Deployed#"]) ~= 0 then
			self.GS["MissionDeployedTroops"] = 1;

			for i = 1, tonumber(self.GS["Deployed#"]) or self.constants.MaxSavedActors do
				if self.deployedActors and self.deployedActors[i] then
					local actor = self.deployedActors[i];
					self.deployedActors[i] = nil;

					local x = self.GS["Deployed" .. i .. "X"];
					local y = self.GS["Deployed" .. i .. "Y"];

					if x and y then
						actor.Pos = Vector(tonumber(x), tonumber(y));
					else
						actor.Pos = dsts[dest];
						dest = dest + 1;

						if dest > #dsts then
							dest = 1;
						end
					end

					self:putIntoScene(actor);
					self.GS["MissionDeployedTroops"] = tonumber(self.GS["MissionDeployedTroops"]) + 1;
				elseif self.GS["Deployed" .. i .. "Preset"] then
					local limbData = {};

					for _, limbName in ipairs(self.units.limbIDs[self.GS["Deployed" .. i .. "Class"]]) do
						limbData[limbName] = self.GS["Deployed" .. i .. limbName];
					end

					local actor = self.spawning.makeActor(self,
						self.GS["Deployed" .. i .. "Class"],
						self.GS["Deployed" .. i .. "Preset"],
						self.GS["Deployed" .. i .. "Module"],
						self.GS["Deployed" .. i .. "XP"],
						self.GS["Deployed" .. i .. "Identity"],
						self.GS["Deployed" .. i .. "Player"],
						self.GS["Deployed" .. i .. "Prestige"],
						self.GS["Deployed" .. i .. "Name"],
						limbData
					);

					if actor then
						actor.AIMode = Actor.AIMODE_SENTRY;
						actor:ClearAIWaypoints();
						actor.Team = self.constants.PlayerTeam;

						for j = 1, self.constants.MaxSavedItemsPerActor do
							if self.GS["Deployed" .. i .. "Item" .. j .. "Preset"] then
								local itm = self.spawning.makeItem(
									self.GS["Deployed" .. i .. "Item" .. j .. "Class"],
									self.GS["Deployed" .. i .. "Item" .. j .. "Preset"],
									self.GS["Deployed" .. i .. "Item" .. j .. "Module"]
								);

								if itm then
									actor:AddInventoryItem(itm);
								end
							end
						end

						local x = self.GS["Deployed" .. i .. "X"];
						local y = self.GS["Deployed" .. i .. "Y"];

						if x and y then
							actor.Pos = Vector(tonumber(x), tonumber(y));
						else
							actor.Pos = dsts[dest];
							dest = dest + 1;

							if dest > #dsts then
								dest = 1;
							end
						end

						if IsAHuman(actor) and ToAHuman(actor).Head == nil then
							actor.DeathSound = nil;
							actor.Status = Actor.DEAD;
						end

						MovableMan:AddActor(actor);
						self.missionHandler:AddPreEquippedItemsToRemovalQueue(actor);
					end

					self.GS["MissionDeployedTroops"] = tonumber(self.GS["MissionDeployedTroops"]) + 1;
				else
					break;
				end
			end

			self.storage.clearDeployed(self);
		end

		if isNewGame then
			for actor in MovableMan.Actors do
				if actor.ClassName == "ADoor" then
					actor.Team = Activity.TEAM_2;
				end
			end
		end

		-- Load ambience and mission data if possible
		if not isNewGame then
			self.ambience = self:loadObject("ambientData");
		else
			-- Generic mission data, some may be overwritten
			local mission = {};
			mission.deploySet = self.MissionDeploySet;
			mission.endMusicPlayed = false;
			mission.missionStartTime = tonumber(self.GS["Time"]);
			mission.stage = self.constants.MissionStages.ACTIVE;
			mission.advanceMissions = true;
			mission.missionStatus = "";
			mission.difficulty = self.missionBoard.normalizeDifficulty(self, self.locations.getLocationSecurity(self, self.GS["Location"]) / 10);
			mission.reputationReward = 0;
			mission.goldReward = 0;

			-- Find available mission
			for index = 1, self.constants.MaxMissions do
				if self.GS["Location"] == self.GS["Mission" .. index .. "Location"] then
					local missionType = self.GS["Mission" .. index .. "Type"];

					mission.difficulty = self.missionBoard.getFullMissionDifficulty(self, self.GS["Location"], index);
					mission.scriptPath = self.registry.MissionScript[missionType];

					local goldBase = self.registry.MissionGoldRewardPerDifficulty[missionType];
					mission.goldReward = self.missionBoard.calculateReward(self, goldBase, mission.difficulty);
					local reputationBase = self.registry.MissionReputationRewardPerDifficulty[missionType];
					mission.reputationReward = self.missionBoard.calculateReward(self, reputationBase, mission.difficulty);

					mission.missionContractor = tonumber(self.GS["Mission" .. index .. "SourcePlayer"]);
					local contractorFaction = self.factions.getPlayerFaction(self, mission.missionContractor);
					local contractorTech = self.factions.getTechLevelFromDifficulty(self, contractorFaction, mission.difficulty);
					self.spawning.createAIUnitPresets(self, mission.missionContractor, contractorTech);

					mission.missionTarget = tonumber(self.GS["Mission" .. index .. "TargetPlayer"]);
					local targetFaction = self.factions.getPlayerFaction(self, mission.missionTarget);
					local targetTech = self.factions.getTechLevelFromDifficulty(self, targetFaction, mission.difficulty);
					self.spawning.createAIUnitPresets(self, mission.missionTarget, targetTech);

					break;
				end
			end

			-- Increase location security every time deployment happens
			self.locations.setLocationSecurity(self, self.GS["Location"], self.locations.getLocationSecurity(self, self.GS["Location"]) + self.constants.SecurityIncrementPerDeployment);

			-- Backup mission script
			if mission.scriptPath == nil then
				local defaultScripts = self.registry.LocationScript[self.GS["Location"]];

				if defaultScripts then
					mission.scriptPath = defaultScripts[math.random(#defaultScripts)];
				else
					mission.scriptPath = "VoidWanderers.rte/Activities/Tactics/Missions/Generic.lua";
				end
			end

			-- Generic ambient bits, I don't think they're ever used
			local ambience = {};
			ambience.scriptPath = self.registry.LocationAmbientScript[self.GS["Location"]] or "VoidWanderers.rte/Activities/Tactics/Ambience/Generic.lua";

			self.mission = setmetatable(mission, { __index = dofile(mission.scriptPath) });
			self.ambience = setmetatable(ambience, { __index = dofile(ambience.scriptPath) });
			self.mission:create(self);
			self.ambience:create(self);
		end

		if isNewGame then
			-- Spawn crates
			local crts = self.missionPoints.getPointsArray(self.Pts, "Deploy", self.MissionDeploySet, "Crates");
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

			-- Set unseen
			if self:GetFogOfWarEnabled() then
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), self.constants.CPUTeam);
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), self.constants.PlayerTeam);

				if not self.vesselData["initialized"] then
					-- Reveal outside areas for everyone.
					for x = 0, SceneMan.SceneWidth - 1, self.constants.FogOfWarResolution do
						local altitude = Vector(0, 0);
						SceneMan:CastTerrainPenetrationRay(Vector(x, 0), Vector(0, SceneMan.Scene.Height), altitude, 50, 0);

						if altitude.Y > 1 then
							SceneMan:RevealUnseenBox(x - 10, 0, self.constants.FogOfWarResolution + 20, altitude.Y + 10, self.constants.CPUTeam);
							SceneMan:RevealUnseenBox(x - 10, 0, self.constants.FogOfWarResolution + 20, altitude.Y + 10, self.constants.PlayerTeam);

							-- ambient crabs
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

			-- Set unseen for AI (maybe some day it will matter ))))
			for team = Activity.TEAM_2, Activity.MAXTEAMCOUNT - 1 do
				SceneMan:MakeAllUnseen(Vector(self.constants.FogOfWarResolution, self.constants.FogOfWarResolution), team);
			end
		end
	end

	self.playerBrains = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self:PlayerActive(player) and self:PlayerHuman(player) then
			for actor in MovableMan.AddedActors do
				if actor:GetNumberValue("VW_BrainOfPlayer") - 1 == player then
					self:SetPlayerBrain(actor, player);
					self.playersWithBrains[player + 1] = true;
					self.playerBrains[player + 1] = actor;

					if isNewGame then
						self:SwitchToActor(actor, player, self.constants.PlayerTeam);
					end

					self.units.setBrain(actor, true);
					self:GetBanner(GUIBanner.RED, player):ClearText();
				end
			end
		end
	end

	if self.GS["Mode"] == "Vessel" then
		-- Create any necessary brains
		self.createdBrainCases = {};

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if self:PlayerActive(player) and self:PlayerHuman(player) and not self.playersWithBrains[player + 1] then
				local actor = CreateActor("Brain Case", "Base.rte");

				if actor then
					actor.Team = self.constants.PlayerTeam;
					actor.Pos = self.BrainPos[player + 1];
					actor:SetNumberValue("VW_BrainOfPlayer", player + 1);
					MovableMan:AddActor(actor);
					self:SetPlayerBrain(actor, player);
					self:SwitchToActor(actor, player, self.constants.PlayerTeam);
					self.createdBrainCases[player] = actor;
				end
			end
		end
	end

	-- Load encounter data if non-empty
	if not isNewGame then
		self.encounter = self:loadObject("encounterData");
	end

	if not isNewGame then
		local previouslyControlledActors = self.saveLoadHandler:ReadSavedStringAsTable("controlledActors");

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local actor = previouslyControlledActors[player + 1];

			if type(actor) == "userdata" and IsActor(actor) then
				self:SwitchToActor(actor, player, self.constants.PlayerTeam);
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

	-- Icon display data
	self.Icon = CreateMOSRotating("Icon Generic", self.ModuleName);
	self.IconFrame = {};
	self.IconFrame[1] = { comboOf = { 4, 5, 6 }, findByGroup = { "Tools - Breaching", "Tools - Diggers" } };
	self.IconFrame[2] = { comboOf = { 3, 7, 8 }, findByGroup = { "Weapons - Sniper", "Weapons - Explosive" } };
	self.IconFrame[3] = { comboOf = { 4, 8, 9 }, findByGroup = { "Weapons - Sniper" }, findByName = {
		"Scanner",
		"Disarmer",
	} };
	self.IconFrame[4] =
		{ comboOf = { 6, 9 }, findByGroup = { "Tools - Diggers" }, findByName = {
			"Scanner",
			"Disarmer",
		} };
	-- Normal icons
	self.IconFrame[5] =
		{ findByName = { "Remote Explosive", "Timed Explosive" }, findByGroup = {
			"Tools - Breaching",
		} };
	self.IconFrame[6] = { findByGroup = { "Tools - Diggers" } };
	self.IconFrame[7] = { findByGroup = { "Weapons - Explosive" } };
	self.IconFrame[8] = { findByGroup = { "Weapons - Sniper" } };
	self.IconFrame[9] = { findByName = { "Scanner", "Disarmer" } };
	self.IconFrame[10] = { findByName = { "Medikit", "Medical Dart Gun", "First Aid Kit", "Medical Healer Mk3" } }; --findByGroup = {"Tools - Healing"}
	--self.IconFrame[11] = {findByName = {"Grapple Gun", "Warp Grenade", "Dov Translocator", "Feather"}}

	-- Typing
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

	if not isNewGame then
		local currentMusicType = tonumber(self.GS["CurrentMusicType"]);

		if currentMusicType then
			self.soundHandler:StartMusic(currentMusicType);
		end
	end

	if not isNewGame then
		for actor in MovableMan.AddedActors do
			-- Game forgets many important things, have to reaffirm
			self.units.setBrain(actor, self.units.isBrain(actor));
			self.units.setAlly(actor, self.units.isAlly(actor));
		end
	end
end
-----------------------------------------------------------------------
-- Update
-----------------------------------------------------------------------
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
		
		if hit and not MovableMan:IsActor(hit.Victim) then
			local killerCandidates = {};
			local killerDistances = {};

			for actor in MovableMan.Actors do
				if actor.Team == self.constants.PlayerTeam and (IsAHuman(actor) or IsACrab(actor)) and not self.units.isAlly(actor) then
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
					if killer:GetNumberValue("VW_BrainOfPlayer") - 1 > Activity.PLAYER_NONE then
						local levelUp = self.experienceHandler:AwardBrainExperience(sharedGain, killer:GetNumberValue("VW_BrainOfPlayer") - 1);
						local effect = self.spawning.createTextEffect("+" .. sharedGain .. " exp" .. (levelUp and "\nLEVEL UP!" or ""));

						if effect then
							effect.Pos = killer.AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
							MovableMan:AddParticle(effect);
						end
					else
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
		local isFriendly = actorTeam == self.constants.PlayerTeam;

		if not isFriendly then
			if actor.Pos.Y > 0 then
				local fragValue = 0;
				
				if not actor:NumberValueExists("VW_FragValue") then
					local rank = actor:GetNumberValue("VW_Rank");
					local prestige = actor:GetNumberValue("VW_Prestige");
					fragValue = math.abs(actor:GetGoldValue(0, 1, 1)) * (1 + rank / #self.units.ranks) * math.sqrt(1 + prestige) / 2;

					actor:SetNumberValue("VW_FragValue", fragValue);
				else
					fragValue = actor:GetNumberValue("VW_FragValue");
				end

				self.actorList[#self.actorList + 1] = {
					Victim = actor,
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
			and ToAHuman(actor).EquippedItem.ModuleName == self.constants.ModuleName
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
					self.GS["Unlocked" .. kind .. "_" .. class .. "_" .. preset .. "_" .. module] = 1;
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

		local isVisible = not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, self.constants.PlayerTeam);
		actor.HUDVisible = ToActor(PresetMan:GetPreset(actor.ClassName, actor.PresetName, actor.ModuleName)).HUDVisible and isVisible;

		-- Display icons
		if self.constants.EnableIcons then
			if
				actor.HUDVisible
				and (isFriendly or SettingsMan.ShowEnemyHUD)
				and isVisible
			then
				local cont = actor:GetController();
				local pieMenuOpen = cont:IsState(Controller.PIE_MENU_ACTIVE);
				local prestige = actor:GetNumberValue("VW_Prestige");
				local rank = actor:GetNumberValue("VW_Rank");
				local name = actor:GetStringValue("VW_Name");
				local velOffset = actor.Vel * rte.PxTravelledPerFrame;
				local offsetY = (actor:IsPlayerControlled() and actor.ItemInReach) and -8 or -1;
				local nameToDisplay = (name and name ~= "") or (namingActor and namingActor.UniqueID == actor.UniqueID);
				local rankToDisplay = not self.units.isBrain(actor) and (actor.Team == self.constants.PlayerTeam or rank > 0 or prestige > 0);

				if (not nameToDisplay) and isFriendly then
					local icons = {};
					if self.units.isAlly(actor) then
						if not pieMenuOpen then
							drawIcon(self, 0, actor.Pos + velOffset + Vector(-8, -math.ceil(actor.Height * 0.5) + 8));
						end
					else
						local skip = {};
						for i = 1, #self.IconFrame do
							local skipThis = false;
							for s = 1, #skip do
								if skip[s] == i then
									skipThis = true;
									break;
								end
							end
							if skipThis == false then
								if self.IconFrame[i].comboOf then
									while true do
										local iconFound = true;
										if self.IconFrame[i].findByGroup then
											for _, group in pairs(self.IconFrame[i].findByGroup) do
												if not actor:HasObjectInGroup(group) then
													iconFound = false;
												end
											end
											if iconFound == false then
												break;
											end
										end
										if self.IconFrame[i].findByName then
											for _, name in pairs(self.IconFrame[i].findByName) do
												if actor:HasObject(name) then
													iconFound = true;
													break;
												else
													iconFound = false;
												end
											end
										end
										if iconFound then
											icons[#icons + 1] = i;
											for _, omit in pairs(self.IconFrame[i].comboOf) do
												table.insert(skip, omit);
											end
										end
										break;
									end
								elseif self.IconFrame[i].findByGroup then
									for _, group in pairs(self.IconFrame[i].findByGroup) do
										if actor:HasObjectInGroup(group) then
											icons[#icons + 1] = i;
											break;
										end
									end
								elseif self.IconFrame[i].findByName then
									for _, name in pairs(self.IconFrame[i].findByName) do
										if actor:HasObject(name) then
											icons[#icons + 1] = i;
											break;
										end
									end
								end
							end
						end
						if #icons > 0 then
							if #icons > 3 then
								-- Only if you are very special
								drawIcon(self, 
									self.Icon.FrameCount - 1,
									actor.AboveHUDPos + velOffset + Vector(0, offsetY)
								);
							else
								local pos = actor.AboveHUDPos
									+ velOffset
									+ Vector(-(13 * #icons * 0.5) + 7, offsetY);
								for _, frame in pairs(icons) do
									drawIcon(self, frame, pos);
									pos = pos + Vector(13, 0);
								end
							end
						end
					end
				end

				-- If not a brain, and if enemy, then at least one rank,
				if nameToDisplay or rankToDisplay then
					-- Get a reasonable position for the overhead, and the whose player it is,
					local aboveHeadPos = actor.Pos + velOffset + Vector(-20, 8 - actor.Height * 0.5);
					local actorPlayer = actor:GetController().Player;

					-- Then if we're not user controlled, all players have the same regular view,
					if actorPlayer == Activity.PLAYER_NONE then
						PrimitiveMan:DrawTextPrimitive(actorPlayer, actor.AboveHUDPos + velOffset + Vector(1, offsetY - 7), name, false, 1);

						if rankToDisplay then
							self.drawing.drawRankIcon(actorPlayer, aboveHeadPos, rank, prestige);
						end
					else
						-- Otherwise, display in the top left for the controlling player, and regularly otherwise.
						for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
							if actorPlayer == player then
								local camOff = CameraMan:GetOffset(player);
								local postfix = prestige > 0 and ("+" .. prestige) or "";
								local pos;

								pos = camOff + Vector(27, 24);
								PrimitiveMan:DrawTextPrimitive(player, pos, name, false, 0);

								if rankToDisplay then
									pos = camOff + Vector(27, 12) + Vector(56, 0);
									PrimitiveMan:DrawTextPrimitive(player, pos, postfix, false, 0);

									local capped = self.units.ranks[rank + 1] == nil;
									local player = player;
									local topLeft = camOff + Vector(27, 16);
									local bottomRight = camOff + Vector(28, 17) + Vector(50, 6);
									local progress = capped and 1 or (actor:GetNumberValue("VW_XP") - (self.units.ranks[rank] or 0)) / (self.units.ranks[rank + 1] - (self.units.ranks[rank] or 0));
									local palette = { 118, 71, 80 };

									self.drawing.drawRankIcon(player, camOff + Vector(19, 20), rank, prestige);
									self.drawing.drawProgressBar(player, topLeft.X, topLeft.Y, bottomRight.X, bottomRight.Y, progress, palette);
								end
							else
								PrimitiveMan:DrawTextPrimitive(player, actor.AboveHUDPos + velOffset + Vector(1, offsetY - 7), name, false, 1);

								if rankToDisplay then
									self.drawing.drawRankIcon(player, aboveHeadPos, rank, prestige);
								end
							end
						end
					end
				end
			end
		end

		self.experienceHandler:LevelUp(actor);

		-- Enable prestige where needed
		local actorMaxxed = actor:GetNumberValue("VW_Rank") >= #self.units.ranks;
		local pie = actor.PieMenu:GetFirstPieSliceByPresetName(self.constants.PrestigeSlice.PresetName);

		if actorMaxxed and not pie then
			pie = self.constants.PrestigeSlice:Clone();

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

		-- Process prestige request
		if actorMaxxed and actor:NumberValueExists("VW_AttemptPrestige") then
			actor:RemoveNumberValue("VW_AttemptPrestige");
			actor:RemoveWounds(actor.WoundCount);
			actor.Health = actor.MaxHealth;

			actor:SetNumberValue("VW_XP", 0);
			self.experienceHandler:SetRank(actor, 0, actor:GetNumberValue("VW_Prestige") + 1);

			local cont = actor:GetController();

			if cont:IsMouseControlled() or cont:IsKeyboardOnlyControlled() then
				self.namingActor = MOHandle(actor);
				self.namingPlayer = cont.Player;
			end
		end
	end

	tracy.ZoneBeginN("Encounter");
	if self.encounter then
		self.encounter:update(self);

		if self.encounter.encounterConcluded then
			self.encounter = nil;
		end
	end
	tracy.ZoneEnd();

	tracy.ZoneBeginN("Ambience");
	if self.ambience then
		self.ambience:update(self);
	end
	tracy.ZoneEnd();

	if self.mission then
		self.panels.lz:Update();

		tracy.ZoneBeginN("Mission");
		if self.mission then
			self.mission:update(self);
		end
		tracy.ZoneEnd();
	end

	-- Make actors glitch if there are too many of them
	tracy.ZoneBeginN("Connection Glitches");
	if self.GS["Mode"] ~= "Vessel" then
		local count = 0;
		local brainCount = 0;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if actor.Team == self.constants.PlayerTeam and not self.units.isAlly(actor) then
				if actor:GetNumberValue("VW_BrainOfPlayer") ~= 0 then
					brainCount = brainCount + 1;
				end

				if self.units.isCommonUnit(actor) then
					count = count + 1;

					if self.GS["BrainsOnMission"] ~= "True" and actor:GetNumberValue("VW_Prestige") == 0 and count > tonumber(self.GS["PlayerVesselCommunication"]) and tonumber(self.GS["Time"]) % 4 == 0 then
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

						self:AddObjectivePoint("CONNECTION LOST", actor.AboveHUDPos, self.constants.PlayerTeam, GameActivity.ARROWUP);
					end
				end
			end
		end end

		if self.ActivityState ~= Activity.OVER then
			if self.GS["BrainsOnMission"] == "True" then
				if brainCount < self.PlayerCount then
					self.WinnerTeam = self.constants.CPUTeam;
					ActivityMan:EndActivity();
					self.soundHandler:StartMusic(self.constants.MusicTypes.DEFEAT);
				end
			end
		end
	end
	tracy.ZoneEnd();

	-- Clear the banner if there are brains
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT do
		if self:GetPlayerBrain(player) then
			self:GetBanner(GUIBanner.RED, player):ClearText();
		end
	end
	
	-- Generate artificial gravity inside the ship
	if self.vesselData["initialized"] then
		if self.vesselData["team"] == 0 then
			self.panels.brain:Update();

			if self.vesselData["bridgeEnabled"] then
				if not self.panels.ship.actor then
					self.panels.ship:Create();
				end

				self.panels.ship:Update();
			else
				if self.panels.ship.actor then
					self.panels.ship:Destroy();
				end
			end

			if self.vesselData["itemStorageEnabled"] then
				if not self.panels.storage.actor then
					self.panels.storage:Create();
				end

				self.panels.storage:Update();
			else
				if self.panels.storage.actor then
					self.panels.storage:Destroy();
				end
			end

			if self.vesselData["cloneStorageEnabled"] then
				if not self.panels.clones.actor then
					self.panels.clones:Create();
				end

				self.panels.clones:Update();
			else
				if self.panels.clones.actor then
					self.panels.clones:Destroy();
				end
			end

			if self.vesselData["beamEnabled"] then
				if not self.panels.beam.actor then
					self.panels.beam:Create();
				end

				self.panels.beam:Update();
			else
				if self.panels.beam.actor then
					self.panels.beam:Destroy();
				end
			end
		end

		local isTradeStar = self.locations.isLocationHasAttribute(self, self.GS["Location"], self.constants.LocationAttributeTypes.TRADESTAR);
		local isBlackMarket = self.locations.isLocationHasAttribute(self, self.GS["Location"], self.constants.LocationAttributeTypes.BLACKMARKET);
		local isShopLocation = isTradeStar or isBlackMarket;

		if isShopLocation then
			if not self.panels.cloneShop.actor then
				self.panels.itemShop:Create();
				self.panels.cloneShop:Create();
				self.soundHandler:StartMusic(self.constants.MusicTypes.COMMERCE);
			end

			self.panels.itemShop:Update();
			self.panels.cloneShop:Update();
		else
			if self.panels.cloneShop.actor then
				self.panels.itemShop:Destroy();
				self.panels.cloneShop:Destroy();
				self.soundHandler:StartMusic(self.constants.MusicTypes.SHIP_CALM);
			end
		end

		local flightSpeed = tonumber(self.GS["PlayerVesselSpeed"]);
		local engineBurst = false;
		local engineBoost = 0;
		local isUserVessel = self.vesselData["team"] == 0;

		-- Fly to new location
		if isUserVessel and self.GS["Destination"] ~= nil and not self.vesselData["flightDisabled"] then
			local dx = tonumber(self.GS["DestX"]);
			local dy = tonumber(self.GS["DestY"]);

			local sx = tonumber(self.GS["ShipX"]);
			local sy = tonumber(self.GS["ShipY"]);

			local i = SceneMan:ShortestDistance(Vector(sx, sy), Vector(dx, dy), true).Magnitude;
			self.GS["Distance"] = i;

			if i <= 0.5 then
				self.GS["Location"] = self.GS["Destination"];
				self.GS["Destination"] = nil;

				local locpos = self.registry.LocationPos[self.GS["Location"]] or Vector();

				self.GS["ShipX"] = locpos.X;
				self.GS["ShipY"] = locpos.Y;
			else
				engineBurst = true;
				engineBoost = flightSpeed;

				if not self.vesselData["flightAimless"] then
					if not self.encounter and self.constants.RandomEncountersEnabled then
						local potentialEncounters = {};

						for _, name in ipairs(self.registry.RandomEncounters) do
							local eligibilityTest = self.registry.RandomEncounterEligibilityTests[name];

							if eligibilityTest and eligibilityTest(self) == true then
								table.insert(potentialEncounters, name);
							end
						end

						if next(potentialEncounters) and math.random() < self.constants.RandomEncounterProbability then
							local name = potentialEncounters[math.random(#potentialEncounters)];
							local encounter = {};
							encounter.encounterName = name;
							encounter.encounterStartTime = tonumber(self.GS["Time"]);
							encounter.scriptPath = self.registry.RandomEncounterScripts[name];
							encounter.encounterConcluded = false;

							self.encounter = setmetatable(encounter, { __index = dofile(encounter.scriptPath) });
							self.encounter:create(self);
						end
					end

					self.GS["ShipX"] = sx + (dx - sx) / i * (flightSpeed / self.constants.KmPerPixel);
					self.GS["ShipY"] = sy + (dy - sy) / i * (flightSpeed / self.constants.KmPerPixel);
				end
			end
		end

		-- Enable emitters
		for i, handle in ipairs(self.vesselData["engines"]) do
			local engine = handle();

			if engine then
				engine:EnableEmission(engineBurst);
				engine.Throttle = self.vesselData["throttle"];
			end
		end

		local acceleration = 0.1;
		local targetVel = -math.ceil(engineBoost/5) + 0.2;
		for background in SceneMan.Scene.BackgroundLayers do
			local scroll = background.AutoScrollStepX * (isUserVessel and 1 or 0);
			background.AutoScrollStepX = scroll + math.min(acceleration, math.max(-acceleration, targetVel - scroll));
		end

		-- Auto heal all actors when not in combat or random encounter
		local overCrowd = self.units.countActors(self.constants.PlayerTeam) - tonumber(self.GS["PlayerVesselLifeSupport"]);

		if isUserVessel and overCrowd > 0 then
			local text = "LIFE SUPPORT OVERLOADED\nSTORE OR DUMP " .. overCrowd .. (overCrowd == 1 and " BODY" or " BODIES");

			FrameMan:ClearScreenText(0);
			FrameMan:SetScreenText(text, 0, 0, 1000, true);

			self.soundHandler:MakeAlertSound(0.25);
		end

		for actor in MovableMan.Actors do
			local sentient = actor.ClassName == "AHuman" or actor.ClassName == "ACrab";
			
			if sentient then
				local ourTeam = actor.Team == self.vesselData["team"];
				local spaceWalking = not self.vesselData["ship"]:IsInside(actor.Pos) and not self.vesselData["spaceDeck"]:IsInside(actor.Pos);

				if (isUserVessel and overCrowd > 0) or spaceWalking then
					actor.Health = actor.Health - 1 / math.sqrt(1 + math.abs(actor.Mass + actor.Material.StructuralIntegrity));

					if spaceWalking and ourTeam and isUserVessel then
						if not self.flyPhase then
							self.flyPhase = {};
						end

						self.flyPhase[#self.flyPhase] = { actor };
					end
				else
					if actor.Health > 0 and actor.Health < actor.MaxHealth and ourTeam and isUserVessel and self.vesselData["lifeSupportEnabled"] then
						actor.Health = math.min(actor.Health + 0.1, actor.MaxHealth);
					end
				end
			end
		end

		local coll = { MovableMan.Actors, MovableMan.Items };
		for i = 1, #coll do
			for mo in coll[i] do
				if mo.PinStrength == 0 then
					local inShip = self.vesselData["ship"]:IsInside(mo.Pos);
					local onDeck = self.vesselData["spaceDeck"]:IsInside(mo.Pos);
					local artGrav = self.vesselData["artificialGravity"] * mo.GlobalAccScalar;

					if artGrav then
						if inShip then
							mo.Vel = mo.Vel + artGrav;
						elseif onDeck then
							mo.Vel = mo.Vel + artGrav / 2;
						end
					end

					if engineBoost > 0 then
						--[[if not artGrav then
							mo.Vel = mo.Vel + Vector(engineBoost / 400, 0)
						else
							if not inShip then
								if onDeck then
									mo.Vel = mo.Vel + Vector(engineBoost / 800, 0)
								else
									mo.Vel = mo.Vel + Vector(engineBoost / 400, 0)
								end
							end
						end
						for _, engine in pairs(self.vesselData["engines"]) do
							if mo.Pos.X - engine.Pos.X + 48 - 4 * math.abs(mo.Pos.Y - engine.Pos.Y) > 0 then
								mo.AngularVel = mo.AngularVel * 0.9 + math.random(-0.5, 0.5) * engineBoost / 10
							end
						end--]]
						if false and IsAHuman(mo) then
							local actor = ToAHuman(mo);
							local stillness = 1 / (1 + (actor.Vel.Magnitude + math.abs(actor.AngularVel) * 0.1) * 0.1);
							if actor.Team ~= self.constants.PlayerTeam then
								if actor.Status == Actor.STABLE then
									actor.Vel = actor.Vel + Vector(0, 0.1 * stillness);
								end
							elseif actor.Status < Actor.INACTIVE and actor.Radius < 1000 and actor.Mass > 0 then
								local controller = actor:GetController();
								local aimAngle = actor:GetAimAngle(false);
								local playerControlled = actor:IsPlayerControlled();
								actor.Status = Actor.UNSTABLE;

								local targetAngle = 0;
								local moveSpeed = 0.001;

								if playerControlled then
									if actor.FGArm then
										local moID = SceneMan:CastMORay(
											actor.FGArm.Pos,
											Vector(
												(1 + actor.IndividualRadius * 0.5 + actor.FGArm.MaxLength)
													* actor.FlipFactor
													* math.random(),
												0
											):RadRotate(aimAngle + RangeRand(-0.5, 0.5)),
											actor.ID,
											Activity.NOTEAM,
											rte.grassID,
											true,
											3
										);
										if moID == rte.NoMOID then
											moID = actor.HitWhatMOID;
										end
										if moID ~= rte.NoMOID then
											local item = MovableMan:GetMOFromID(moID);
											if item and IsMOSRotating(item) then
												item = ToMOSRotating(item):GetRootParent();
												if IsHeldDevice(item) then
													actor.ItemInReach = ToHeldDevice(item);
												end
											end
										end
									end
									local limbs = { actor.FGArm, actor.BGArm, actor.FGFoot, actor.BGFoot };
									for _, limb in pairs(limbs) do
										if limb then
											local checkPos = limb.HandPos or limb.Pos;
											if checkPos then
												checkPos = checkPos
													+ Vector(0, 1)
													+ SceneMan
														:ShortestDistance(actor.Pos, checkPos, true)
														:SetMagnitude(1);
												local terrCheck = SceneMan:GetTerrMatter(checkPos.X, checkPos.Y);
												if terrCheck ~= rte.airID then
													moveSpeed = math.min(
														SceneMan:GetMaterialFromID(terrCheck).Friction * 0.1,
														1
													);
													break;
												end
											end
										end
									end
									moveSpeed = moveSpeed * stillness;

									if actor.Status == Actor.UNSTABLE then
										targetAngle = math.pi * 0.5; -- + (actor.Jetpack and (actor.Jetpack.EmitAngle - math.pi * 1.5) or 0)
									end
									--actor.Status = math.abs(aimAngle) > 1 and Actor.UNSTABLE or actor.Status

									if controller:IsState(Controller.BODY_JUMP) then
										--controller:SetState(Controller.BODY_JUMP, false)
										actor.Vel = actor.Vel
											+ Vector(0, -moveSpeed * 0.5)
											+ Vector(moveSpeed * 0.5, 0):RadRotate(actor:GetAimAngle(true));
									elseif controller:IsState(Controller.BODY_CROUCH) then
										--controller:SetState(Controller.BODY_CROUCH, false)
										actor.Vel = actor.Vel
											+ Vector(0, moveSpeed * 0.5)
											- Vector(moveSpeed * 0.5, 0):RadRotate(actor:GetAimAngle(true));
									elseif
										controller:IsState(Controller.AIM_UP) or controller:IsState(Controller.AIM_DOWN)
									then
										actor.Vel = actor.Vel + Vector(0, -moveSpeed * math.sin(aimAngle));
									else
										if controller:IsState(Controller.MOVE_RIGHT) then
											actor.Vel = actor.Vel
												+ Vector(moveSpeed * 0.5, 0)
												+ Vector(moveSpeed * 0.5, 0):RadRotate(actor:GetAimAngle(true));
										end
										if controller:IsState(Controller.MOVE_LEFT) then
											actor.Vel = actor.Vel
												+ Vector(-moveSpeed * 0.5, 0)
												+ Vector(moveSpeed * 0.5, 0):RadRotate(actor:GetAimAngle(true));
										end
									end
								end
								--actor.Status = stillness < 0.66 and Actor.UNSTABLE or actor.Status
								actor.AngularVel = actor.AngularVel * (1 - stillness)
									- (actor.RotAngle - (aimAngle - targetAngle) * actor.FlipFactor)
										/ (1 + actor.TravelImpulse.Magnitude / actor.Mass)
										* 4
										* stillness;
							end
						end
					end
				end
			end
		end
	end

	if self.flyPhase then
		for i, phase in ipairs(self.flyPhase) do
			if IsActor(phase[1]) then
				local dir = Vector(
					phase[1].Pos.X - SceneMan.SceneWidth * 0.5,
					phase[1].Pos.Y - SceneMan.SceneHeight * 0.5
				);
				if self.vesselData["ship"]:IsInside(phase[1].Pos) then
					if #phase == 5 and dir.X * phase[2] > 0 then
						if phase[1]:NumberValueExists("VW_Rank") then
							phase[1].GoldCarried = phase[1].GoldCarried + math.floor(phase[1].Health);
						else
							self.experienceHandler:GiveXP(phase[1], self.units.ranks[1]);
						end
						phase = nil;
					else
						phase = nil;
					end
				elseif #phase < 5 then
					if #phase == 4 then
						if dir.X * phase[2] > 0 and dir.Y * phase[3] < 0 then
							phase[#phase + 1] = true;
						end
					elseif #phase > 1 then
						if dir.X * phase[2] < 0 then
							if #phase == 2 then
								phase[#phase + 1] = dir.Y > 0 and 1 or -1;
							elseif dir.Y * phase[3] < 0 then
								phase[#phase + 1] = dir.Y > 0 and 1 or -1;
							end
						end
					else
						phase[#phase + 1] = dir.X > 0 and 1 or -1;
					end
				end
			else
				self.flyPhase[i] = nil;
			end
		end
	end

	-- Tick timer
	if self.TickTimer:IsPastRealMS(self.TickInterval) then
		self.GS["Time"] = tostring(tonumber(self.GS["Time"]) + 1);
		self.TickTimer:Reset();

		-- Give passive experience points for non-brain actors
		for actor in MovableMan.Actors do
			if self.units.isCommonUnit(actor) and actor.Team == self.constants.PlayerTeam then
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
		local controller = controlledActor:GetController();

		for i = 0, Controller.CONTROLSTATECOUNT - 1 do -- Go through and disable the gameplay-related controller states
			controller:SetState(i, false);
		end

		if controlledActor.UniqueID ~= namingActor.UniqueID then
			self:SwitchToActor(namingActor, controller.Player, controlledActor.Team);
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
		FrameMan:SetScreenText("> NAME YOUR UNIT <\n" .. nameString, screen, 0, 1, true);
	else
		self.nameString = {};
	end

	self:YSortObjectivePoints();

	tracy.ZoneBeginN("Per set set up");
	tactics.updateCorpses(self);

	for _, set in pairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		-- All can carry others, though most can't use it
		if IsAHuman(actor) then
			if actor:HasScript("VoidWanderers.rte/Actors/Shared/Carry.lua") then
				actor:EnableScript("VoidWanderers.rte/Actors/Shared/Carry.lua");
			else
				actor:AddScript("VoidWanderers.rte/Actors/Shared/Carry.lua");
			end
		end

		-- Active units of standing have the ability to fix their wounds
		if self.units.isCommonUnit(actor) and actor.Team == self.constants.PlayerTeam then
			if actor:GetNumberValue("VW_Prestige") ~= 0 then
				if actor:HasScript("Base.rte/Actors/Shared/Scripts/SelfHeal.lua") then
					actor:EnableScript("Base.rte/Actors/Shared/Scripts/SelfHeal.lua");
				else
					actor:AddScript("Base.rte/Actors/Shared/Scripts/SelfHeal.lua");
				end
			end
		end
	end end

	for actor in MovableMan.AddedActors do
		-- Space out spawned-in craft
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
-----------------------------------------------------------------------
-- Keep bodies from settling and from obstructing the living
-----------------------------------------------------------------------
function tactics.updateCorpses(self)
	--A body spends its first second DYING among the Actors before it is moved to the Particles, colliding all the while.
	--A revived actor is a copy of its body, marks included. Revival happens during MovableMan's update, which also empties
	--AddedActors, so the copy is first seen here.
	--A save keeps the marks but not RestThreshold, IgnoresActorHits or GetsHitByMOs, so what is pinned is known by UniqueID,
	--which a load renews.
	local pinned = {};

	for _, list in ipairs{ MovableMan.Actors, MovableMan.Particles } do for mo in list do
		if IsAHuman(mo) or IsACrab(mo) then
			local actor = ToActor(mo);

			if actor.Status >= Actor.DYING then
				if not self.pinnedCorpses[actor.UniqueID] then
					if not actor:NumberValueExists("VW_RestThreshold") then
						actor:SetNumberValue("VW_RestThreshold", actor.RestThreshold);
						actor:SetNumberValue("VW_IgnoresActorHits", actor.IgnoresActorHits and 1 or 0);
					end

					actor.RestThreshold = -1;
					actor.IgnoresActorHits = true;

					--A step starts the foot where SceneMan::CastObstacleRay finds footing, and that ray stops on anything
					--hittable regardless of IgnoresActorHits, standing the walker on a body its foot then sinks through.
					setCorpsePartsHittable(actor, false);
				end

				pinned[actor.UniqueID] = true;
			elseif actor:NumberValueExists("VW_RestThreshold") then
				actor.RestThreshold = actor:GetNumberValue("VW_RestThreshold");
				actor.IgnoresActorHits = actor:GetNumberValue("VW_IgnoresActorHits") == 1;
				actor:RemoveNumberValue("VW_RestThreshold");
				actor:RemoveNumberValue("VW_IgnoresActorHits");
				setCorpsePartsHittable(actor, true);

				-- Had this fun idea that if you revive an actor, you may conscript them for a hefty fee
				-- However, this goes poorly if your team is not the one to revive them, as they start shooting their own
				--[[if false and actor.Team > Activity.TEAM_1 then
					actor.Team = Activity.TEAM_1;
					actor:SetNumberValue("VW_ConscriptPrice", math.ceil(actor:GetTotalValue(0, 1, 1) * (8 + 2 * math.random())));
					CF.SetAlly(actor, true);
				end]]
			end
		end
	end end

	self.pinnedCorpses = pinned;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function tactics.craftEnteredOrbit(self, orbitedCraft)
	if self.mission and self.mission.craftEnteredOrbit then
		self.mission:craftEnteredOrbit(self, orbitedCraft);
	end

	if orbitedCraft.Team == self.constants.PlayerTeam then
		--The engine pays the craft's team for whatever reaches orbit, but the campaign keeps its own gold.
		self:SetTeamFunds(self.economy.getPlayerGold(self), self.constants.PlayerTeam);
		FrameMan:ClearScreenText(0);
	end
end
-----------------------------------------------------------------------
-- Message handling.
-----------------------------------------------------------------------
function tactics.onMessage(self, message, context)
	if message == "request_immediate_return" then
		if self.GS["Mode"] == "Mission" then
			local safeUnits = {};
			local unsafeUnits = {};
			local enemyPos = {};
			local brainUnsafe = 0;
			local isSafe = false;

			for actor in MovableMan.Actors do
				if (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") and actor.Team ~= Activity.NOTEAM then
					if actor.Team ~= self.constants.PlayerTeam then
						enemyPos[#enemyPos + 1] = actor.Pos;
					elseif not self.units.isAlly(actor) and actor.PresetName ~= "LZ Control Panel" then
						if self.panels.lz:IsInProximity(actor.Pos) then
							safeUnits[#safeUnits + 1] = actor;
						else
							unsafeUnits[#unsafeUnits + 1] = actor;

							if self.units.isAnyBrain(actor) then
								brainUnsafe = brainUnsafe + 1;
							end
						end
					end
				end
			end

			for actor in MovableMan:GetMOsInBox(self.panels.lz.box, Activity.NOTEAM, true) do
				if
					(actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
					and actor.Team == self.constants.PlayerTeam
					and ToActor(actor):IsDead()
					and not self.units.isAlly(ToActor(actor))
					and self.panels.lz:IsInProximity(actor.Pos)
				then
					safeUnits[#safeUnits + 1] = ToActor(actor);
				end
			end

			local friends = #safeUnits + #unsafeUnits;

			if #enemyPos == 0 or friends / 4 > #enemyPos then
				isSafe = true;
			end

			if brainUnsafe <= 0 or isSafe then
				self.deserializeDeployedTeam = true;
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return tactics;
