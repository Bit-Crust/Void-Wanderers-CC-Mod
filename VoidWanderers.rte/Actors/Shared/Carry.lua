--Objects are kept by UniqueID, which a deleted object gives up before the next takes its memory. One that Lua holds, or that a
--craft has taken aboard, keeps it while out of the scene.
local function findInScene(id)
	local object = id and MovableMan:FindObjectByUniqueID(id);

	if not (object and MovableMan:ValidMO(object:GetRootParent())) or object.ToDelete then
		return nil;
	end

	local cast = _G["To" .. object.ClassName];
	return cast and cast(object) or object;
end

--TODO: For the next release, have the engine tell a jump from a jetpack. Both are an AEJetpack, and mostly of the same JetpackType, but
--a jump has next to no mass and the blank 3x3 sprite. Some real jetpacks lack one or the other, never both.
local function wearsJetpack(human)
	local jetpack = human.Jetpack;
	return jetpack ~= nil and (jetpack.Mass >= 0.1 or jetpack:GetSpriteWidth() > 3);
end

local function canCarry(self, object)
	if not IsActor(object) or IsACrab(object) or object.Status ~= Actor.STABLE then
		return true;
	end

	if not IsAHuman(object) then
		return false;
	end

	if not object.FGLeg and not object.BGLeg then
		return true;
	end

	return not object:IsPlayerControlled() and (object.Mass <= self.maxConsciousCarryMass or not wearsJetpack(object));
end

function Create(self)
	self.maxConsciousCarryMass = 100;
	self.carriedID = nil;
	self.standinPresetName = nil;
	self.inReachID = nil;
	self.standinThrownID = nil;
	self.thrownID = nil;
	self.tossVec = nil;
end

function Update(self)
	local armToUse = self.FGArm or self.BGArm;
	local carried = findInScene(self.carriedID);

	if
		carried
		and IsMOSRotating(carried)
		and self.Status == Actor.STABLE
		and armToUse
		and self.EquippedItem and IsThrownDevice(self.EquippedItem)
		and self.EquippedItem.PresetName == self.standinPresetName
		and canCarry(self, carried)
	then
		--TODO: Transfer impulse forces?
		carried:NotResting();
		carried.Pos = armToUse.HandPos;
		carried.RotAngle = math.sin(armToUse.RotAngle) * (1 - self.SharpAimProgress);
		carried.AngularVel = self.AngularVel;
		carried.Vel = self.Vel;
		carried.HFlipped = self.HFlipped;
		self.EquippedItem.Mass = carried.Mass;
		carried:SetWhichMOToNotHit(self, 10);
		self:SetWhichMOToNotHit(carried, 10);

		if self:GetController():IsState(Controller.WEAPON_FIRE) then
			local standin = ToThrownDevice(self.EquippedItem);
			self.standinThrownID = standin.UniqueID;
			self.thrownID = carried.UniqueID;
			local maxThrowVel = standin:GetCalculatedMaxThrowVelIncludingArmThrowStrength();
			local minThrowVel = standin.MinThrowVel ~= 0 and standin.MinThrowVel or (maxThrowVel / 5);
			self.tossVec = Vector(minThrowVel + (maxThrowVel - minThrowVel) * self.ThrowProgress, 0.5 * NormalRand()):RadRotate(self:GetAimAngle(true));
		end

		if self:GetController():IsState(Controller.WEAPON_DROP) then
			local tossVec = Vector(
				1.0
					+ math.sqrt(math.abs(armToUse.ThrowStrength) - self.AngularVel * 0.5 * self.FlipFactor)
						/ math.sqrt(math.abs(carried.Mass) + 1.0),
				RangeRand(-1, 1)
			):RadRotate(self:GetAimAngle(true));

			carried.Vel = self.Vel * 0.5 + tossVec;
			carried.AngularVel = self.AngularVel * 0.5 + 3.0 * RangeRand(-1, 1);

			armToUse.HandPos = armToUse.HandPos + tossVec;
			carried.Pos = armToUse.HandPos;

			self:RemoveInventoryItem(self.standinPresetName);
		end
	else
		if self.standinPresetName then
			self:RemoveInventoryItem(self.standinPresetName);

			if self.EquippedItem and self.EquippedItem.PresetName == self.standinPresetName then
				self.EquippedItem.ToDelete = true;
			end

			self.standinPresetName = nil;
			self:SetWhichMOToNotHit(nil, -1);
		end

		self.carriedID = nil;

		if self:IsPlayerControlled() and self.Status == Actor.STABLE then
			if self.ItemInReach then
				self.inReachID = nil;
			elseif armToUse then
				local adjustedAimAngle = self:GetAimAngle(false) * self.FlipFactor;

				local reach = armToUse.MaxLength * 1.5;
				local reachPoint = armToUse.HandPos;

				local itemMOID = SceneMan:CastMORay(
					reachPoint,
					Vector(reach * RangeRand(0.5, 1.0) * self.FlipFactor, 0):RadRotate(
						self.ItemInReach and adjustedAimAngle
							or RangeRand(
									-(math.pi * 0.5 + math.pi * 0.125),
									self:GetAimAngle(false) * 0.75 + math.pi * 0.125
								)
								* self.FlipFactor
					),
					self.ID,
					Activity.NOTEAM,
					rte.grassID,
					true,
					3
				);

				local foundMO = MovableMan:GetMOFromID(itemMOID);

				if foundMO and IsMOSRotating(foundMO) and armToUse.GripStrength > foundMO.PinStrength then
					if
						IsAttachable(foundMO)
						and ToAttachable(foundMO):NumberValueExists("Carriable")
					then
						foundMO = ToAttachable(foundMO);
					else
						foundMO = ToMOSRotating(foundMO:GetRootParent());
					end

					local radius = IsActor(foundMO) and foundMO.IndividualRadius + 1 or foundMO.Radius;

					if
						(IsActor(foundMO) or foundMO:NumberValueExists("Carriable"))
						and SceneMan
							:ShortestDistance(reachPoint, foundMO.Pos, true)
							:MagnitudeIsLessThan(reach + radius)
					then
						self.inReachID = foundMO.UniqueID;
					end
				end

				local inReach = findInScene(self.inReachID);

				if not inReach then
					self.inReachID = nil;
				else
					if
						not IsMOSRotating(inReach)
						or not canCarry(self, inReach)
						or inReach.UniqueID == self.UniqueID
						or SceneMan
							:ShortestDistance(reachPoint, inReach.Pos, true)
							:MagnitudeIsGreaterThan(
								reach
									+ (IsActor(inReach) and inReach.IndividualRadius or inReach.Radius)
									+ 5
							)
					then
						self.inReachID = nil;
					else
						self.ItemInReach = nil;
						local displayName = inReach:GetStringValue("VW_Name");

						if displayName == "" then
							displayName = inReach.PresetName;
						end

						local screen = ActivityMan:GetActivity():ScreenOfPlayer(self:GetController().Player);

						if screen ~= -1 then
							local drawPos = (self.AboveHUDPos
								+ Vector(
									1
										+ (
												8
												- FrameMan:CalculateTextWidth(displayName, true)
											)
											* 0.5,
									-3
								)).Floored;

							PrimitiveMan:DrawBitmapPrimitive(
								screen,
								drawPos + Vector(-6, 5),
								"VoidWanderers.rte/GUIs/Icons/Pickup.png",
								0,
								false,
								false
							);

							PrimitiveMan:DrawTextPrimitive(screen, drawPos, displayName, true, 0);
						end

						if self:GetController():IsState(Controller.WEAPON_PICKUP) then
							carried = inReach;
							self.carriedID = carried.UniqueID;
							self.inReachID = nil;

							carried.PinStrength = 0;
							local actor = nil;

							if IsAHuman(carried) then
								actor = ToAHuman(carried);
							elseif IsACrab(carried) then
								actor = ToACrab(carried);
							end

							if actor then
								local controller = actor:GetController();

								if controller then
									local blankController = Controller();
									blankController.ControlledActor = controller.ControlledActor;
									blankController.Player = Activity.PLAYER_NONE;
									blankController.InputMode = Controller.CIM_AI;
									controller:Override(blankController);
								end

								local jetpack = actor.Jetpack;

								if jetpack then
									jetpack:EnableEmission(false);
								end
							end

							local standinHoldable = CreateThrownDevice("Null Throwable", "VoidWanderers.rte");
							self.standinPresetName = standinHoldable.PresetName;

							if IsActor(carried) then
								local pickedUpActor = ToActor(carried);
								local sound = pickedUpActor.AlarmSound or pickedUpActor.PainSound;

								if sound and pickedUpActor.Status < Actor.INACTIVE then
									sound:Play(pickedUpActor.Pos);
								end

								standinHoldable.StanceOffset = Vector(armToUse.MaxLength * 0.5, armToUse.MaxLength * 0.5);
							else
								if IsAttachable(carried) then
									local pickedUpAttachable = ToAttachable(carried);

									if pickedUpAttachable:GetParent() then
										pickedUpAttachable:GetParent():RemoveAttachable(pickedUpAttachable, true, true);
									end
								end

								carried:SetNumberValue("Carriable", carried:GetNumberValue("Carriable") + 1);
								carried.IgnoresTeamHits = true;
								standinHoldable.StanceOffset = Vector(armToUse.MaxLength * 0.66, armToUse.MaxLength * 0.33);
							end

							local totalMass = carried.Mass + self.Mass;

							if totalMass >= 1 then
								self.Vel = self.Vel * (self.Mass / totalMass) + carried.Vel * (carried.Mass / totalMass);
							end

							standinHoldable.SharpStanceOffset = Vector(armToUse.MaxLength * 0.75, 1);
							standinHoldable.Lifetime = -1;
							standinHoldable.SharpLength = 1;
							standinHoldable.DeleteWhenRemovedFromParent = true;
							self:AddInventoryItem(standinHoldable);
							self:EquipNamedDevice(standinHoldable.PresetName, true);
							armToUse.HandPos = carried.Pos;
						end
					end
				end
			end
		end
	end

	if self.standinThrownID then
		local standin = MovableMan:FindObjectByUniqueID(self.standinThrownID);
		local thrown = findInScene(self.thrownID);

		if not (standin and IsHeldDevice(standin) and thrown) then
			self.standinThrownID = nil;
			self.thrownID = nil;
		else
			standin = ToHeldDevice(standin);

			if not standin:IsBeingHeld() and standin:IsActivated() then
				thrown.Vel = self.Vel * 0.5 + self.tossVec * 4;
				thrown.AngularVel = self.AngularVel + RangeRand(-5, 2.5) * self.FlipFactor;

				if armToUse then
					thrown.Pos = armToUse.HandPos + self.tossVec;
					armToUse.HandPos = thrown.Pos;
				end

				self.standinThrownID = nil;
				self.thrownID = nil;
			end
		end
	end
end
