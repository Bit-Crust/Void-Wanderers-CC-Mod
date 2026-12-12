local ambience = {};

function ambience:create(activity)
	local vesselInterior = SceneMan.Scene:GetArea("Vessel Interior") or SceneMan.Scene:GetArea("Vessel");
	self.vesselInterior = vesselInterior;

	self.smokeNextEmission = tonumber(activity.GS["Time"]) + math.random(3);
	self.smokeEmitters = {};
	self.smokeEmitterCount = 4;

	for i = 1, 10 do
		local skullPos = vesselInterior:GetRandomPoint();
		skullPos = SceneMan:MovePointToGround(skullPos, 0, 1) + Vector(0, -6);
		if skullPos.Y <= SceneMan.SceneHeight * 0.9 then
			local skull = CreateAttachable("Skeleton Head", "Uzira.rte");
			skull.Pos = skullPos;
			skull.HFlipped = math.random() > 0.5;
			skull.RotAngle = math.random() * 2 * math.pi;
			skull.PinStrength = 10;
			skull.HitsMOs = false;
			skull.RestThreshold = -1;
			MovableMan:AddMO(skull);
		end
	end

	local normalish = function(x)
		return math.exp(-math.pow(x / 14, 2));
	end;

	local derivish = function(x)
		return math.exp(-math.pow(x / 14, 2)) * -x / 7;
	end;

	for i = 1, 3 do
		local setupPos = SceneMan:MovePointToGround(vesselInterior:GetRandomPoint(), 0, 1);
		local scale1, scale2 = 2 + math.random(), 2 + math.random();
		local mode1, mode2 = 20 * math.random(), 20 * math.random();

		local skullsToAddLeft = {};
		local skullsToAddRight = {};
		local thresholdY = -22;

		for x = -32, 32, 8 do
			local value = scale1 * normalish(x - mode1) + scale2 * normalish(x - mode2);
			local flip = scale1 * derivish(x - mode1) > -scale2 * derivish(x - mode2);

			if math.floor(value) * 5 > -thresholdY then
				local skull = CreateAttachable("Skeleton Head", "Uzira.rte");
				skull.PinStrength = 10;
				skull.HitsMOs = false;
				skull.RestThreshold = -1;
				skull.HFlipped = flip;
				skull.RotAngle = math.random() * 0.1 * math.pi * (flip and -1 or 1);
				skull.Pos = SceneMan:MovePointToGround(setupPos + Vector(x, 0), 0, 1) + Vector(0, thresholdY) + Vector(math.random(-2, 2), math.random(0, 2));
				
				if flip then
					table.insert(skullsToAddLeft, skull);
				else
					table.insert(skullsToAddRight, skull);
				end
			end
		end

		local n = #skullsToAddLeft;

		for i = 1, n do
			MovableMan:AddMO(skullsToAddLeft[i]);
		end

		n = #skullsToAddRight;
		
		for i = 1, n do
			MovableMan:AddMO(skullsToAddRight[n + 1 - i]);
		end
		
		skullsToAddLeft = {};
		skullsToAddRight = {};
		thresholdY = -14;

		for x = -36, 36, 8 do
			local value = scale1 * normalish(x - mode1) + scale2 * normalish(x - mode2);
			local flip = scale1 * derivish(x - mode1) > -scale2 * derivish(x - mode2);

			if math.floor(value) * 5 > -thresholdY then
				local skull = CreateAttachable("Skeleton Head", "Uzira.rte");
				skull.PinStrength = 10;
				skull.HitsMOs = false;
				skull.RestThreshold = -1;
				skull.HFlipped = flip;
				skull.RotAngle = math.random() * 0.1 * math.pi * (flip and -1 or 1);
				skull.Pos = SceneMan:MovePointToGround(setupPos + Vector(x, 0), 0, 1) + Vector(0, thresholdY) + Vector(math.random(-2, 2), math.random(0, 2));
				
				if flip then
					table.insert(skullsToAddLeft, skull);
				else
					table.insert(skullsToAddRight, skull);
				end
			end
		end

		local n = #skullsToAddLeft;

		for i = 1, n do
			MovableMan:AddMO(skullsToAddLeft[i]);
		end

		n = #skullsToAddRight;
		
		for i = 1, n do
			MovableMan:AddMO(skullsToAddRight[n + 1 - i]);
		end
		
		skullsToAddLeft = {};
		skullsToAddRight = {};
		thresholdY = -6;

		for x = -40, 40, 8 do
			local value = scale1 * normalish(x - mode1) + scale2 * normalish(x - mode2);
			local flip = scale1 * derivish(x - mode1) > -scale2 * derivish(x - mode2);

			if math.floor(value) * 5 > -thresholdY then
				local skull = CreateAttachable("Skeleton Head", "Uzira.rte");
				skull.PinStrength = 10;
				skull.HitsMOs = false;
				skull.RestThreshold = -1;
				skull.HFlipped = flip;
				skull.RotAngle = math.random() * 0.1 * math.pi * (flip and -1 or 1);
				skull.Pos = SceneMan:MovePointToGround(setupPos + Vector(x, 0), 0, 1) + Vector(0, thresholdY) + Vector(math.random(-2, 2), math.random(0, 2));
				
				if flip then
					table.insert(skullsToAddLeft, skull);
				else
					table.insert(skullsToAddRight, skull);
				end
			end
		end

		local n = #skullsToAddLeft;

		for i = 1, n do
			MovableMan:AddMO(skullsToAddLeft[i]);
		end

		n = #skullsToAddRight;
		
		for i = 1, n do
			MovableMan:AddMO(skullsToAddRight[n + 1 - i]);
		end
	end

	for i = 1, 6 do
		local setupPos = vesselInterior:GetRandomPoint();
		local toFlip = i % 2 == 0;
		local toFlipFactor = toFlip and -1 or 1;
		setupPos = SceneMan:MovePointToGround(setupPos, 0, 1) + Vector(0, -2);
		local footPos = SceneMan:MovePointToGround(setupPos + Vector(-6 * toFlipFactor, -20), 0, 1) - setupPos;
		local headPos = SceneMan:MovePointToGround(setupPos + Vector(6 * toFlipFactor, -20), 0, 1) - setupPos;
		local angularOffset = (headPos.AbsRadAngle - footPos.AbsRadAngle);

		local skeleton = CreateAHuman("Skeleton", "Uzira.rte");
		skeleton.HFlipped = toFlip;
		skeleton.Status = Actor.DEAD;
		skeleton.Health = -100;
		skeleton.RotAngle = (angularOffset + 1 / 2 * math.pi) * toFlipFactor;
		skeleton.Pos = setupPos;
		skeleton.HitsMOs = false;
		skeleton.RestThreshold = -1;
		if skeleton.Pos.Y <= SceneMan.SceneHeight * 0.9 then
			MovableMan:AddMO(skeleton);
		end
	end

	for i = 1, self.smokeEmitterCount do
		local emitter = CreateAEmitter("White Smoke Burst", activity.ModuleName);
		local newPos = self.vesselInterior:GetRandomPoint();
		SceneMan:CastNotMaterialRay(newPos, Vector(0, -1000), rte.airID, newPos, 0, false);
		emitter.Pos = newPos + Vector(0, 1);
		emitter.RotAngle = math.rad(270);
		emitter:EnableEmission(true);
		MovableMan:AddParticle(emitter);
		self.smokeEmitters[i] = MOHandle(emitter);
	end

	-- Explosions
	self.explosionInterval = 5;
	self.explosionVariance = 3;
	self.explosionSafeDistance = 250;
	self.explosionNext = tonumber(activity.GS["Time"]) + self.explosionInterval + math.random(-self.explosionVariance, self.explosionVariance);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ambience:update(activity)
	if tonumber(activity.GS["Time"]) >= self.smokeNextEmission then
		self.smokeNextEmission = tonumber(activity.GS["Time"]) + math.random(2);

		for i = 1, self.smokeEmitterCount do
			local emitter = self.smokeEmitters[i]();

			if emitter then
				local newPos = self.vesselInterior:GetRandomPoint();
				SceneMan:CastNotMaterialRay(newPos, Vector(0, -1000), rte.airID, newPos, 0, false);
				emitter.Pos = newPos + Vector(0, 1);
			end
		end
	end

	-- Put explosion
	if tonumber(activity.GS["Time"]) >= self.explosionNext then
		local pos = self.vesselInterior:GetRandomPoint();
		local ok = true;

		for actor in MovableMan.Actors do
			if actor.Team == activity.constants.PlayerTeam then
				if SceneMan:ShortestDistance(pos, actor.Pos, true).Magnitude < self.explosionSafeDistance then
					ok = false;
					break;
				end
			end
		end

		for particle in MovableMan.Particles do
			if IsActor(particle) and particle.Team == activity.constants.PlayerTeam then
				if SceneMan:ShortestDistance(pos, particle.Pos, true).Magnitude < self.explosionSafeDistance then
					ok = false;
					break;
				end
			end
		end

		if ok then
			local r = math.random();
			local preset = "";

			if r <= 2/6 then
				preset = "Explosion";
			elseif r <= 3/6 then
				preset = "Big Explosion";
			elseif r <= 4/6 then
				preset = "Bridge Explosion";
			elseif r <= 5/6 then
				preset = "Digger Explosion";
			elseif r <= 6/6 then 
				preset = "Fire Explosion";
			end

			-- When all evacuated - destroy the ship with terrain eating explosions
			local explosion = CreateMOSRotating(preset, "VoidWanderers.rte");
			explosion.Pos = pos;
			MovableMan:AddParticle(explosion);
			explosion:GibThis();
			self.explosionNext = tonumber(activity.GS["Time"]) + self.explosionInterval + math.random(-self.explosionVariance, self.explosionVariance);
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ambience:destroy(activity)
	-- Destroy smoke emitters
	for i = 1, self.smokeEmitterCount do
		local emitter = self.smokeEmitters[i]();

		if emitter then
			emitter.ToDelete = true;
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ambience:save(activity, saved)
	saved.smokeEmitters = {};

	for i, emitter in pairs(self.smokeEmitters) do
		saved.smokeEmitters[i] = emitter.tag;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ambience:hydrate(activity)
	for i, tag in pairs(self.smokeEmitters) do
		self.smokeEmitters[i] = MOHandle(tag);
	end
end

return ambience;
