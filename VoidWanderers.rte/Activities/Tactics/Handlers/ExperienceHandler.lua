local ExperienceHandler = {};

function ExperienceHandler:Initialize(activity)
	self.activity = activity;
	self.xpSound = CreateSoundContainer("Geiger Click", "Base.rte");
	self.levelUpSound = CreateSoundContainer("Confirm", "Base.rte");
end

function ExperienceHandler:GiveXP(actor, xp)
	if actor then
		xp = math.floor(xp / math.sqrt(1 + actor:GetNumberValue("VW_Prestige")));

		if xp > 0 then
			self.xpSound:Play(actor.Pos);
			local newXP = actor:GetNumberValue("VW_XP") + xp;
			actor:SetNumberValue("VW_XP", newXP);

			local levelUp = self:LevelUp(actor);

			if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1) then
				local effect = self.activity.spawning.createTextEffect("+" .. xp .. " xp" .. (levelUp and "\nLEVEL UP!" or ""));

				if
					actor:IsPlayerControlled()
					and SceneMan
						:ShortestDistance(actor.EyePos, actor.ViewPoint, true)
						:MagnitudeIsGreaterThan(
							math.min(FrameMan.PlayerScreenWidth, FrameMan.PlayerScreenHeight) * 0.5 - 25
						)
				then
					effect.Pos = actor.ViewPoint + Vector(0, -math.random(5));
				else
					effect.Pos = actor.AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
				end

				MovableMan:AddParticle(effect);
			end
		end
	end
end

function ExperienceHandler:LevelUp(actor)
	if actor then
		local experience = actor:GetNumberValue("VW_XP");
		local veterancy = actor:GetNumberValue("VW_Veterancy");
		local levelUp = 0;
		local nextThreshold = self.activity.units.veterancyThresholds[veterancy + 1];

		while nextThreshold and experience >= nextThreshold do
			levelUp = levelUp + 1;
			veterancy = veterancy + 1;
			nextThreshold = self.activity.units.veterancyThresholds[veterancy + 1];
		end

		if levelUp > 0 then
			if not self.levelUpSound:IsBeingPlayed() then
				self.levelUpSound:Play(actor.Pos);
			end

			self:SetVeterancy(actor, veterancy);
			actor:FlashWhite(50);
			actor.Health = math.min(actor.Health * 1.5, actor.MaxHealth);
			return true;
		end
	end

	return false;
end

function ExperienceHandler:Strength(veterancy, prestige)
	local firstLadder = #self.activity.units.veterancyThresholds;
	local steps = prestige * firstLadder + veterancy;

	return 1 + math.min(steps, firstLadder) * 0.1 + math.max(0, steps - firstLadder) * 0.014;
end

function ExperienceHandler:SetVeterancy(actor, veterancy, prestige)
	prestige = prestige or actor:GetNumberValue("VW_Prestige");
	local strength = self:Strength(veterancy, prestige);
	local factor = strength / (actor:NumberValueExists("VW_Strength") and actor:GetNumberValue("VW_Strength") or 1);
	local sqrtFactor = math.sqrt(factor);
	actor:SetNumberValue("VW_Veterancy", veterancy);
	actor:SetNumberValue("VW_Prestige", prestige);
	actor:SetNumberValue("VW_Strength", strength);

	actor.Perceptiveness = actor.Perceptiveness * factor;
	actor.ImpulseDamageThreshold = actor.ImpulseDamageThreshold * factor;
	actor.GibImpulseLimit = actor.GibImpulseLimit * factor;
	actor.GibWoundLimit = actor.GibWoundLimit * factor;
	actor.DamageMultiplier = actor.DamageMultiplier / factor;

	for attachable in actor.Attachables do
		attachable.GibImpulseLimit = attachable.GibImpulseLimit * factor;
		attachable.GibWoundLimit = attachable.GibWoundLimit * factor;
		attachable.DamageMultiplier = attachable.DamageMultiplier / factor;
		attachable.JointStrength = attachable.JointStrength * factor;
	end

	local human = IsAHuman(actor) and ToAHuman(actor) or nil;

	if human then
		for _, armName in ipairs{ "FGArm", "BGArm" } do
			local arm = human[armName];

			if arm then
				arm.GripStrength = arm.GripStrength * factor;
				arm.ThrowStrength = arm.ThrowStrength * sqrtFactor;
			end
		end
	end

	local crab = IsACrab(actor) and ToACrab(actor) or nil;
	local commonActor = human or crab;

	if commonActor then
		-- AHuman's SetLimbPathTravelSpeed only writes the foreground leg's path.
		-- TODO: For the next release, AHuman's SetLimbPathTravelSpeed should write the background leg's path too.
		for _, movementState in ipairs{ Actor.WALK, Actor.RUN } do
			commonActor:SetLimbPathTravelSpeed(movementState, commonActor:GetLimbPathTravelSpeed(movementState) * sqrtFactor);
			commonActor:SetLimbPathPushForce(movementState, commonActor:GetLimbPathPushForce(movementState) * sqrtFactor);
		end

		local jetpack = commonActor.Jetpack;

		if jetpack then
			jetpack.JetTimeTotal = jetpack.JetTimeTotal * factor;

			for emission in jetpack.Emissions do
				emission.ParticlesPerMinute = emission.ParticlesPerMinute * sqrtFactor;
				emission.BurstSize = math.floor(emission.BurstSize * sqrtFactor + 0.5);
			end
		end
	end
end

function ExperienceHandler:GiveRandomExperienceReward(diff)
	local activity = self.activity;
	local exppts = 150 + math.random(350);

	if diff ~= nil then
		exppts = activity.missionBoard.calculateReward(activity, diff, 250);
	end

	local levelUp = self:AwardBrainExperience(exppts);

	table.insert(activity.reportData, tostring(exppts) .. " exp gained.");

	if levelUp then
		table.insert(activity.reportData, "Brain" .. (activity.PlayerCount > 1 and "s" or "") .. " leveled up!");
	end

	activity.missionBoard.saveMissionReport(activity, activity.reportData);
end

function ExperienceHandler:AwardBrainExperience(experience, player)
	local activity = self.activity;
	local gameState = activity.GS;
	local expPerLevel = activity.constants.ExpPerLevel;
	local levelUp = false;

	for player = player or Activity.PLAYER_1, player or (Activity.MAXPLAYERCOUNT - 1) do
		if activity:PlayerActive(player) and activity:PlayerHuman(player) then
			local curexp = tonumber(gameState["Brain" .. player .. "Exp"]);
			local cursklpts = tonumber(gameState["Brain" .. player .. "SkillPoints"]);
			local curlvl = tonumber(gameState["Brain" .. player .. "Level"]);

			curexp = curexp + experience;

			while math.floor(curexp / expPerLevel) > 0 do
				if curlvl < activity.constants.MaxLevel then
					curexp = curexp - expPerLevel;
					cursklpts = cursklpts + 1;
					curlvl = curlvl + 1;
					levelUp = true;
				else
					curexp = 0;
					break;
				end
			end

			gameState["Brain" .. player .. "SkillPoints"] = cursklpts;
			gameState["Brain" .. player .. "Exp"] = curexp;
			gameState["Brain" .. player .. "Level"] = curlvl;
		end
	end

	return levelUp;
end

return ExperienceHandler;
