local ExperienceHandler = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ExperienceHandler:Initialize(activity)
	self.activity = activity;
	self.xpSound = CreateSoundContainer("Geiger Click", "Base.rte");
	self.levelUpSound = CreateSoundContainer("Confirm", "Base.rte");
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ExperienceHandler:GiveXP(actor, xp)
	if actor then
		xp = math.floor(xp / math.sqrt(1 + actor:GetNumberValue("VW_Prestige")));

		if xp > 0 then
			self.xpSound:Play(actor.Pos);
			local newXP = actor:GetNumberValue("VW_XP") + xp;
			actor:SetNumberValue("VW_XP", newXP);

			local levelUp = self:LevelUp(actor);

			if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, self.activity.constants.PlayerTeam) then
				local effect = self.activity.spawning.createTextEffect("+" .. xp .. " xp" .. (levelUp and "\nLEVEL UP!" or ""));

				if
					actor:IsPlayerControlled()
					and SceneMan
						:ShortestDistance(actor.EyePos, actor.ViewPoint, true)
						:MagnitudeIsGreaterThan(
							math.min(FrameMan.PlayerScreenWidth, FrameMan.PlayerScreenHeight) * 0.5 - 25
						)
				then
					effect.Pos = actor.ViewPoint + Vector(0, -math.random(5))
				else
					effect.Pos = actor.AboveHUDPos + Vector(math.random(-5, 5), -math.random(5))
				end

				MovableMan:AddParticle(effect);
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ExperienceHandler:LevelUp(actor)
	if actor then
		local experience = actor:GetNumberValue("VW_XP");
		local rank = actor:GetNumberValue("VW_Rank");
		local levelUp = 0;
		local nextRank = self.activity.units.ranks[rank + 1];

		while nextRank and experience >= nextRank do
			levelUp = levelUp + 1;
			rank = rank + 1;
			nextRank = self.activity.units.ranks[rank + 1];
		end

		if levelUp > 0 then
			if not self.levelUpSound:IsBeingPlayed() then
				self.levelUpSound:Play(actor.Pos);
			end

			self:SetRank(actor, rank);
			actor:FlashWhite(50);
			actor.Health = math.min(actor.Health * 1.5, actor.MaxHealth);
			return true;
		end
	end

	return false;
end
-----------------------------------------------------------------------
-- Set an actor's rank and prestige, rescaling their buff to match
-----------------------------------------------------------------------
function ExperienceHandler:SetRank(actor, rank, prestige)
	prestige = prestige or actor:GetNumberValue("VW_Prestige");
	local rankFactor = 1 + (rank + math.sqrt(prestige)) * 0.1 * math.sqrt(prestige * 0.1 + 1);
	local factor = rankFactor / (actor:NumberValueExists("VW_RankFactor") and actor:GetNumberValue("VW_RankFactor") or 1);
	local sqrtFactor = math.sqrt(factor);
	actor:SetNumberValue("VW_Rank", rank);
	actor:SetNumberValue("VW_Prestige", prestige);
	actor:SetNumberValue("VW_RankFactor", rankFactor);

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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
-- Award experience to one player's brain, or to every human player's
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return ExperienceHandler;
