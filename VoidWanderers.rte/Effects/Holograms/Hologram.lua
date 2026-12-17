--The engine does not save an object's frame, but it does save its number values.
function Create(self)
	if not self:NumberValueExists("VW_Frame") then
		self:SetNumberValue("VW_Frame", math.random(0, self.FrameCount - 1));
	end

	self.Frame = self:GetNumberValue("VW_Frame");
end
