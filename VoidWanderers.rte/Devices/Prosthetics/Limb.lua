function Create(self)
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	self.spawning = dofile("VoidWanderers.rte/Activities/Utility/Spawning.lua");
	self.attachSound = CreateSoundContainer(self:StringValueExists("AttachSound") and self:GetStringValue("AttachSound") or "Robot Stride");
	self.errorSound = CreateSoundContainer("Error");
end

function Update(self)
	if self:GetParent() and IsActor(self:GetParent()) then
		--self:DisableScript("VoidWanderers.rte/Devices/Prosthetics/Limb.lua")
	elseif self:IsActivated() then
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
			local actor = moCheck == rte.NoMOID and parent or MovableMan:GetMOFromID(moCheck);
			local human = actor and IsAHuman(actor:GetRootParent()) and ToAHuman(actor:GetRootParent());
			local isHead = string.find(self.PresetName, " Head");
			if human and isHead and human.UniqueID ~= parent.UniqueID and self.units.isAnyBrain(human) then
				local effect = self.spawning.createTextEffect("Are you crazy?");
				effect.Pos = parent.AboveHUDPos + Vector(0, -8);
				MovableMan:AddParticle(effect);
				self.errorSound:Play(self.Pos);
			elseif human and self.units.attemptReplaceLimb(human, self) then
				-- Allegiance lives in the head, so a dead unit belongs to whoever gives it a new one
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
