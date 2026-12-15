local encounter = {};

function encounter.isEligible(activity)
	if #activity.locations.deployableOfKind(activity, "Vessel") == 0 then
		return false;
	end

	for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
		if tonumber(activity.GS["Participant" .. i .. "Reputation"]) <= activity.constants.ReputationHuntThreshold then
			return true;
		end
	end

	return false;
end

-----------------------------------------------------------------------
--	Objective: 	Kill all invading troops.
--	Events: 	Depending on mission difficulty AI might send dropships with up to 2 actors and
--	 			launch one counterattack when it will try to kill player actors with
--				1/3 of it's actors. Initial spawn rate varies based on mission difficulty
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("FACTION AMBUSH CREATE");

	self.assaultDelay = 15;
	self.assaultStartTime = tonumber(activity.GS["Time"]) + self.assaultDelay;
	
	activity.vesselData["flightDisabled"] = false;
	activity.vesselData["flightAimless"] = true;
	activity.vesselData["lifeSupportEnabled"] = true;
	activity.vesselData["beamEnabled"] = false;
	activity.vesselData["itemStorageEnabled"] = true;
	activity.vesselData["cloneStorageEnabled"] = true;
	activity.vesselData["bridgeEnabled"] = true;

	local angry = {};
	local anger = {};

	for i = 1, tonumber(activity.GS["ActiveCPUs"]) do
		local rep = tonumber(activity.GS["Participant" .. i .. "Reputation"]);
		if rep <= activity.constants.ReputationHuntThreshold then
			angry[#angry + 1] = i;
			anger[#anger + 1] = math.min(activity.constants.MaxDifficulty, math.max(1, math.floor(-rep / activity.constants.ReputationPerDifficulty)));
		end
	end

	if #angry > 0 then
		local antagonist = activity.selection.weightedSelection(anger);

		self.ambushAssailant = angry[antagonist];
		self.difficulty = anger[antagonist];
	end

	local difficulty = self.difficulty;

	local byClass = {};

	for _, id in ipairs(activity.locations.deployableOfKind(activity, "Vessel")) do
		local class = activity.registry.locations[id].class;
		byClass[class] = byClass[class] or {};
		table.insert(byClass[class], id);
	end

	--The smallest class that is up to the ambush, or else the largest there is.
	local locations = nil;

	for i = #activity.constants.VesselClasses, 1, -1 do
		local ofClass = byClass[activity.constants.VesselClasses[i]];

		if ofClass and (i >= difficulty or not locations) then
			locations = ofClass;
		end
	end

	self.counterattackLocation = locations[math.random(#locations)];

	local message = activity.factions.getPlayerFaction(activity, self.ambushAssailant) .. " "
		.. activity.constants.VesselClasses[difficulty] .. " approaching."
		.. "\n" .. "BATTLE STATIONS!";
	activity.vesselHandler:SendTransmission(message, {});
	activity.vesselHandler:GiveFocusToBridge();
	activity.soundHandler:StartMusic(activity.constants.MusicTypes.SHIP_INTENSE);

	self.enemiesToSpawn = activity.constants.AssaultDifficultyUnitCount[difficulty];
	self.nextSpawnTime = self.assaultStartTime;
	self.assaultSpawn = SceneMan.Scene:GetArea("Vessel Assault Spawn");
	self.nextSpawnPos = self.assaultSpawn and self.assaultSpawn:GetRandomPoint() or activity.EnemySpawn[math.random(#activity.EnemySpawn)];
	self.ambushWarningPeriod = 6 - math.floor(difficulty * 0.5 + 0.5);

	local factionAttacking = activity.factions.getPlayerFaction(activity, self.ambushAssailant);
	local techLevel = activity.factions.getTechLevelFromDifficulty(activity, factionAttacking, difficulty);
	activity.spawning.createAIUnitPresets(activity, self.ambushAssailant, techLevel);
end

function encounter:update(activity)
	FrameMan:ClearScreenText(0);
	
	local difficulty = self.difficulty;
	local timeLeft = self.assaultStartTime - tonumber(activity.GS["Time"]);

	if timeLeft > 0 then
		if tonumber(activity.GS["Time"]) % 2 == 0 then
			activity.soundHandler:MakeAlertSound(1 / math.max(timeLeft / 3, 1));
		end

		local message = activity.factions.getPlayerFaction(activity, self.ambushAssailant) .. " "
			.. activity.constants.VesselClasses[self.difficulty] .. " approaching in T-" .. timeLeft .. "."
			.. "\n" .. "BATTLE STATIONS!";
		activity.vesselHandler:SendTransmission(message, {});
		FrameMan:SetScreenText(message, 0, 0, 1000, true);
	end

	if timeLeft <= 0 and not self.assaultLaunched then
		self.assaultLaunched = true;
		activity.panels.turrets:Destroy();
		activity.panels.turrets:DeployTurrets();
		activity.vesselData["lifeSupportEnabled"] = false;
		activity.vesselData["itemStorageEnabled"] = false;
		activity.vesselData["cloneStorageEnabled"] = true;
	end

	if tonumber(activity.GS["Time"]) % 10 == 0 and self.enemiesToSpawn > 0 then
		FrameMan:SetScreenText("Remaining assault bots: " .. self.enemiesToSpawn, 0, 0, 1000, true);
	end

	local unitsPresent = activity.units.countActors(Activity.TEAM_2) > 0;
	local unitsRemaining = self.enemiesToSpawn > 0;

	if unitsRemaining and tonumber(activity.GS["Time"]) > self.nextSpawnTime - self.ambushWarningPeriod then
		activity:AddObjectivePoint("INTRUDER\nALERT", self.nextSpawnPos, Activity.TEAM_1, GameActivity.ARROWDOWN);

		if activity.TeleportEffectTimer:IsPastSimMS(50) then
			local p = CreateMOSParticle("Tiny Blue Glow", "VoidWanderers.rte");
			p.Pos = self.nextSpawnPos + Vector(math.random(-20, 20), math.random(10, 30));
			MovableMan:AddParticle(p);
			activity.TeleportEffectTimer:Reset();
		end
	end

	if self.nextSpawnTime == tonumber(activity.GS["Time"]) and unitsRemaining then
		self.nextSpawnTime = tonumber(activity.GS["Time"]) + activity.constants.AssaultDifficultySpawnInterval[difficulty];
		local defaultCount = activity.constants.AssaultDifficultySpawnBurst[difficulty];
		local cnt = math.random(math.ceil(defaultCount * 0.5), defaultCount);
		local engineer = false;

		for i = 1, cnt do
			if self.enemiesToSpawn > 0 then
				local actor = activity.spawning.makeUnit(activity, self.ambushAssailant);

				if actor then
					actor.Team = Activity.TEAM_2;
					actor.Pos = self.nextSpawnPos + Vector(math.random(-4, 4), math.random(-2, 2));
					actor.AIMode = Actor.AIMODE_BRAINHUNT;
					actor.HFlipped = cnt == 1 and math.random() < 0.5 or i % 2 == 0;
					MovableMan:AddActor(actor);
					actor:FlashWhite(math.random(200, 300));
						
					if not engineer and math.random() < 0.1 then
						actor:AddInventoryItem(math.random() < 0.5 and CreateHDFirearm("Heavy Digger", "Base.rte") or CreateTDExplosive("Timed Explosive", "Coalition.rte"));
						engineer = true;
					end

					self.enemiesToSpawn = self.enemiesToSpawn - 1;
				end
			end
		end

		local sfx = CreateAEmitter("Teleporter Effect 1", "VoidWanderers.rte");
		sfx.Pos = self.nextSpawnPos;
		MovableMan:AddParticle(sfx);

		self.nextSpawnPos = self.assaultSpawn:GetRandomPoint();
	end
	
	if not (unitsPresent or unitsRemaining) then
		if not self.counterAttackNotified then
			activity.experienceHandler:GiveRandomExperienceReward(difficulty);
			self.counterattackExpiration = tonumber(activity.GS["Time"]) + 15;
			self.counterAttackNotified = true;
			activity.GS["Location"] = self.counterattackLocation;
			activity.GS["LocationInhabitants"] = self.ambushAssailant;
			activity.locations.setLocationSecurity(activity, activity.GS["Location"], self.difficulty * 10);
		end

		local timeLeft = (self.counterattackExpiration - tonumber(activity.GS["Time"]));
		local message = "";

		message = "Enemy will charge its FTL drive in T-" .. timeLeft .. ", we can counterattack!"
			.. "\n\n" .. "Deploy your away team to the enemy ship!";

		activity.vesselHandler:SendTransmission(message, {"Let em leave!"});
		FrameMan:SetScreenText(message, 0, 0, 1000, true);
		activity.vesselData["beamEnabled"] = true;

		local variant = activity.vesselData["dialogOptionChosen"];

		if tonumber(activity.GS["Time"]) > self.counterattackExpiration or variant == 1 then
			activity.reportData = {};
			activity.reportData[#activity.reportData + 1] = "We survived this assault.";
			activity.missionBoard.saveMissionReport(activity, activity.reportData);

			self.encounterConcluded = true;
			activity.GS["Location"] = nil;
			activity.GS["LocationInhabitants"] = nil;

			activity.vesselData["flightDisabled"] = false;
			activity.vesselData["flightAimless"] = false;
			activity.vesselData["lifeSupportEnabled"] = true;
			activity.vesselData["beamEnabled"] = true;
			activity.vesselData["itemStorageEnabled"] = true;
			activity.vesselData["cloneStorageEnabled"] = true;
			activity.vesselData["bridgeEnabled"] = true;
			activity.panels.turrets:RemoveDeployedTurrets();
			activity.panels.turrets:Create();
		end
	end
end

return encounter;
