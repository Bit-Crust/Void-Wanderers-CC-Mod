function Create(self)
	
end

function OnSave(self)
	self:SetStringValue("VW_Text", self:GetStringValue("VW_Text"):gsub("\n", "\\n") .. "");
end

function Update(self)
	PrimitiveMan:DrawTextPrimitive(-1, self.Pos, self:GetStringValue("VW_Text"):gsub("\\n", "\n") .. "", false, 1);
end
