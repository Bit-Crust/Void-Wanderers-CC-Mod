local ExperienceHandler = {};

function ExperienceHandler:Initialize(activity)
	self.activity = activity;
	self.xpSound = CreateSoundContainer("Geiger Click", "Base.rte");
	self.levelUpSound = CreateSoundContainer("Confirm", "Base.rte");
	self.foes = {};
	self.killClaimRange = 50 + (FrameMan.PlayerScreenWidth + FrameMan.PlayerScreenHeight) * 0.3;
	self.damageTimer = Timer();
	self.damageTimer:SetSimTimeLimitS(activity.constants.DamageExperienceInterval);
end

function ExperienceHandler:Update()
	self:CreditKills();
	self:WatchFoes();

	for actor in MovableMan.Actors do
		self:LevelUp(actor);
		self:UpdatePrestige(actor);
	end

	if self.damageTimer:IsPastSimTimeLimit() then
		self.damageTimer:Reset();
		self:CreditDamage();
	end
end

--What a foe was worth and where it was, for when it is gone.
function ExperienceHandler:WatchFoes()
	for actor in MovableMan.Actors do
		if actor.Team ~= Activity.TEAM_1 and actor.Pos.Y > 0 then
			if not actor:NumberValueExists("VW_FragValue") then
				local veterancy = actor:GetNumberValue("VW_Veterancy");
				local prestige = actor:GetNumberValue("VW_Prestige");
				local veterancyFactor = 1 + veterancy / #self.activity.units.veterancyThresholds;

				actor:SetNumberValue("VW_FragValue", math.abs(actor:GetGoldValue(0, 1, 1)) * veterancyFactor * math.sqrt(1 + prestige) / 2);
			end

			table.insert(self.foes, { id = actor.UniqueID, value = actor:GetNumberValue("VW_FragValue"), viewPoint = actor.ViewPoint });
		end
	end
end

function ExperienceHandler:CreditKills()
	for _, foe in ipairs(self.foes) do
		local actor = MovableMan:FindObjectByUniqueID(foe.id);

		if not (actor and MovableMan:IsActor(actor)) then
			self:CreditKill(foe);
		end
	end

	self.foes = {};
end

--Whoever was near enough shares in a kill, and gains more of it the closer they were and the worse off they are.
function ExperienceHandler:CreditKill(foe)
	local units = self.activity.units;
	local claimants = {};

	for actor in MovableMan.Actors do
		if actor.Team == Activity.TEAM_1 and (IsAHuman(actor) or IsACrab(actor)) and not units.isAlly(actor) then
			local offset = SceneMan:ShortestDistance(actor.ViewPoint, foe.viewPoint, true);

			if offset:MagnitudeIsLessThan(self.killClaimRange) then
				local distance = offset.Magnitude;

				if offset:MagnitudeIsGreaterThan(actor.Radius) then
					for _, point in ipairs{ actor.ViewPoint + offset * 0.2, foe.viewPoint - offset * 0.2 } do
						local material = SceneMan:GetMaterialFromID(SceneMan:GetTerrMatter(point.X, point.Y));
						distance = distance + math.floor(material.StructuralIntegrity ^ 0.5);
					end
				end

				table.insert(claimants, { actor = actor, distance = distance });
			end
		end
	end

	for _, claimant in ipairs(claimants) do
		local actor = claimant.actor;
		local risk = 3 - math.min(actor.Health / actor.MaxHealth + claimant.distance / self.killClaimRange, 2);
		local damping = 10 + math.abs(actor:GetGoldValue(0, 0.2, 0.2));
		local gain = math.ceil(foe.value / #claimants / damping * risk);

		if gain > 0 then
			if units.isPlayerBrain(actor) then
				local levelUp = self:AwardBrainExperience(gain, actor:GetNumberValue("VW_BrainOfPlayer") - 1);
				local effect = self.activity.spawning.createTextEffect("+" .. gain .. " exp" .. (levelUp and "\nLEVEL UP!" or ""));

				if effect then
					effect.Pos = actor.AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
					MovableMan:AddParticle(effect);
				end
			elseif not units.isBrain(actor) then
				self:GiveXP(actor, gain);
			end
		end
	end
end

function ExperienceHandler:CreditDamage()
	for actor in MovableMan.Actors do
		if self.activity.units.isCommonUnit(actor) and actor.Team == Activity.TEAM_1 then
			local damage = (actor.PrevHealth - actor.Health) / actor.MaxHealth;
			local gain = damage * math.sqrt(25 + (actor.Vel + actor.PrevVel).Magnitude);

			if gain >= 1 then
				self:GiveXP(actor, gain);
			end
		end
	end
end

--A unit of the highest veterancy may claim prestige from its pie menu, which starts it over and has its player name it.
function ExperienceHandler:UpdatePrestige(actor)
	local canClaim = actor:GetNumberValue("VW_Veterancy") >= #self.activity.units.veterancyThresholds;
	local slice = actor.PieMenu:GetFirstPieSliceByPresetName("Claim Prestige PieSlice");

	if canClaim and not slice then
		slice = CreatePieSlice("Claim Prestige PieSlice", "VoidWanderers.rte");

		if actor.PieMenu:AddPieSliceIfPresetNameIsUnique(slice, self.activity) then
			slice.Enabled = true;
		end
	elseif slice and not canClaim then
		actor.PieMenu:RemovePieSlice(slice);
	end

	if canClaim and actor:NumberValueExists("VW_AttemptPrestige") then
		local controller = actor:GetController();

		actor:RemoveNumberValue("VW_AttemptPrestige");
		actor:RemoveWounds(actor.WoundCount);
		actor.Health = actor.MaxHealth;
		actor:SetNumberValue("VW_XP", 0);
		self:SetVeterancy(actor, 0, actor:GetNumberValue("VW_Prestige") + 1);

		if controller:IsMouseControlled() or controller:IsKeyboardOnlyControlled() then
			self.activity.naming:Begin(actor, controller.Player);
		end
	end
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
	actor:SetNumberValue("VW_Veterancy", veterancy);
	actor:SetNumberValue("VW_Prestige", prestige);
	actor:SetNumberValue("VW_Strength", strength);

	actor.Perceptiveness = actor.Perceptiveness * factor;
	actor.ImpulseDamageThreshold = actor.ImpulseDamageThreshold * factor;
	actor.GibImpulseLimit = actor.GibImpulseLimit * factor;
	actor.GibWoundLimit = actor.GibWoundLimit * factor;
	actor.DamageMultiplier = actor.DamageMultiplier / factor;

	for attachable in actor.Attachables do
		self.activity.units.strengthenPart(attachable, factor);
	end

	local commonActor = IsAHuman(actor) and ToAHuman(actor) or IsACrab(actor) and ToACrab(actor) or nil;

	if commonActor then
		local sqrtFactor = math.sqrt(factor);

		-- AHuman's SetLimbPathTravelSpeed only writes the foreground leg's path.
		-- TODO: For the next release, AHuman's SetLimbPathTravelSpeed should write the background leg's path too.
		for _, movementState in ipairs{ Actor.WALK, Actor.RUN } do
			commonActor:SetLimbPathTravelSpeed(movementState, commonActor:GetLimbPathTravelSpeed(movementState) * sqrtFactor);
			commonActor:SetLimbPathPushForce(movementState, commonActor:GetLimbPathPushForce(movementState) * sqrtFactor);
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
	local expPerLevel = activity.constants.ExpPerLevel;
	local levelUp = false;

	for player = player or Activity.PLAYER_1, player or (Activity.MAXPLAYERCOUNT - 1) do
		local brain = activity.units.getPlayerBrain(activity, player);

		if brain then
			local curexp = brain:GetNumberValue("VW_BrainExperience") + experience;
			local cursklpts = brain:GetNumberValue("VW_SkillPoints");
			local curlvl = brain:GetNumberValue("VW_BrainLevel");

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

			brain:SetNumberValue("VW_BrainExperience", curexp);
			brain:SetNumberValue("VW_SkillPoints", cursklpts);
			brain:SetNumberValue("VW_BrainLevel", curlvl);
		end
	end

	return levelUp;
end

return ExperienceHandler;
