local encounter = {};

function encounter.isEligible(activity)
	if #activity.locations.deployableOfKind(activity, "Vessel") == 0 then
		return false;
	end

	for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
		if tonumber(activity.gameState["Participant" .. i .. "Reputation"]) <= activity.constants.ReputationHuntThreshold then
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

	self.assaultTimer = Timer();
	self.assaultTimer:SetSimTimeLimitS(15);

	activity.vessel.beamEnabled = false;

	local angry = {};
	local anger = {};

	for i = 1, tonumber(activity.gameState["ActiveCPUs"]) do
		local rep = tonumber(activity.gameState["Participant" .. i .. "Reputation"]);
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
		local class = activity.registry.presets.Location[id].Class;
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
	activity.panels.ship:Transmit(self, message, {});
	activity.panels.ship:CallToBridge();
	activity.soundHandler:StartMusic(activity.constants.MusicTypes.SHIP_INTENSE);

	self.enemiesToSpawn = activity.constants.AssaultDifficultyUnitCount[difficulty];
	self.spawnTimer = Timer();
	self.spawnTimer:SetSimTimeLimitS(self.assaultTimer:GetSimTimeLimitS());
	self.nextSpawnPos = activity.spawning.findFreePoint(activity.vessel.base, activity.constants.UnitClearance);
	self.ambushWarningPeriod = 5 - math.floor(difficulty * 0.5 + 0.5);

	local factionAttacking = activity.factions.getPlayerFaction(activity, self.ambushAssailant);
	local techLevel = activity.factions.getTechLevelFromDifficulty(activity, factionAttacking, difficulty);
	activity.spawning.createAIUnitPresets(activity, self.ambushAssailant, techLevel);
end

function encounter:update(activity)
	local difficulty = self.difficulty;
	local assaultBegun = self.assaultTimer:IsPastSimTimeLimit();
	local unitsPresent = activity.units.countActors(Activity.TEAM_2) > 0;
	local unitsRemaining = self.enemiesToSpawn > 0;

	if not assaultBegun then
		local timeLeft = math.ceil(self.assaultTimer:LeftTillSimTimeLimitS());
		activity.soundHandler:MakeAlertSound(1 / math.max(timeLeft / 3, 1));

		self.transmission.message = activity.factions.getPlayerFaction(activity, self.ambushAssailant) .. " "
			.. activity.constants.VesselClasses[difficulty] .. " approaching in T-" .. timeLeft .. "."
			.. "\n" .. "BATTLE STATIONS!";
		activity.drawing.showScreenText(self.transmission.message);
	end

	if assaultBegun and not self.assaultLaunched then
		self.assaultLaunched = true;
		activity.vessel:deployTurrets(activity);
		activity.vessel.lifeSupportEnabled = false;
		activity.vessel.itemStorageEnabled = false;
	end

	if assaultBegun and unitsRemaining and self.assaultTimer.ElapsedSimTimeS % 10 < 1 then
		activity.drawing.showScreenText("Remaining assault bots: " .. self.enemiesToSpawn);
	end

	if unitsRemaining and self.spawnTimer:LeftTillSimTimeLimitS() < self.ambushWarningPeriod then
		activity:AddObjectivePoint("INTRUDER\nALERT", self.nextSpawnPos, Activity.TEAM_1, GameActivity.ARROWDOWN);

		if activity.teleportEffectTimer:IsPastSimMS(50) then
			local p = CreateMOSParticle("Tiny Blue Glow", "VoidWanderers.rte");
			p.Pos = self.nextSpawnPos + Vector(math.random(-20, 20), math.random(10, 30));
			MovableMan:AddParticle(p);
			activity.teleportEffectTimer:Reset();
		end
	end

	if unitsRemaining and self.spawnTimer:IsPastSimTimeLimit() then
		self.spawnTimer:SetSimTimeLimitS(activity.constants.AssaultDifficultySpawnInterval[difficulty]);
		self.spawnTimer:Reset();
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

		self.nextSpawnPos = activity.spawning.findFreePoint(activity.vessel.base, activity.constants.UnitClearance);
	end
	
	if not (unitsPresent or unitsRemaining) then
		if not self.counterattackTimer then
			activity.experienceHandler:GiveRandomExperienceReward(difficulty);
			self.counterattackTimer = Timer();
			self.counterattackTimer:SetSimTimeLimitS(15);
			activity.gameState["Location"] = self.counterattackLocation;
			activity.gameState["LocationInhabitants"] = self.ambushAssailant;
			activity.gameState["LocationDifficulty"] = self.difficulty;
			activity.panels.ship:Transmit(self, "", {"Let em leave!"});
		end

		local timeLeft = math.max(math.ceil(self.counterattackTimer:LeftTillSimTimeLimitS()), 0);

		self.transmission.message = "Enemy will charge its FTL drive in T-" .. timeLeft .. ", we can counterattack!"
			.. "\n\n" .. "Deploy your away team to the enemy ship!";
		activity.drawing.showScreenText(self.transmission.message);
		activity.vessel.beamEnabled = true;

		if self.counterattackTimer:IsPastSimTimeLimit() or self.transmission.chosen == 1 then
			activity.reportData = {};
			activity.reportData[#activity.reportData + 1] = "We survived this assault.";
			activity.missionBoard.saveMissionReport(activity, activity.reportData);

			self.encounterConcluded = true;
			activity.gameState["Location"] = nil;
			activity.gameState["LocationInhabitants"] = nil;
			activity.gameState["LocationDifficulty"] = nil;
		end
	end
end

return encounter;
