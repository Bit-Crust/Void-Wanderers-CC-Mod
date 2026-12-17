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
	activity.panels.turrets:Update();

	for _, system in ipairs{
		{ panel = activity.panels.storage, enabled = self.itemStorageEnabled },
		{ panel = activity.panels.clones, enabled = self.cloneStorageEnabled },
		{ panel = activity.panels.beam, enabled = self.beamEnabled },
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
