--Read by a commander who holds it and fires.
function Update(self)
	local holder = self:GetRootParent();

	if IsAHuman(holder) then
		local human = ToAHuman(holder);
		local isHeld = human.EquippedItem and human.EquippedItem.UniqueID == self.UniqueID;

		if isHeld and human:IsPlayerControlled() and human:GetController():IsState(Controller.PRESS_PRIMARY) then
			ActivityMan:GetActivity():SendMessage("call_in_activity", { self, { "factions", "readPrint" }, { self, human } });
		end
	end
end
