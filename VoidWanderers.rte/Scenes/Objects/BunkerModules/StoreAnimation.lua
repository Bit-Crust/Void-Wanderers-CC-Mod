function Create(self)
	self.simFrame = 0;

	self.timer = Timer();
end

function Update(self)
	local open = false;

	for actor in MovableMan.Actors do
		if
			(actor.Pos.X >= self.Pos.X - 18)
			and (actor.Pos.X <= self.Pos.X + 18)
			and (actor.Pos.Y >= self.Pos.Y - 18)
			and (actor.Pos.Y <= self.Pos.Y + 48)
		then
			open = true;
			break;
		end
	end

	if self.timer:IsPastSimMS(500) then
		if open then
			if self.simFrame < 2 then
				self.simFrame = self.simFrame + 1;
			end
		else
			if self.simFrame > 0 then
				self.simFrame = self.simFrame - 1;
			end
		end

		self.timer:Reset();
	end
	self.Frame = self.simFrame;
end
