local encounter = {};

-----------------------------------------------------------------------
--	Objective: 	Survive the impending meteors.
--	Events: 	
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("ASTEROID FIELD CREATE");

	self.asteroidTriggered = false;
	self.asteroidCount = math.random(100, 200);
	self.asteroidInterval = 1;
	self.asteroidVelocity = 5;
	self.asteroidNextTime = 0;

	local message = "We are intersecting a dense asteroid field! Advancing at current pace may damage the ship.";
	local options = { "Let's slow down.", "Full speed ahead!" };
	activity.vesselHandler:SendTransmission(message, options);
	activity.vesselHandler:GiveFocusToBridge();

	activity.vesselData["flightDisabled"] = true;
	activity.vesselData["flightAimless"] = true;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function encounter:update(activity)
	if self.encounterStartTime > tonumber(activity.GS["Time"]) then
		if tonumber(activity.GS["Time"]) % 2 == 0 then
			activity.soundHandler:MakeAlertSound(1 / math.max(self.encounterStartTime - tonumber(activity.GS["Time"]) / 3, 1));
		end
	end
	
	local variant = activity.vesselData["dialogOptionChosen"];

	if variant == 1 then
		local reaction = {"Easy does it...", "Steady as she goes..."};
		activity.vesselHandler:SendTransmission(reaction[math.random(#reaction)], {});
		
		self.asteroidInterval = 1;
		self.asteroidSpawn = 5;
		self.asteroidVelocity = 10;
		self.asteroidTriggered = true;
		self.asteroidNextTime = tonumber(activity.GS["Time"]) + 8;
		activity.vesselData["flightDisabled"] = false;
		activity.vesselData["flightAimless"] = false;

		if activity.vesselData["engines"] ~= nil then
			activity.vesselData["throttle"] = 0.2;
		end
	end

	if variant == 2 then
		local reaction = {"OOO KURWAAAAA!!", "DAVAI BLYAT!!", "OH MAN, OH GOD, OH MAN!!", "LEEROOOY JENKINNSSS!!", "GAME OVER MAN, GAME OVER!!"};
		local shipSpeed = tonumber(activity.GS["PlayerVesselSpeed"]);
		reaction = math.random(100) < shipSpeed and reaction[math.random(#reaction)] or "BRACE FOR IMPACT!!";
		activity.vesselHandler:SendTransmission(reaction, {});
		
		self.asteroidInterval = 0;
		self.asteroidSpawn = 1;
		self.asteroidVelocity = 40 + shipSpeed;
		self.asteroidTriggered = true;
		self.asteroidNextTime = tonumber(activity.GS["Time"]) + 4;
		activity.vesselData["flightDisabled"] = false;
		activity.vesselData["flightAimless"] = false;
	end
	
	if self.asteroidTriggered then
		local asteroidsRemaining = self.asteroidCount > 0;
		
		if tonumber(activity.GS["Time"]) >= self.asteroidNextTime then
			if asteroidsRemaining then
				activity.vesselData["dialogDefaultTimer"]:Reset();

				for i = 1, self.asteroidSpawn do
					local asteroid;

					if math.random() < 0.01 then
						asteroid = CreateMOSRotating("Golden Asteroid " .. math.random(0, 2), activity.ModuleName);
					else
						asteroid = CreateMOSRotating("Asteroid " .. math.random(0, 37), activity.ModuleName);
					end

					if asteroid then
						asteroid.Pos = Vector(-25, SceneMan.SceneHeight * math.random());
						asteroid.Vel = Vector(self.asteroidVelocity, 0);
						asteroid.AngularVel = math.random(-0.1, 0.1);
						MovableMan:AddParticle(asteroid);
					end

					self.asteroidCount = self.asteroidCount - 1;
					self.asteroidNextTime = tonumber(activity.GS["Time"]) + self.asteroidInterval;
				end
			end
		end

		if activity.GS["Destination"] ~= nil or not asteroidsRemaining then
			activity.reportData = {};
			activity.reportData[#activity.reportData + 1] = "Looks like we've made it through.";
			activity.missionBoard.saveMissionReport(activity, activity.reportData);

			self.encounterConcluded = true;
			activity.vesselData["flightDisabled"] = false;
			activity.vesselData["flightAimless"] = false;
			activity.vesselData["beamEnabled"] = true;
			activity.vesselData["throttle"] = 1;
			activity.vesselData["dialog"] = nil;
		end
	end
end

return encounter;
