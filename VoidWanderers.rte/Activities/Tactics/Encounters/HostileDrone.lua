local encounter = {};

-----------------------------------------------------------------------
--	Objective: 	Do not die, optionally investigate.
--	Events: 	This is gonna mess you up.
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("HOSTILE DRONE ENCOUNTER CREATE");
	self.droneAlerted = false;
	self.droneCharges = math.max(10 - math.floor(tonumber(activity.GS["PlayerVesselSpeed"]) * 0.1 + 0.5), 1);
	self.droneShotsFired = 0;
	self.droneShotInterval = 0;
	self.droneChargeInterval = 3;
	self.droneNoTarget = true;
	self.droneSourcePos = Vector(SceneMan.SceneWidth / 2 + math.random(-200, 200), SceneMan.SceneHeight / 2 + 1000 * (1 - 2 * math.random(0, 1)));
	self.droneInitialVelocity = Vector(1 / 3, math.random() * 1 / 2 / 3);
	self.droneTargetPos = nil;
	self.droneTargetAngle = nil;
	self.droneTargetImpactZone = nil;
	self.droneNextShot = 0;
	self.encounterStage = 0;

	local message = "We have detected a pre-historic assault drone is floating nearby. We don't know if it is dead or not.";
	local options = {"Initiate evasive maneuvers!", "Just ignore the damn thing.", "Get closer. Why not?"};
	activity.vesselHandler:SendTransmission(message, options);
	activity.vesselHandler:GiveFocusToBridge();
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function encounter:update(activity)
	local concludeEncounter = false;
	local conclusionMessage = "";

	if self.encounterStage == 0 then
		local variant = activity.vesselData["dialogOptionChosen"];

		if variant == 1 then
			if math.random(50) < tonumber(activity.GS["PlayerVesselSpeed"]) then
				concludeEncounter = true;
				conclusionMessage = "Got away safely!";
			elseif math.random(2) == 1 then
				local message = "The drone is charging its weapons, move units deeper inside the ship!";
				activity.vesselHandler:SendTransmission(message, {});
				self.droneAlerted = true;
				self.droneNextShot = tonumber(activity.GS["Time"]) + 18;
			else
				concludeEncounter = true;
				conclusionMessage = "Looks like it was dead after all.";
			end
		end
	
		if variant == 2 then
			if math.random(2) == 1 then
				local message = "Shit, its readying its weapons! Move deeper inside the ship! INCOMING!";
				activity.vesselHandler:SendTransmission(message, {});
			
				self.droneAlerted = true;
				self.droneNextShot = tonumber(activity.GS["Time"]) + 6;
				self.droneCharges = self.droneCharges + 1;
			else
				concludeEncounter = true;
				conclusionMessage = "Looks like it could not detect us. Phew...";
			end
		end
	
		if variant == 3 then
			local message = "Really done it now! Its readying its weapons! Move deeper inside the ship!";
			activity.vesselHandler:SendTransmission(message, {});
			
			self.droneAlerted = true;
			self.droneNextShot = tonumber(activity.GS["Time"]) + 4;
			self.droneCharges = self.droneCharges + 4;
		end
	end
	
	if self.droneNoTarget then
		local actorTable = {};
		
		for actor in MovableMan.Actors do
			if activity.units.isCommonUnit(actor) and actor.Team == activity.constants.PlayerTeam then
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
		self.droneTargetAngle = (t - self.droneSourcePos).AbsRadAngle;
		self.droneTargetImpactZone = Vector();
		
		local lastgood = Vector();
		local pos = Vector();
		
		for rds = 1, 5000, 50 do
			pos = self.droneTargetPos + Vector(-math.cos(self.droneTargetAngle) * rds, -math.sin(self.droneTargetAngle) * rds);
			if pos.X < 10 or pos.Y < 10 or pos.X > SceneMan.Scene.Width - 10 or pos.Y > SceneMan.Scene.Height - 10 then
				break;
			else
				self.fireOrigin = pos;
			end
		end
		
		SceneMan:CastStrengthRay(self.fireOrigin, self.droneTargetPos - self.fireOrigin, 10, self.droneTargetImpactZone, 6, -1, true);
		self.droneNoTarget = false;
	end
	
	if self.droneAlerted then
		self.droneSourcePos = self.droneSourcePos + self.droneInitialVelocity;	
		self.droneTargetAngle = (self.droneTargetPos - self.droneSourcePos).AbsRadAngle;

		if tonumber(activity.GS["Time"]) > self.droneNextShot - self.droneChargeInterval then
			for i = self.droneShotsFired , 2 do
				local a = self.droneTargetAngle;
				activity:AddObjectivePoint("DANGER!!!", self.droneTargetImpactZone + Vector(-math.cos(a + math.pi) * (i * 50), -math.sin(a + math.pi) * (i * 50)) , activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
			end
		end
		
		if tonumber(activity.GS["Time"]) >= self.droneNextShot then
			local a = self.droneTargetAngle;
	
			for i = 1, 25 do
				local expl = CreateAEmitter("Destroyer Cannon Shot");
				expl.Pos = self.fireOrigin + Vector(-math.cos(a + math.pi) * (i * 10), -math.sin(a + math.pi) * (i * 10));
				
				expl.Vel = Vector(-math.cos(a + math.pi) * 150, -math.sin(a + math.pi) * 150);
				expl.Mass = 1000000;
				MovableMan:AddParticle(expl);
			end
			
			self.droneShotsFired = self.droneShotsFired + 1;
			
			if self.droneShotsFired == 1 then
				self.droneShotsFired = 0;
				self.droneNoTarget = true;
				self.droneCharges = self.droneCharges - 1;
				
				if self.droneCharges == 0 then
					activity.experienceHandler:GiveRandomExperienceReward();
					concludeEncounter = true;
					conclusionMessage = "The drone overloaded its reactor and exploded.";
				end
				
				self.droneNextShot = tonumber(activity.GS["Time"]) + self.droneChargeInterval;
			else
				self.droneNextShot = tonumber(activity.GS["Time"]);
			end
		end
	end

	if concludeEncounter then
		-- Report conclusion
		activity.reportData = {};
		activity.reportData[#activity.reportData + 1] = conclusionMessage;
		activity.missionBoard.saveMissionReport(activity, activity.reportData);

		-- Finish encounter
		self.encounterConcluded = true;
		activity.vesselData["flightDisabled"] = false;
		activity.vesselData["flightAimless"] = false;
		activity.vesselData["lifeSupportEnabled"] = true;
		activity.vesselData["dialog"] = nil;
		activity.vesselData["beamEnabled"] = true;
		activity.panels.turrets:RemoveDeployedTurrets();
	end
end

return encounter;
