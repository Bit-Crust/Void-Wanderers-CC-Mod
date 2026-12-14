function Create(self)
	self.portTime = 2000;
	self.portTimer = Timer();
	self.cooldown = Timer();
	self.coolTime = self.portTime;

	self.flashTimer = Timer();
	self.flashTime = self.portTime * 0.25;

	self.particleTimer = Timer();
	self.particleTimer:SetSimTimeLimitMS(50);

	self.radius = Vector(self:GetSpriteWidth() * 0.4, self:GetSpriteHeight() * 0.4);

	self.activity = ActivityMan:GetActivity();
end

function Update(self)
	local partner = self.partnerID and MovableMan:FindObjectByUniqueID(self.partnerID);

	if not (partner and MovableMan:IsParticle(partner)) then
		partner = nil;
	end

	if self.Sharpness ~= 0 then --Communicate cooldown reset
		self.cooldown:Reset();
		self.Sharpness = 0;
	end
	local progress = math.min(self.portTimer.ElapsedSimTimeMS / self.portTime, 1);
	local inverseProgress = 1 - progress;
	if self.Age > self.portTime and self.activity.ActivityState ~= Activity.EDITING then
		self:EnableEmission(true);
		self.Throttle = math.min(math.max(progress, 1 - self.cooldown.ElapsedSimTimeMS / self.coolTime), 1);
		self.EmitOffset = Vector(self.radius.X * RangeRand(-1, 1), 1 + self.radius.Y * RangeRand(-1, 1));
		if partner then
			self.SpriteAnimDuration = self.portTime * inverseProgress;
			if self.cooldown:IsPastSimMS(self.portTime) then
				local targets = {};
				local toFlash = self.flashTimer:IsPastSimMS(self.flashTime * inverseProgress);
				for actor in MovableMan.Actors do
					if
						math.abs(self.Pos.X - actor.Pos.X) < self.radius.X
						and math.abs(self.Pos.Y - actor.Pos.Y) < self.radius.Y
						and actor.PinStrength == 0
					then
						table.insert(targets, actor);
						if toFlash then
							actor:FlashWhite(10);
						end
						if progress >= 1 then
							local pos = { self.Pos, partner.Pos };
							for i = 1, #pos do
								local fx = CreateAEmitter("Teleporter Effect 1", "VoidWanderers.rte");
								fx.Pos = pos[i];
								MovableMan:AddParticle(fx);
								local glow = CreateMOPixel("Teleporter Glow", "VoidWanderers.rte");
								glow.Pos = pos[i];
								MovableMan:AddParticle(glow);
							end
							self.cooldown:Reset();
						end
					end
				end
				if toFlash then
					local glow = CreateMOPixel("Teleporter Glow Short", "VoidWanderers.rte");
					glow.Pos = self.Pos;
					MovableMan:AddParticle(glow);

					self.flashTimer:Reset();
				end
				if #targets > 0 then
					if not self.cooldown:IsPastSimMS(self.portTime) then
						for _, actor in pairs(targets) do
							actor.Pos = partner.Pos
								+ SceneMan:ShortestDistance(self.Pos, actor.Pos, true);
							actor:FlashWhite(250);
						end
						partner.Sharpness = 1;
					end
				else
					self.portTimer:Reset();
				end
			else
				self.portTimer:Reset();
			end
		else
			self:EnableEmission(false);
			local nextPartner, firstPartner = nil, nil;

			for particle in MovableMan.Particles do
				if particle.PresetName == self.PresetName and particle.UniqueID ~= self.UniqueID then
					if particle.UniqueID > self.UniqueID and (nextPartner == nil or particle.UniqueID < nextPartner.UniqueID) then
						nextPartner = particle;
					end

					if firstPartner == nil or particle.UniqueID < firstPartner.UniqueID then
						firstPartner = particle;
					end
				end
			end

			partner = nextPartner or firstPartner;
			self.partnerID = partner and partner.UniqueID;
		end
	end
end
