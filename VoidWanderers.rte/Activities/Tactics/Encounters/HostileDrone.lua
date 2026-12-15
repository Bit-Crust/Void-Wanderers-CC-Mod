local encounter = {};

-----------------------------------------------------------------------
--	Objective: 	Do not die, optionally investigate.
--	Events: 	This is gonna mess you up.
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("HOSTILE DRONE ENCOUNTER CREATE");
	self.droneAlive = math.random(2) == 1;
	self.droneAlerted = false;
	self.droneCharges = math.random(10, 15);
	self.droneChargeInterval = 3;
	self.droneNoTarget = true;
	self.droneSourcePos = Vector(SceneMan.SceneWidth / 2 + math.random(-200, 200), SceneMan.SceneHeight / 2 + 1000 * (1 - 2 * math.random(0, 1)));
	self.droneInitialVelocity = Vector(1 / 3, math.random() * 1 / 2 / 3);
	self.droneTargetPos = nil;
	self.droneNextShot = 0;
	self.droneAimError = 0;
	self.droneSwingPhase = math.random() * 1000;
	self.droneSwingRate = 0;
	self.distance = math.random(100, 300);
	self.droneRange = 1400;
	self.escapeRate = 0;
	self.playerGoldScalar = math.sqrt(1 + activity.economy.getPlayerGold(activity) * 0.001);
	self.scanLaunched = false;
	self.scanProgress = 0;
	self.scanTimeMax = 25;
	self.scanTime = math.random(math.min(activity.units.countActors(Activity.TEAM_1) * 5 + 10, self.scanTimeMax - 1), self.scanTimeMax);

	local message = "We have detected a pre-historic assault drone is floating nearby. We don't know if it is dead or not.";
	local options = {"Initiate evasive maneuvers!", "Cut the engines and drift past.", "Full speed ahead, straight through!"};
	activity.vesselHandler:SendTransmission(message, options);
	activity.vesselHandler:GiveFocusToBridge();
end

function encounter:update(activity)
	local concludeEncounter = false;
	local conclusionMessage = "";

	local variant = activity.vesselData["dialogOptionChosen"];

	if variant == 1 then
		if self.droneAlive then
			local message = "It's awake and taking aim! We're rolling the ship to throw it off, but it'll take us twice as long to get clear. Hang on to something!";
			activity.vesselHandler:SendTransmission(message, {});

			self.droneAlerted = true;
			self.droneNextShot = tonumber(activity.GS["Time"]) + 18;
			self.droneAimError = math.min(tonumber(activity.GS["PlayerVesselSpeed"]) / 50, 1);
			self.droneSwingRate = 2.5;
			self.escapeRate = 0.5;
		else
			concludeEncounter = true;
			conclusionMessage = "All that rolling for nothing. Looks like it was dead after all.";
		end
	end

	if variant == 2 then
		activity.vesselHandler:SendTransmission("Engines cut, lights out. If that thing is alive, it's scanning us...", {});
		activity.vesselData["flightDisabled"] = true;

		self.scanLaunched = true;
	end

	if variant == 3 then
		if self.droneAlive then
			local message = "It's awake! The drone is charging its weapons, move units deeper inside the ship!";
			activity.vesselHandler:SendTransmission(message, {});

			self.droneAlerted = true;
			self.droneNextShot = tonumber(activity.GS["Time"]) + 18;
			self.droneAimError = 0.03;
			self.droneSwingRate = 0.5;
			self.escapeRate = 1;
		else
			concludeEncounter = true;
			conclusionMessage = "We flew right past it. Looks like it was dead after all.";
		end
	end

	if self.scanLaunched then
		local prob = math.min(math.floor(self.playerGoldScalar + activity.units.countActors(Activity.TEAM_1) * math.max(self.playerGoldScalar, 5)), 99);

		FrameMan:SetScreenText("Scan progress " .. math.floor(self.scanProgress / self.scanTimeMax * 100) .. "%\nProbability of being detected: " .. prob .. "%", 0, 0, 1500, true);

		self.scanProgress = self.scanProgress + TimerMan.DeltaTimeSecs;

		if self.droneAlive and math.random() < 1 - (1 - prob / 100) ^ (TimerMan.DeltaTimeSecs / self.scanTime) then
			local message = "Shit, it found us and its readying its weapons! We're a sitting duck! Move deeper inside the ship! INCOMING!";
			activity.vesselHandler:SendTransmission(message, {});

			self.scanLaunched = false;
			self.droneAlerted = true;
			self.droneNextShot = tonumber(activity.GS["Time"]) + 6;
		elseif self.scanProgress >= self.scanTime then
			concludeEncounter = true;
			conclusionMessage = "Looks like it could not detect us. Phew...";
		end
	end

	if self.droneAlerted and self.droneNoTarget then
		local actorTable = {};
		
		for actor in MovableMan.Actors do
			if activity.units.isCommonUnit(actor) and actor.Team == Activity.TEAM_1 then
				table.insert(actorTable, actor);
			end
		end
		
		local t;
		if #actorTable > 0 and math.random() > 0.7 then 
			local r = math.random(#actorTable);
			t = actorTable[r].Pos;
		else
			t = activity.vesselData["ship"]:GetRandomPoint();
		end
		
		self.droneTargetPos = Vector(t.X, t.Y);
		self.droneNoTarget = false;
	end
	
	if self.droneAlerted then
		self.droneSourcePos = self.droneSourcePos + self.droneInitialVelocity;	

		self.droneSwingPhase = self.droneSwingPhase + self.droneSwingRate * TimerMan.DeltaTimeSecs;

		local aimPos = Vector(self.droneTargetPos.X, self.droneTargetPos.Y);
		local fireOrigin = Vector(aimPos.X, aimPos.Y);
		local fireDirection = Vector();

		if tonumber(activity.GS["Time"]) > self.droneNextShot - self.droneChargeInterval then
			local swing = math.sin(self.droneSwingPhase + 3 * math.sin(self.droneSwingPhase * 0.618));
			fireDirection = (aimPos - self.droneSourcePos).Normalized;
			aimPos.X = math.max(math.min(aimPos.X + SceneMan.SceneWidth * swing * self.droneAimError, SceneMan.SceneWidth - 20), 20);

			for rds = 1, 5000, 50 do
				local pos = aimPos - fireDirection * rds;

				if pos.X < 10 or pos.Y < 10 or pos.X > SceneMan.SceneWidth - 10 or pos.Y > SceneMan.SceneHeight - 10 then
					break;
				else
					fireOrigin = pos;
				end
			end

			local impactPos = Vector();

			if not SceneMan:CastStrengthRay(fireOrigin, aimPos - fireOrigin, 10, impactPos, 6, -1, true) then
				impactPos = aimPos;
			end

			for i = 0, 2 do
				activity:AddObjectivePoint("DANGER!!!", impactPos + fireDirection * (i * 50), Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		end
		
		if tonumber(activity.GS["Time"]) >= self.droneNextShot then
			for i = 1, 25 do
				local expl = CreateAEmitter("Destroyer Cannon Shot");
				expl.Pos = fireOrigin + fireDirection * (i * 10);
				expl.Vel = fireDirection * 150;
				expl.Mass = 1000000;
				MovableMan:AddParticle(expl);
			end
			
			self.droneNoTarget = true;
			self.droneNextShot = tonumber(activity.GS["Time"]) + self.droneChargeInterval;
			self.droneCharges = self.droneCharges - 1;

			if self.droneCharges == 0 then
				activity.experienceHandler:GiveRandomExperienceReward();
				concludeEncounter = true;
				conclusionMessage = "The drone overloaded its reactor and exploded.";
			end
		end

		if self.escapeRate > 0 and not concludeEncounter then
			self.distance = self.distance + tonumber(activity.GS["PlayerVesselSpeed"]) * self.escapeRate * TimerMan.DeltaTimeSecs;
			FrameMan:SetScreenText("\nDistance: " .. math.floor(self.distance) .. "km\nDrone's range: " .. self.droneRange .. "km", 0, 0, 1500, true);

			if self.distance > self.droneRange then
				concludeEncounter = true;
				conclusionMessage = "We're out of its range. Got away!";
			end
		end
	end

	if concludeEncounter then
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = conclusionMessage;
		activity.missionBoard.saveMissionReport(activity, activity.reportData);

		self.encounterConcluded = true;
		activity.vesselData["flightDisabled"] = false;
		activity.vesselData["lifeSupportEnabled"] = true;
		activity.vesselData["dialog"] = nil;
		activity.vesselData["beamEnabled"] = true;
		activity.panels.turrets:RemoveDeployedTurrets();
	end
end

return encounter;
