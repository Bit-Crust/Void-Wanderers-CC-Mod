function Create(self)
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	self.spawning = dofile("VoidWanderers.rte/Activities/Utility/Spawning.lua");
	self.attachSound = CreateSoundContainer(self:StringValueExists("AttachSound") and self:GetStringValue("AttachSound") or "Robot Stride");
	self.errorSound = CreateSoundContainer("Error");
end

function Update(self)
	if self:IsActivated() then
		local parent = self:GetRootParent();

		if IsActor(parent) and not self.wasActivated then
			parent = ToActor(parent);

			local moCheck = SceneMan:CastMORay(
				self.MuzzlePos,
				Vector(self.Radius * self.FlipFactor, 0):RadRotate(self.RotAngle),
				parent.ID,
				Activity.NOTEAM,
				rte.grassID,
				true,
				4
			);

			local target = MovableMan:GetMOFromID(moCheck);

			--SceneMan:CastMORay sees only what GetsHitByMOs, which pinned corpses do not.
			if not target then
				for mo in MovableMan:GetMOsInRadius(self.MuzzlePos, self.Radius, Activity.NOTEAM, false) do
					local root = mo:GetRootParent();

					if not mo.GetsHitByMOs and IsActor(root) and root.UniqueID ~= parent.UniqueID then
						target = mo;
						break;
					end
				end
			end

			local actor = target or parent;
			local human = actor and IsAHuman(actor:GetRootParent()) and ToAHuman(actor:GetRootParent());
			local isHead = string.find(self.PresetName, " Head");

			if human and isHead and human.UniqueID ~= parent.UniqueID and self.units.isAnyBrain(human) then
				local effect = self.spawning.createTextEffect("Are you crazy?");
				effect.Pos = parent.AboveHUDPos + Vector(0, -8);
				MovableMan:AddParticle(effect);
				self.errorSound:Play(self.Pos);
			elseif human and self.units.attemptReplaceLimb(human, self) then
				if isHead and human:IsDead() then
					human.Team = parent.Team;

					if human:NumberValueExists("VW_CarryingTeam") then
						human:SetNumberValue("VW_CarryingTeam", parent.Team);
					end
				end

				human:FlashWhite(50);
				self.attachSound:Play(self.Pos);
				self:GetParent():RemoveAttachable(self, false, false);
			else
				self.errorSound:Play(self.Pos);
			end
		end

		self.wasActivated = true;
		self:Deactivate();
	else
		self.wasActivated = false;
	end
end
