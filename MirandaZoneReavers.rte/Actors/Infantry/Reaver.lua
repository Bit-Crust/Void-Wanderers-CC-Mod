function Update(self)
	local healthRatio = self.Health / self.MaxHealth;

	if self.Status < Actor.DEAD then
		self.AngularVel = self.AngularVel
			+ (RangeRand(-1, 1) * healthRatio)
				/ (math.abs(self.AngularVel) + 1 + math.sin(self.RotAngle) + math.sqrt(self.Vel.Magnitude));
	end
end