local function replaceParentSounds(self, parent)
	if self.replacedParentSounds or not IsAHuman(parent) then
		return;
	end
	parent = ToAHuman(parent);
	-- Engine saves keep the actor's swapped sounds but not this script's snapshot, which is then rehydrated from preset on detach
	if not parent:NumberValueExists("VW_RobotSounds") then
		self.parentPainSound = parent.PainSound and parent.PainSound:Clone();
		self.parentDeathSound = parent.DeathSound and parent.DeathSound:Clone();
		self.parentSoundsSnapshotted = true;
		parent.PainSound = CreateSoundContainer("Robot Pain", "Base.rte");
		parent.DeathSound = CreateSoundContainer("Robot Death", "Base.rte");
		parent:SetNumberValue("VW_RobotSounds", 1);
	end
	self.replacedParentSounds = true;
end

-- OnAttach only fires once the root parent has been in MovableMan, so heads attached before spawning or loaded from a save rely on Create
function Create(self)
	replaceParentSounds(self, self:GetParent());
end

function OnAttach(self, parent)
	replaceParentSounds(self, parent);
end

function OnDetach(self, parent)
	if self.replacedParentSounds and IsAHuman(parent) then
		parent = ToAHuman(parent);
		if self.parentSoundsSnapshotted then
			parent.PainSound = self.parentPainSound;
			parent.DeathSound = self.parentDeathSound;
		else
			local preset = ToAHuman(PresetMan:GetPreset(parent.ClassName, parent.PresetName, PresetMan:GetModuleID(parent.ModuleName)));
			parent.PainSound = preset.PainSound;
			parent.DeathSound = preset.DeathSound;
		end
		parent:RemoveNumberValue("VW_RobotSounds");
		self.replacedParentSounds = false;
		self.parentSoundsSnapshotted = false;
	end
end
