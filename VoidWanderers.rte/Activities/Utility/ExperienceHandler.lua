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

			if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, CF.PlayerTeam) then
				local effect = CF.CreateTextEffect("+" .. xp .. " xp" .. (levelUp and "\nLEVEL UP!" or ""));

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
		local nextRank = CF.Ranks[rank + 1];

		while nextRank and experience >= nextRank do
			levelUp = levelUp + 1;
			rank = rank + 1;
			nextRank = CF.Ranks[rank + 1];
		end

		if levelUp > 0 then
			if not self.levelUpSound:IsBeingPlayed() then
				self.levelUpSound:Play(actor.Pos);
			end

			local prestige = actor:GetNumberValue("VW_Prestige");
			local oldRank = actor:GetNumberValue("VW_Rank");
			CF.BuffActor(actor, 1 / (1 + (oldRank + math.sqrt(prestige)) * 0.1 * math.sqrt(prestige * 0.1 + 1)));
			actor:SetNumberValue("VW_Rank", rank);
			CF.BuffActor(actor, 1 + (rank + math.sqrt(prestige)) * 0.1 * math.sqrt(prestige * 0.1 + 1));
			actor:FlashWhite(50);
			actor.Health = math.min(actor.Health * 1.5, actor.MaxHealth);
			return true;
		end
	end

	return false;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function ExperienceHandler:GiveRandomExperienceReward(diff)
	local activity = self.activity;
	local exppts = 150 + math.random(350);

	if diff ~= nil then
		exppts = CF.CalculateReward(diff, 250);
	end

	local levelUp = CF.AwardBrainExperience(activity.GS, exppts);

	table.insert(activity.reportData, tostring(exppts) .. " exp gained.");

	if levelUp then
		table.insert(activity.reportData, "Brain" .. (activity.PlayerCount > 1 and "s" or "") .. " leveled up!");
	end

	CF.SaveMissionReport(activity.GS, activity.reportData);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return ExperienceHandler;
