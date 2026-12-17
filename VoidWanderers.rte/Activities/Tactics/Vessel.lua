local vessel = {};

--Its own set of the scene's points, by which several vessels in one scene are told apart.
function vessel:systemCenters(activity, pointType)
	return activity.sceneAreas.centers(activity.sceneData, activity.sceneAreas.pointAreaName("Systems", self.set, pointType));
end

function vessel:systemCorners(activity, pointType)
	return activity.sceneAreas.corners(activity.sceneData, activity.sceneAreas.pointAreaName("Systems", self.set, pointType));
end

function vessel:create(activity)
	self:findAreas(activity);

	self.artificialGravity = Vector(0, rte.PxTravelledPerFrame / (1 + SceneMan.Scene.GlobalAcc.Y));
	self:restoreSystems();

	self.engines = {};

	for i, position in ipairs(self:systemCenters(activity, "Engine")) do
		local engine = CreateAEmitter("Vessel Main Thruster");
		engine.Pos = position;
		engine.Throttle = self.throttle;
		engine:EnableEmission(true);
		MovableMan:AddParticle(engine);
		self.engines[i] = MOHandle(engine);
	end
end

function vessel:findAreas(activity)
	local function find(groupName, pointType)
		return activity.sceneAreas.unsavedArea(activity.sceneData, activity.sceneAreas.pointAreaName(groupName, self.set, pointType));
	end

	self.interior = find("Vessel", "Interior");
	self.spaceDeck = find("Vessel", "Space Deck");
	self.beamArea = find("Systems", "Beam Box");
end

function vessel:restoreSystems()
	self.throttle = self.team == Activity.TEAM_1 and 1 or 0;
	self.flightDisabled = false;
	self.lifeSupportEnabled = true;
	self.beamEnabled = true;
	self.itemStorageEnabled = true;
	self.cloneStorageEnabled = true;
end

function vessel:update(activity)
	if self.team == Activity.TEAM_1 then
		self:updatePanels(activity);
	end

	self:updateEngines(activity);
	self:updateLifeSupport(activity);
	self:updateGravity(activity);
	self:updateSpacewalks(activity);
end

function vessel:updatePanels(activity)
	activity.panels.ship:Update();

	for _, system in ipairs{
		{ panel = activity.panels.storage, enabled = self.itemStorageEnabled },
		{ panel = activity.panels.clones, enabled = self.cloneStorageEnabled },
	} do
		if system.enabled then
			if not system.panel.actor then
				system.panel:Create();
			end

			system.panel:Update();
		elseif system.panel.actor then
			system.panel:Destroy();
		end
	end
end

--Who is on the landing deck, and whether they can be beamed down to the location.
function vessel:surveyBeam(activity)
	local survey = { units = {}, brains = 0, limit = tonumber(activity.GS["PlayerVesselCommunication"]), canDeploy = false };
	local location = activity.registry.locations[activity.GS["Location"]];

	for actor in MovableMan.Actors do
		if (IsAHuman(actor) or IsACrab(actor)) and actor.Team == Activity.TEAM_1 and actor.GetsHitByMOs and self.beamArea:IsInside(actor.Pos) then
			table.insert(survey.units, actor);

			if activity.units.isAnyBrain(actor) then
				survey.brains = survey.brains + 1;
			end
		end
	end

	if not self.beamEnabled then
		survey.status = "THE BEAM IS DOWN";
	elseif survey.brains > 0 and survey.brains < activity.units.countLivingPlayers(activity) then
		survey.status = "ALL BRAINS MUST BE ON THE LANDING DECK";
	elseif not location then
		survey.status = "CAN'T DEPLOY UNITS INTO SPACE";
	elseif not activity.locations.canDeploy(activity, activity.GS["Location"]) then
		survey.status = "CAN'T DEPLOY TO " .. location.name:upper();
	elseif survey.brains == 0 and #survey.units > survey.limit then
		survey.status = "TOO MANY UNITS";
	elseif #survey.units == 0 then
		survey.status = "NO UNITS ON THE LANDING DECK";
	else
		survey.status = "DEPLOY AWAY TEAM ON " .. location.name:upper();
		survey.canDeploy = true;
	end

	return survey;
end

function vessel:highlightBeam(activity, survey)
	for _, actor in ipairs(survey.units) do
		local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
		part.Pos = actor.Pos + Vector(0, actor.IndividualRadius * 0.5) + Vector(actor.IndividualRadius * RangeRand(0, 1.25), 0):RadRotate(RangeRand(-math.pi, math.pi));
		MovableMan:AddParticle(part);
	end

	local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
	part.Pos = self.beamArea:GetRandomPoint();
	part.Vel = part.Vel * 0.5;
	MovableMan:AddParticle(part);

	activity:AddObjectivePoint("LANDING DECK", self.beamArea:GetCenterPoint(), Activity.TEAM_1, GameActivity.ARROWDOWN);
end

--Stores what items fit, and sends whoever is on the landing deck down, the living and the dead, leaving the rest aboard.
function vessel:beamDown(activity, survey)
	local storageCapacity = tonumber(activity.GS["PlayerVesselStorageCapacity"]);
	local items = {};

	for item in MovableMan.Items do
		if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable then
			table.insert(items, item);
		end
	end

	for _, item in ipairs(items) do
		if activity.storage.countUsedStorageInArray(activity.StorageItems) < storageCapacity then
			activity.storage.putItemToStorageArray(activity.StorageItems, item.PresetName, item.ClassName, item.ModuleName);
			activity.storage.storeSceneItem(activity, item);
		else
			break;
		end
	end

	activity.storage.clearDeployed(activity);
	activity.storage.clearOnboard(activity);

	local deployed = {};
	local onboard = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.Particles } do for actor in set do
		if actor.GetsHitByMOs and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") and actor.Team == Activity.TEAM_1 then
			table.insert(self.beamArea:IsInside(actor.Pos) and deployed or onboard, ToActor(actor));
		end
	end end

	activity.deploymentToSerialize = deployed;
	activity.onboardToSerialize = onboard;

	activity.GS["BrainsOnMission"] = survey.brains == activity.units.countLivingPlayers(activity) and "True" or "False";
	activity.GS["Mode"] = "Mission";
	activity.GS["Scene"] = activity.GS["Location"];

	for _, panel in pairs(activity.panels) do
		panel:Destroy();
	end

	activity.sceneToLaunch = activity.GS["Scene"];
	activity.modeToLaunch = "Tactics";
end

--The player's turret mounts are kept by the campaign, as the vessel is made anew with each scene. One without a place is given any.
function vessel:turretMount(activity, mount)
	local x = tonumber(activity.GS["Actors - Turret" .. mount .. "X"]);
	local y = tonumber(activity.GS["Actors - Turret" .. mount .. "Y"]);

	if x and y then
		return Vector(x, y);
	end

	local pos = activity.spawning.findFreePoint(self.interior, activity.constants.UnitClearance);
	self:moveTurretMount(activity, mount, pos);

	return pos;
end

function vessel:moveTurretMount(activity, mount, pos)
	activity.GS["Actors - Turret" .. mount .. "X"] = math.floor(pos.X);
	activity.GS["Actors - Turret" .. mount .. "Y"] = math.floor(pos.Y);
end

--Puts the stored turret on the mount, or with none takes the mounted one back into storage if there is room for it.
function vessel:mountTurret(activity, mount, turret)
	local key = "DeployedTurret" .. mount;
	local mounted = activity.GS[key .. "Preset"];
	local stored = activity.Turrets;

	if turret and turret.Count == 0 then
		return;
	elseif not turret and (not mounted or activity.storage.sumCountsInArray(stored) >= tonumber(activity.GS["PlayerVesselTurretStorage"])) then
		return;
	end

	if mounted then
		activity.storage.putTurretToStorageArray(stored, mounted, activity.GS[key .. "Class"], activity.GS[key .. "Module"]);
	end

	if turret then
		turret.Count = turret.Count - 1;
	end

	activity.GS[key .. "Preset"] = turret and turret.Preset;
	activity.GS[key .. "Class"] = turret and turret.Class;
	activity.GS[key .. "Module"] = turret and turret.Module;
	activity.storage.setTurretsArray(activity, stored);
end

function vessel:turretsManned(activity)
	for mount = 1, tonumber(activity.GS["PlayerVesselTurrets"]) do
		if activity.GS["DeployedTurret" .. mount .. "Handle"] then
			return true;
		end
	end

	return false;
end

--Mans the mounted turrets for a fight aboard, each facing the longer way it can see.
function vessel:deployTurrets(activity)
	for mount = 1, tonumber(activity.GS["PlayerVesselTurrets"]) do
		local key = "DeployedTurret" .. mount;
		local preset = activity.GS[key .. "Preset"];

		if preset and not activity.GS[key .. "Handle"] then
			local actor = activity.spawning.makeActor(activity, activity.GS[key .. "Class"], preset, activity.GS[key .. "Module"]);

			if actor then
				actor.Team = Activity.TEAM_1;
				actor.Pos = self:turretMount(activity, mount);
				actor.AIMode = Actor.AIMODE_SENTRY;
				activity.units.setAlly(actor, true);

				local leftSpace = SceneMan:CastObstacleRay(actor.Pos, Vector(-100, 0), Vector(), Vector(), actor.ID, actor.Team, rte.doorID, 5);
				local rightSpace = SceneMan:CastObstacleRay(actor.Pos, Vector(100, 0), Vector(), Vector(), actor.ID, actor.Team, rte.doorID, 5);

				if leftSpace < 0 and rightSpace < 0 then
					actor.HFlipped = math.random() < 0.5;
				elseif leftSpace < 0 or rightSpace < 0 then
					actor.HFlipped = leftSpace < 0;
				else
					actor.HFlipped = leftSpace > rightSpace;
				end

				activity.GS[key .. "Handle"] = MOHandle(actor).tag;
				MovableMan:AddActor(actor);
			else
				print("Can't create turret " .. preset .. " of class " .. tostring(activity.GS[key .. "Class"]) .. " from module " .. tostring(activity.GS[key .. "Module"]));
			end
		end
	end
end

--Takes the manned turrets back onto their mounts; those destroyed are lost.
function vessel:stowTurrets(activity)
	for mount = 1, tonumber(activity.GS["PlayerVesselTurrets"]) do
		local key = "DeployedTurret" .. mount;
		local tag = activity.GS[key .. "Handle"];

		if tag then
			local actor = MOHandle(tag):actor();

			if actor then
				actor.ToDelete = true;
			else
				activity.GS[key .. "Preset"] = nil;
				activity.GS[key .. "Class"] = nil;
				activity.GS[key .. "Module"] = nil;
			end

			activity.GS[key .. "Handle"] = nil;
		end
	end
end

--How fast the vessel is going, which is nothing unless the player's ship is on its way somewhere.
function vessel:speed(activity)
	local underWay = self.team == Activity.TEAM_1 and activity.GS["Destination"] ~= nil and not self.flightDisabled;

	return underWay and tonumber(activity.GS["PlayerVesselSpeed"]) or 0;
end

function vessel:updateEngines(activity)
	local speed = self:speed(activity);

	for i, handle in ipairs(self.engines) do
		local engine = handle();

		if engine then
			engine:EnableEmission(speed > 0);
			engine.Throttle = self.throttle;
		end
	end

	local acceleration = 0.1;
	local targetVel = -math.ceil(speed / 5) + 0.2;
	for background in SceneMan.Scene.BackgroundLayers do
		local scroll = background.AutoScrollStepX * (self.team == Activity.TEAM_1 and 1 or 0);
		background.AutoScrollStepX = scroll + math.min(acceleration, math.max(-acceleration, targetVel - scroll));
	end
end

function vessel:updateLifeSupport(activity)
	local isPlayers = self.team == Activity.TEAM_1;
	local overCrowd = activity.units.countActors(Activity.TEAM_1) - tonumber(activity.GS["PlayerVesselLifeSupport"]);

	if isPlayers and overCrowd > 0 then
		local text = "LIFE SUPPORT OVERLOADED\nSTORE OR DUMP " .. overCrowd .. (overCrowd == 1 and " BODY" or " BODIES");

		activity.drawing.showScreenText(text);

		activity.soundHandler:MakeAlertSound(0.25);
	end

	for actor in MovableMan.Actors do
		local sentient = actor.ClassName == "AHuman" or actor.ClassName == "ACrab";

		if sentient then
			local ourTeam = actor.Team == self.team;
			local spaceWalking = not self.interior:IsInside(actor.Pos) and not (self.spaceDeck and self.spaceDeck:IsInside(actor.Pos));

			if (isPlayers and overCrowd > 0) or spaceWalking then
				actor.Health = actor.Health - 1 / math.sqrt(1 + math.abs(actor.Mass + actor.Material.StructuralIntegrity));

				if spaceWalking and ourTeam and isPlayers then
					if not self.flyPhase then
						self.flyPhase = {};
					end

					self.flyPhase[#self.flyPhase] = { actor };
				end
			else
				if actor.Health > 0 and actor.Health < actor.MaxHealth and ourTeam and isPlayers and self.lifeSupportEnabled then
					actor.Health = math.min(actor.Health + 0.1, actor.MaxHealth);
				end
			end
		end
	end
end

function vessel:updateGravity(activity)
	local speed = self:speed(activity);
	local coll = { MovableMan.Actors, MovableMan.Items };

	for i = 1, #coll do
		for mo in coll[i] do
			if mo.PinStrength == 0 then
				local inShip = self.interior:IsInside(mo.Pos);
				local onDeck = self.spaceDeck and self.spaceDeck:IsInside(mo.Pos);
				local artGrav = self.artificialGravity * mo.GlobalAccScalar;

				if artGrav then
					if inShip then
						mo.Vel = mo.Vel + artGrav;
					elseif onDeck then
						mo.Vel = mo.Vel + artGrav / 2;
					end
				end

				if speed > 0 then
					if false and IsAHuman(mo) then
						local actor = ToAHuman(mo);
						local stillness = 1 / (1 + (actor.Vel.Magnitude + math.abs(actor.AngularVel) * 0.1) * 0.1);
						if actor.Team ~= Activity.TEAM_1 then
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
									targetAngle = math.pi * 0.5;
								end

								if controller:IsState(Controller.BODY_JUMP) then
									actor.Vel = actor.Vel
										+ Vector(0, -moveSpeed * 0.5)
										+ Vector(moveSpeed * 0.5, 0):RadRotate(actor:GetAimAngle(true));
								elseif controller:IsState(Controller.BODY_CROUCH) then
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

function vessel:updateSpacewalks(activity)
	if self.flyPhase then
		for i, phase in ipairs(self.flyPhase) do
			if IsActor(phase[1]) then
				local dir = Vector(
					phase[1].Pos.X - SceneMan.SceneWidth * 0.5,
					phase[1].Pos.Y - SceneMan.SceneHeight * 0.5
				);
				if self.interior:IsInside(phase[1].Pos) then
					if #phase == 5 and dir.X * phase[2] > 0 then
						if phase[1]:NumberValueExists("VW_Veterancy") then
							phase[1].GoldCarried = phase[1].GoldCarried + math.floor(phase[1].Health);
						else
							activity.experienceHandler:GiveXP(phase[1], activity.units.veterancyThresholds[1]);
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
end

--The areas are made anew from the scene's points each time.
function vessel:save(activity, saved)
	saved.interior = nil;
	saved.spaceDeck = nil;
	saved.beamArea = nil;
	saved.flyPhase = nil;
	saved.engines = {};

	for i, engine in ipairs(self.engines) do
		saved.engines[i] = engine.tag;
	end
end

function vessel:hydrate(activity)
	self:findAreas(activity);

	for i, tag in ipairs(self.engines) do
		self.engines[i] = MOHandle(tag);
	end
end

return vessel;
