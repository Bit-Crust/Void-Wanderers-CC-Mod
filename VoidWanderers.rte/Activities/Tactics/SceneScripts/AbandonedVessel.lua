local sceneScript = {};

function sceneScript:create(activity)
	self.smokeTimer = Timer();
	self.smokeTimer:SetSimTimeLimitS(math.random(3));
	self.smokeEmitters = {};
	self.smokeEmitterCount = 4;

	for i = 1, 10 do
		local skullPos = activity.vessel.base:GetRandomPoint();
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
		local setupPos = SceneMan:MovePointToGround(activity.vessel.base:GetRandomPoint(), 0, 1);
		local scale1, scale2 = 2 + math.random(), 2 + math.random();
		local mode1, mode2 = 20 * math.random(), 20 * math.random();

		for _, row in ipairs{ { thresholdY = -22, halfWidth = 32 }, { thresholdY = -14, halfWidth = 36 }, { thresholdY = -6, halfWidth = 40 } } do
			local skullsToAddLeft = {};
			local skullsToAddRight = {};

			for x = -row.halfWidth, row.halfWidth, 8 do
				local value = scale1 * normalish(x - mode1) + scale2 * normalish(x - mode2);
				local flip = scale1 * derivish(x - mode1) > -scale2 * derivish(x - mode2);

				if math.floor(value) * 5 > -row.thresholdY then
					local skull = CreateAttachable("Skeleton Head", "Uzira.rte");
					skull.PinStrength = 10;
					skull.HitsMOs = false;
					skull.RestThreshold = -1;
					skull.HFlipped = flip;
					skull.RotAngle = math.random() * 0.1 * math.pi * (flip and -1 or 1);
					skull.Pos = SceneMan:MovePointToGround(setupPos + Vector(x, 0), 0, 1) + Vector(0, row.thresholdY) + Vector(math.random(-2, 2), math.random(0, 2));

					if flip then
						table.insert(skullsToAddLeft, skull);
					else
						table.insert(skullsToAddRight, skull);
					end
				end
			end

			for j = 1, #skullsToAddLeft do
				MovableMan:AddMO(skullsToAddLeft[j]);
			end

			for j = #skullsToAddRight, 1, -1 do
				MovableMan:AddMO(skullsToAddRight[j]);
			end
		end
	end

	for i = 1, 6 do
		local setupPos = activity.vessel.base:GetRandomPoint();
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
		local newPos = activity.vessel.base:GetRandomPoint();
		SceneMan:CastNotMaterialRay(newPos, Vector(0, -1000), rte.airID, newPos, 0, false);
		emitter.Pos = newPos + Vector(0, 1);
		emitter.RotAngle = math.rad(270);
		emitter:EnableEmission(true);
		MovableMan:AddParticle(emitter);
		self.smokeEmitters[i] = MOHandle(emitter);
	end

	self.explosionInterval = 5;
	self.explosionVariance = 3;
	self.explosionSafeDistance = 250;
	self.explosionTimer = Timer();
	self.explosionTimer:SetSimTimeLimitS(self.explosionInterval + math.random(-self.explosionVariance, self.explosionVariance));

	local vesselSet = activity.missionPoints.getRandomMissionPointsSet(activity.pts, "Vessel", { "Explore" });
	local hologramPosts = activity.missionPoints.getPointsArray(activity.pts, "Vessel", vesselSet, "Explore");

	if #hologramPosts > 0 then
		self.hologramPos = hologramPosts[math.random(#hologramPosts)];

		local hologram = CreateMOSRotating("Hologram", "VoidWanderers.rte");
		hologram.Pos = self.hologramPos;
		self:decideHologramReward(activity, hologram);
		MovableMan:AddParticle(hologram);
		self.hologramHandle = MOHandle(hologram);
	end
end

--Decided when the hologram is placed and saved with it, so that loading a save does not draw another.
function sceneScript:decideHologramReward(activity, hologram)
	local difficulty = activity.mission.difficulty;
	local rewards = { "Gold", "Experience", "Reputation", "Blueprint", "Nothing" };
	local reward = rewards[math.random(#rewards)];

	if reward == "Gold" then
		hologram:SetNumberValue("VW_RewardAmount", math.floor(math.random(difficulty * 200, difficulty * 400)));
	elseif reward == "Experience" then
		hologram:SetNumberValue("VW_RewardAmount", math.floor(math.random(difficulty * 25, difficulty * 50)));
	elseif reward == "Reputation" then
		hologram:SetNumberValue("VW_RewardAmount", math.floor(math.random(difficulty * 50, difficulty * 100)));
		hologram:SetNumberValue("VW_RewardParticipant", math.random(#activity.participants));
	elseif reward == "Blueprint" then
		local lockedItems = activity.economy.getLockedQuantumItems(activity);

		if #lockedItems > 0 then
			local item = lockedItems[math.random(#lockedItems)];
			hologram:SetStringValue("VW_RewardClass", item.class);
			hologram:SetStringValue("VW_RewardPreset", item.preset);
			hologram:SetStringValue("VW_RewardModule", item.module);
		else
			reward = "Nothing";
		end
	end

	hologram:SetStringValue("VW_Reward", reward);
end

function sceneScript:grantHologramReward(activity, hologram)
	local reward = hologram:GetStringValue("VW_Reward");
	local amount = hologram:GetNumberValue("VW_RewardAmount");

	if reward == "Gold" then
		activity.economy.changePlayerGold(activity, amount);

		return {
			"Bank account access codes found.",
			tostring(amount) .. "oz of gold received."
		};
	elseif reward == "Experience" then
		local levelUp = activity.experienceHandler:AwardBrainExperience(amount);

		return {
			"Captain's log found.",
			"+" .. amount .. " exp",
			levelUp and "LEVEL UP!" or ""
		};
	elseif reward == "Reputation" then
		local plr = hologram:GetNumberValue("VW_RewardParticipant");
		activity.participants[plr].reputation = activity.participants[plr].reputation + amount;

		return {
			"Intelligence data found.",
			"+" .. amount .. " " .. activity.factions.getPlayerFaction(activity, plr) .. " reputation."
		};
	elseif reward == "Blueprint" then
		local preset = hologram:GetStringValue("VW_RewardPreset");
		activity.factions.unlockEntity(activity, "Quantum", hologram:GetStringValue("VW_RewardClass"), preset, hologram:GetStringValue("VW_RewardModule"));

		return {
			"Quantum schematic found.",
			preset .. " unlocked. "
		};
	end
end

function sceneScript:update(activity)
	if self.smokeTimer:IsPastSimTimeLimit() then
		self.smokeTimer:SetSimTimeLimitS(math.random(2));
		self.smokeTimer:Reset();

		for i = 1, self.smokeEmitterCount do
			local emitter = self.smokeEmitters[i]();

			if emitter then
				local newPos = activity.vessel.base:GetRandomPoint();
				SceneMan:CastNotMaterialRay(newPos, Vector(0, -1000), rte.airID, newPos, 0, false);
				emitter.Pos = newPos + Vector(0, 1);
			end
		end
	end

	if self.explosionTimer:IsPastSimTimeLimit() then
		local pos = activity.vessel.base:GetRandomPoint();
		local ok = true;

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_1 then
				if SceneMan:ShortestDistance(pos, actor.Pos, true).Magnitude < self.explosionSafeDistance then
					ok = false;
					break;
				end
			end
		end

		for particle in MovableMan.Particles do
			if IsActor(particle) and particle.Team == Activity.TEAM_1 then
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

			local explosion = CreateMOSRotating(preset, "VoidWanderers.rte");
			explosion.Pos = pos;
			MovableMan:AddParticle(explosion);
			explosion:GibThis();
			self.explosionTimer:SetSimTimeLimitS(self.explosionInterval + math.random(-self.explosionVariance, self.explosionVariance));
			self.explosionTimer:Reset();
		end
	end

	if self.hologramPos and not self.hologramText then
		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_1 and SceneMan:ShortestDistance(actor.Pos, self.hologramPos, true).Magnitude < 25 then
				if activity.units.isCommander(actor) then
					local hologram = self.hologramHandle();
					local lines = hologram and self:grantHologramReward(activity, hologram) or { "Nothing of value was found." };

					for _, line in ipairs(lines) do
						table.insert(activity.reportData, line);
					end

					activity.missionBoard.saveMissionReport(activity, activity.reportData);

					if hologram then
						MovableMan:RemoveParticle(hologram);
					end

					self.hologramText = table.concat(lines, "\n");
					self.hologramTextTimer = Timer();
					self.hologramTextTimer:SetSimTimeLimitS(10);
					break;
				else
					activity:AddObjectivePoint("Only a commander can decrypt this holorecord", self.hologramPos + Vector(0, -30), Activity.TEAM_1, GameActivity.ARROWDOWN);
				end
			end
		end
	end

	if self.hologramText and not self.hologramTextTimer:IsPastSimTimeLimit() then
		activity:AddObjectivePoint(self.hologramText, self.hologramPos + Vector(0, -30), Activity.TEAM_1, GameActivity.ARROWDOWN);
	end
end

function sceneScript:destroy(activity)
	for i = 1, self.smokeEmitterCount do
		local emitter = self.smokeEmitters[i]();

		if emitter then
			emitter.ToDelete = true;
		end
	end
end

return sceneScript;
