local encounter = {};

-----------------------------------------------------------------------
--	Objective: 	Kill all invading reavers.
--	Events: 	
--
-----------------------------------------------------------------------
function encounter:create(activity)
	print("REAVERS CREATE");

	self.reaversAct = { "Reaver", "Bone Reaver" };
	self.reaversActMod = { "MirandaZoneReavers.rte", "MirandaZoneReavers.rte" };
	self.reaversLight = { "JPL 10 Auto", "K-LDP 7.7mm" };
	self.reaversLightMod = { "MirandaZoneReavers.rte", "MirandaZoneReavers.rte" };
	self.reaversHeavy = { "K-HAR 10mm", "Shrike Mdl.G", "PBL Maw" };
	self.reaversHeavyMod = { "MirandaZoneReavers.rte", "MirandaZoneReavers.rte", "MirandaZoneReavers.rte" };
	self.reaversThrown = { "M67 Grenade", "M24 Potato Masher", "Molotov Cocktail", "Scrambler" };
	self.reaversThrownMod = { "Ronin.rte", "Ronin.rte", "Ronin.rte", "Ronin.rte" };
	self.reaversInterval = 8;

	-- Pick one vessel that will contain at least one unit.
	local validVessels = {};
	for id = 1, #activity.registry.Vessel do
		local name = activity.registry.Vessel[id];
		local startUnits = math.ceil(activity.registry.VesselStartClonesCapacity[name] * 0.5 + activity.registry.VesselStartLifeSupport[name] * 0.5);
		local maxUnits = math.ceil(activity.registry.VesselMaxClonesCapacity[name] * 0.5 + activity.registry.VesselMaxLifeSupport[name] * 0.5);

		local startSpeed = activity.registry.VesselStartSpeed[name];
		local maxSpeed = activity.registry.VesselMaxSpeed[name];

		if maxUnits > 0 then
			table.insert(validVessels, {
				name = name,
				onboard = math.random(startUnits, maxUnits),
				speed = math.random(startSpeed, maxSpeed)
			});
		end
	end
	local vessel = validVessels[math.random(#validVessels)];

	-- Eat the rich! Boost difficulty based on player gold.
	self.playerGoldScalar = math.sqrt(1 + activity.economy.getPlayerGold(activity, 0) * 0.001);

	self.distance = math.random(300, 400);
	self.triggerDistance = math.random(400, 500);
	self.difficulty = math.min(activity.constants.MaxDifficulty, math.max(0, math.floor(vessel.onboard * 0.2)));
	
	local message = "";
	if self.playerGoldScalar > 25 then
		message = "The Reavers can smell your money! An incoming "
			.. vessel.name
			.. " class ship has been detected, hiding will not be easy...";
	elseif self.playerGoldScalar > 10 then
		message = "The Reavers are after our gold! An incoming "
			.. vessel.name
			.. " class ship has been detected, what should we do?";
	else
		message = "An unknown "
			.. vessel.name
			.. " class ship detected, it must be Reavers!! If we hide everything, they might think it's a dead ship.";
	end

	self.scanTimeMax = math.ceil(25 / math.sqrt(vessel.onboard));
	self.scanTime = math.random(math.min(activity.units.countActors(activity.constants.PlayerTeam) * 5 + 10, self.scanTimeMax - 1), self.scanTimeMax);

	local scene = SceneMan.Scene;

	-- Try generating if we don't have a reasonable right gate
	if not scene:HasArea("Vessel Right Gates") then
		local screenRight = Vector(SceneMan.SceneWidth, SceneMan.SceneHeight / 2);
		local path = Vector(-10000, 0);

		local strike = Vector(0, 0);
		SceneMan:CastStrengthRay(screenRight, path, 100, strike, 4, 0);

		local gates = Area("Vessel Right Gates");
		gates:AddBox(Box(strike - Vector(50, 50), 100, 100));

		scene:SetArea(gates);
	end

	local gates = scene:GetArea("Vessel Right Gates");

	local centerGates = gates:GetCenterPoint();

	self.shotCount = 0;
	for actor in MovableMan.Actors do
		if IsADoor(actor) and SceneMan:ShortestDistance(actor.Pos, centerGates, false):MagnitudeIsLessThan(actor.Radius) then
			self.shotCount = self.shotCount + 1;
		end
	end

	local screenRight = Vector(SceneMan.SceneWidth, centerGates.Y);
	self.gateDistance = SceneMan:ShortestDistance(centerGates, screenRight, false).Magnitude;

	self.attackLaunched = false;
	self.scanLaunched = false;
	self.runLaunched = false;
	self.fightSelected = false;
	self.abortChase = false;
	self.isInitialized = true;
	self.vessel = vessel;
	self.gates = gates;

	activity.vesselData["flightDisabled"] = true;
	activity.vesselData["flightAimless"] = true;

	local options = { "Fight the bastards!", "Stay low", "RUN!!!" };
	activity.vesselHandler:SendTransmission(message, options);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function encounter:update(activity)
	local vessel = self.vessel;

	if self.encounterStartTime > tonumber(activity.GS["Time"]) then
		if tonumber(activity.GS["Time"]) % 2 == 0 then
			activity.soundHandler:MakeAlertSound(1 / math.max((self.encounterStartTime - tonumber(activity.GS["Time"])) / 3, 1));
		end
	end

	local variant = activity.vesselData["dialogOptionChosen"];
	if variant == 1 then
		activity.vesselHandler:SendTransmission("BATTLE STATIONS!!!", {});
		self.fightSelected = true;
		self.runLaunched = true;
		self.runStarted = tonumber(activity.GS["Time"]);
		self.chaseTimer = Timer();
		
		activity.vesselData["flightDisabled"] = false;
	end

	if variant == 2 then
		activity.vesselHandler:SendTransmission("They are scanning us...", {});
		self.scanLaunched = true;
		self.ScanStarted = tonumber(activity.GS["Time"]);
	end

	if variant == 3 then
		activity.vesselHandler:SendTransmission("Let's pray we're faster...", {});
		self.boostTriggered = false;
		self.runLaunched = true;
		self.runStarted = tonumber(activity.GS["Time"]);
		self.chaseTimer = Timer();
		
		activity.vesselData["flightDisabled"] = false;
	end

	if self.scanLaunched == true then
		local prob = math.min(
			math.floor(
				self.playerGoldScalar
					+ activity.units.countActors(activity.constants.PlayerTeam) * math.max(self.playerGoldScalar, 5)
			),
			99
		);

		local progress = tonumber(activity.GS["Time"]) - self.ScanStarted;

		FrameMan:SetScreenText(
			"Scan progress "
				.. math.floor(progress / self.scanTimeMax * 100)
				.. "%\nProbability of being detected: "
				.. prob
				.. "%",
			0,
			0,
			1500,
			true
		);

		if tonumber(activity.GS["Time"]) >= self.ScanStarted + self.scanTime then
			if math.random(100) < prob then
				activity.vesselHandler:SendTransmission("BATTLE STATIONS!!!", {});
				self.Text = "BATTLE STATIONS!!!";
				self.Variants = {};
				activity.vesselData["dialogOptionChosen"] = 0;
				self.runLaunched = true;
				self.scanLaunched = false;
				self.runStarted = tonumber(activity.GS["Time"]);
				self.fightSelected = true;
				self.chaseTimer = Timer();
			else
				activity.reportData = {};
				activity.reportData[#activity.reportData + 1] = prob > 90 and "They must be blind..."
					or "We tricked them. Lucky we are.";
				activity.missionBoard.saveMissionReport(activity, activity.reportData);

				self.encounterConcluded = true;
				activity.vesselData["flightDisabled"] = false;
				activity.vesselData["flightAimless"] = false;
				activity.vesselData["dialog"] = nil;
				activity.vesselData["beamEnabled"] = true;
				activity.panels.turrets:RemoveDeployedTurrets();
			end
		end
	end

	if self.runLaunched == true then
		FrameMan:SetScreenText("\nDistance: " .. math.floor(self.distance) .. "km", 0, 0, 1500, true);

		if self.chaseTimer:IsPastSimMS(350) then
			if self.fightSelected then
				self.distance = self.distance - vessel.speed;
			else
				self.distance = self.distance
					- vessel.speed
					+ tonumber(activity.GS["PlayerVesselSpeed"]);
			end
			self.chaseTimer:Reset();

			-- Boost reavers if they're too far
			if not self.boostTriggered then
				if
					self.distance > self.triggerDistance
					or vessel.speed == tonumber(activity.GS["PlayerVesselSpeed"])
				then
					self.boostTriggered = true;
					vessel.speed = vessel.speed + math.floor(math.random(4) * self.playerGoldScalar);
					self.Text = (math.random() < 0.5 and "Oh crap" or "O kurwa")
						.. ", they overloaded their reactor to boost the engines!!!";

					if vessel.speed <= tonumber(activity.GS["PlayerVesselSpeed"]) then
						self.abortChase = true;
					end
				end
			end

			-- Stop chasing if it's too long
			if not self.fightSelected then
				if
					(tonumber(activity.GS["Time"]) > self.runStarted + 40 and self.distance > 150)
					or self.distance > self.triggerDistance + 100
					or self.abortChase
				then
					activity.reportData = {};
					activity.reportData[#activity.reportData + 1] = "They stopped chasing us. Lucky we are.";
					activity.missionBoard.saveMissionReport(activity, activity.reportData);

					self.encounterConcluded = true;
					activity.vesselData["flightDisabled"] = false;
					activity.vesselData["flightAimless"] = false;
					activity.vesselData["dialog"] = nil;
					activity.vesselData["beamEnabled"] = true;
					activity.panels.turrets:RemoveDeployedTurrets();
				end
			end

			if self.distance <= 0 then
				self.attackLaunched = true;
				self.runLaunched = false;
				self.NextAttackTime = tonumber(activity.GS["Time"]);

				--Deploy turrets
				activity.panels.turrets:DeployTurrets();

				-- Disable consoles
				activity.panels.storage:Destroy();
				activity.panels.beam:Destroy();
				activity.panels.turrets:Destroy();
			end
		end
	end

	if self.attackLaunched then
		if tonumber(activity.GS["Time"]) % 10 == 0 and vessel.onboard > 0 then
			FrameMan:SetScreenText("Remaining Reavers: " .. vessel.onboard, 0, 0, 1500, true);
		end
		local centerGates = self.gates:GetCenterPoint();
		if tonumber(activity.GS["Time"]) >= self.NextAttackTime then
			self.NextAttackTime = tonumber(activity.GS["Time"]) + self.reaversInterval;

			-- Create assault bot
			if MovableMan:GetMOIDCount() < activity.constants.MOIDLimit and vessel.onboard > 0 then
				local rocket = CreateACRocket("Reaver Rocklet");
				if rocket then
					rocket.HFlipped = rocket.RandomEncounterDir == 1;
					rocket.Pos = Vector(
						SceneMan.SceneWidth + 1,
						centerGates.Y + math.random(rocket.Radius * RangeRand(-1, 1))
					);
					rocket.Vel = Vector(-math.random(8, 16), 0);
					rocket.RotAngle = math.pi * 0.49;

					rocket.Team = activity.constants.CPUTeam;
					rocket.AIMode = Actor.AIMODE_DELIVER;
					rocket.Health = math.random(33, 66);

					for i = 1, 2 do
						if vessel.onboard > 0 then
							local r1 = math.random(#self.reaversAct);
							local r2 = math.random(#self.reaversLight);
							local r3 = math.random(#self.reaversHeavy);
							local r4 = math.random(#self.reaversThrown);

							local actor = CreateAHuman(
								self.reaversAct[r1],
								self.reaversActMod[r1]
							);
							if actor then
								actor.Team = activity.constants.CPUTeam;
								actor.RotAngle = rocket.RotAngle;
								actor.HFlipped = rocket.HFlipped;
								actor.Jetpack.JetTimeTotal = actor.Jetpack.JetTimeTotal * 3;

								if math.random() < 0.3 then
									if math.random() < 0.5 then
										local arm = CreateArm("Base.rte/Brainbot Arm FG");
										if actor.FGArm then
											arm.ParentOffset = actor.FGArm.ParentOffset;
										end
										arm:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
										arm:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Arm");
										actor.FGArm = arm;
									else
										local arm = CreateArm("Base.rte/Brainbot Arm BG");
										if actor.BGArm then
											arm.ParentOffset = actor.BGArm.ParentOffset;
										end
										arm:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
										arm:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Arm");
										actor.BGArm = arm;
									end
								end
								if math.random() < 0.3 then
									if math.random() < 0.5 then
										local leg = CreateLeg("Base.rte/Brainbot Leg FG");
										if actor.FGLeg then
											leg.ParentOffset = actor.FGLeg.ParentOffset;
										end
										leg:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
										leg:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Leg");
										actor.FGLeg = leg;
									else
										local leg = CreateLeg("Base.rte/Brainbot Leg BG");
										if actor.BGLeg then
											leg.ParentOffset = actor.BGLeg.ParentOffset;
										end
										leg:AddScript("VoidWanderers.rte/Devices/Prosthetics/Salvage.lua");
										leg:SetStringValue("SalvageDevice", "VoidWanderers.rte/Prosthetic Leg");
										actor.BGLeg = leg;
									end
								end

								local itm;

								if math.random() < 0.01 then
									itm = CreateHDFirearm(
										math.random() < 0.3 and "Lazor Rifle" or "YAK-4700",
										activity.ModuleName
									);
								else
									itm = CreateHDFirearm(
										self.reaversHeavy[r3],
										self.reaversHeavyMod[r3]
									);
								end
								if itm then
									actor:AddInventoryItem(itm);
								end

								itm = CreateHDFirearm(
									self.reaversLight[r2],
									self.reaversLightMod[r2]
								);
								if itm then
									actor:AddInventoryItem(itm);
								end
								itm = math.random() < 0.1 and CreateTDExplosive("Timed Explosive", "Coalition.rte")
									or CreateTDExplosive(
										self.reaversThrown[r4],
										self.reaversThrownMod[r4]
									);
								if itm then
									actor:AddInventoryItem(itm);
								end

								rocket:AddInventoryItem(actor);
								vessel.onboard = vessel.onboard - 1;
							end
						end
					end

					MovableMan:AddActor(rocket);

					-- Shoot rockets at doors
					if self.shotCount > 0 then
						local startPos = rocket.Pos + Vector(0, rocket.Radius * (math.random() < 0.5 and -1 or 1));
						local findMO = MovableMan:GetMOFromID(
							SceneMan:CastMORay(
								startPos,
								Vector(-(50 + self.gateDistance), 0),
								rocket.ID,
								activity.constants.CPUTeam,
								rte.grassID,
								true,
								5
							)
						);

						if findMO and findMO:GetRootParent().ClassName == "ADoor" then
							local expl = CreateAEmitter("Reaver RPG");
							expl.Team = activity.constants.CPUTeam;
							expl.IgnoresTeamHits = true;
							expl.Pos = startPos;
							expl.LifeTime = self.gateDistance;
							expl.Vel.X = -math.random(40, 45);
							expl.RotAngle = expl.Vel.AbsRadAngle;
							MovableMan:AddParticle(expl);
							self.shotCount = self.shotCount - 1;
						end
					end

					self.Rocket = MOHandle(rocket);
				end
			end
		end

		if self.Rocket then
			local rocket = self.Rocket:actor();

			if rocket then
				local empty = rocket:IsInventoryEmpty();
				local boundsDist = self.gateDistance * 0.8 - 150;
				if
					(
						activity.vesselData["ship"]:IsInside(rocket.Pos)
						or not (rocket.Pos.X > SceneMan.SceneWidth - boundsDist or rocket.Pos.X < boundsDist)
					) and not empty
				then
					rocket:OpenHatch();
				end
				--if rocket.MainEngine then rocket.MainEngine:EnableEmission(true) end
				local cont = rocket:GetController();

				cont:SetState(Controller.MOVE_DOWN, empty or rocket.Vel.X * -1 > 20);
				cont:SetState(Controller.MOVE_UP, not empty and rocket.Vel.X * -1 < 10);
				cont:SetState(Controller.MOVE_RIGHT, false);

				local healthFactor = 1 - math.max(rocket.Health / rocket.MaxHealth, 0) * 0.5;
				if empty then
					cont:SetState(Controller.MOVE_LEFT, true);
				else
					rocket.Vel = Vector(rocket.Vel.X, rocket.Vel.Y * healthFactor);
					rocket.AngularVel = rocket.AngularVel * healthFactor;

					cont:SetState(Controller.MOVE_LEFT, false);
				end

				local futurePos = rocket.Pos + rocket.Vel * rte.PxTravelledPerFrame;
				if self.gates and self.gates:IsInside(rocket.Pos) then
					rocket.Health = rocket.Health - 1;
				elseif not SceneMan:IsWithinBounds(futurePos.X, futurePos.Y, 100) and math.random() > healthFactor then
					-- The rocket made it to safety, add an extra Reaver
					vessel.onboard = vessel.onboard + 1;
					rocket.ToDelete = true;
				end
			else
				self.Rocket = nil;
			end
		end

		-- Check winning conditions
		if
			vessel.onboard <= 0
			and self.Rocket == nil
			and activity.units.countActors(activity.constants.CPUTeam) == 0
		then
			activity.reportData = {};
			activity.reportData[#activity.reportData + 1] = "Those were the last of them.";

			activity.experienceHandler:GiveRandomExperienceReward(self.difficulty);
			

			-- Finish encounter
			self.encounterConcluded = true;
			activity.vesselData["flightDisabled"] = false;
			activity.vesselData["flightAimless"] = false;
			activity.vesselData["dialog"] = nil;
			activity.vesselData["beamEnabled"] = true;
			activity.panels.turrets:RemoveDeployedTurrets();
			activity.missionBoard.saveMissionReport(activity, activity.reportData);
			-- Rebuild destroyed consoles
			activity.panels.storage:Create();
			--activity.panels.clones:Create()
			activity.panels.beam:Create();
			activity.panels.turrets:Create();
		else
			for actor in MovableMan.Actors do
				local boundsDist = self.gateDistance - actor.IndividualRadius;
				--Reavers in danger of flying out of bounds
				if actor.Team == activity.constants.CPUTeam and IsAHuman(actor) and not activity.vesselData["ship"]:IsInside(actor.Pos) then --(actor.Pos.X > SceneMan.SceneWidth - boundsDist or actor.Pos.X < boundsDist) then
					local active = actor.Status < Actor.INACTIVE;
					if active then
						actor.Status = Actor.UNSTABLE;
					end
					if active and actor.Age < 6000 then
						actor.Status = Actor.UNSTABLE;
						actor.HFlipped = true;
						actor.AngularVel = actor.AngularVel
							+ math.sin(actor.RotAngle - math.pi * 0.5 * actor.FlipFactor)
								/ (1 + math.abs(actor.AngularVel));
						if (actor.Vel.X + actor.PrevVel.X) * actor.FlipFactor < 5 then
							actor:GetController():SetState(Controller.BODY_JUMP, true);
							actor.Vel.Y = actor.Vel.Y + (centerGates.Y - actor.Pos.Y) / (250 + actor.Vel.Magnitude * 25);
						end
						boundsDist = boundsDist * 0.5;
						if
							(
								actor.Pos.X > SceneMan.SceneWidth - boundsDist
								or actor.Pos.X < boundsDist
								or actor.Age > 1500
							) and not actor:NumberValueExists("GrapplingReaver")
						then
							local grapple = CreateMOSRotating("Reaver Grapple Hook");
							grapple.Pos = actor.Pos;
							grapple.Sharpness = actor.ID;
							grapple.Team = actor.Team;
							grapple.Vel = actor.Vel * 0.5
								+ SceneMan
									:ShortestDistance(actor.Pos, centerGates, true)
									:RadRotate(RangeRand(-0.2, 0.2))
									:SetMagnitude(30);
							grapple.RotAngle = grapple.Vel.AbsRadAngle;
							MovableMan:AddParticle(grapple);
							actor:SetNumberValue("GrapplingReaver", 1);

							actor.Vel.Y = actor.Vel.Y * 0.5;
							actor.AngularVel = actor.AngularVel * 0.5;
							actor.HFlipped = true;
							actor.AIMode = Actor.AIMODE_GOTO;
							actor:AddAIMOWaypoint(
								activity:GetPlayerBrain(Activity.PLAYER_1) or activity:GetPlayerBrain(Activity.PLAYER_2)
							);
						end
					else
						actor.AngularVel = actor.AngularVel
							- 1 / (1 + math.abs(actor.AngularVel) / (1 + actor.Vel.Magnitude));
					end
				end
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function encounter:save(activity, saved)
	saved.Rocket = self.Rocket and self.Rocket.tag;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function encounter:hydrate(activity)
	self.Rocket = self.Rocket and MOHandle(self.Rocket);
end

return encounter;
