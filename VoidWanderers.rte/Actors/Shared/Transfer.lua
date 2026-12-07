--The AI keeps objects of the scene being left, in its fields and in its behaviours' locals; the next scene's objects may take
--their memory, which MovableMan:IsActor then accepts as the same object. It is remade while they still exist to be let go of.
function OnMessage(self, message)
	if message == "VW_LeavingScene" and self.AI then
		local class = getmetatable(self.AI);

		if class and class.Create then
			if self.AI.Destroy then
				self.AI:Destroy(self);
			end

			self.AI = class:Create(self);
		end
	end
end
