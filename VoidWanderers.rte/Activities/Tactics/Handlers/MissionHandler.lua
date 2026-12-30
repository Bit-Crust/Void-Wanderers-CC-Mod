local MissionHandler = {};

function MissionHandler:Initialize(activity)
	self.activity = activity;
	self.itemRemoveQueue = {};
end

function MissionHandler:Update()
	local queued = table.remove(self.itemRemoveQueue, 1);

	if not queued then
		return;
	end

	local actor = queued.actor;
	local itemPreset = queued.preset;

	if not (MovableMan:IsActor(actor) and actor.ClassName == "AHuman" and actor:HasObject(itemPreset)) then
		return;
	end

	local human = ToAHuman(actor);

	if human.EquippedItem and human.EquippedItem.PresetName == itemPreset then
		human.EquippedItem.ToDelete = true;
	elseif human.EquippedBGItem and human.EquippedBGItem.PresetName == itemPreset then
		human.EquippedBGItem.ToDelete = true;
	else
		actor:RemoveInventoryItem(itemPreset);
	end
end

function MissionHandler:AddPreEquippedItemsToRemovalQueue(actor)
	for _, preset in ipairs(self.activity.registry.removedItems[actor.PresetName] or {}) do
		table.insert(self.itemRemoveQueue, { actor = actor, preset = preset });
	end
end

function MissionHandler:SpawnViaTable(nm)
	local actor = self.activity.spawning.makeUnitWithPreset(self.activity, nm.Player, nm.Preset);

	if actor then
		if nm.Team then
			actor.Team = nm.Team;
		end

		if nm.Pos then
			actor.Pos = nm.Pos;
		end

		if nm.AIMode then
			actor.AIMode = nm.AIMode;
		end

		if nm.Name then
			actor:SetStringValue("VW_Name", nm.Name);
		end

		if nm.Ally then
			self.activity.units.setAlly(actor, true, nm.Employer or nm.Player);
		end

		actor.HFlipped = math.random() < 0.5;
		MovableMan:AddActor(actor);
	end

	return actor;
end

--Units are dealt out to the kinds of post in turn. There are always fewer than there are posts, so none shares its own.
function MissionHandler:DeployGenericMissionEnemies(setnumber, setname, plr, team, density)
	local activity = self.activity;
	local deployments, posts = activity.garrisons.posts(activity, activity.pts, setname, setnumber);
	local remaining = math.min(posts, activity.garrisons.unitCount(activity, activity.garrisons.rooms(activity, activity.sceneData, setname, setnumber), posts, density));

	deployments = activity.selection.randomSampleOfList(deployments, #deployments);

	for _, deployment in ipairs(deployments) do
		deployment.Points = activity.selection.randomSampleOfList(deployment.Points, #deployment.Points);
		deployment.Beside = activity.selection.randomSampleOfList(deployment.Beside, #deployment.Beside);
	end

	while remaining > 0 do
		for _, deployment in ipairs(deployments) do
			local post = remaining > 0 and (table.remove(deployment.Points) or table.remove(deployment.Beside));

			if post then
				remaining = remaining - 1;

				self:SpawnViaTable{
					Preset = deployment.Presets and deployment.Presets[math.random(#deployment.Presets)] or math.random(activity.constants.PresetTypes.ARMOR2),
					Team = team,
					Player = plr,
					Pos = post,
					Ally = team == Activity.TEAM_1,
					AIMode = (not SceneMan:CastStrengthRay(post + Vector(-50, 0), Vector(100, 0), 40, Vector(), 10, rte.grassID, true)) and Actor.AIMODE_PATROL or Actor.AIMODE_SENTRY,
				};
			end
		end
	end
end

--One commander for each player, in order of rank, on the points in their order and again from the first if they run out. Each is at most half the level of the one before, and at level 0 has no powers.
function MissionHandler:SpawnCommanders(participant, points, level, aiMode)
	local activity = self.activity;
	local faction = activity.factions.getPlayerFaction(activity, participant);
	local commanders = {};

	for i = 1, #points > 0 and activity.PlayerCount or 0 do
		local commander = activity.spawning.makeCommander(activity, faction, true, level);

		if commander then
			commander.Team = Activity.TEAM_2;
			commander.Pos = points[(i - 1) % #points + 1];
			commander.AIMode = aiMode;
			MovableMan:AddActor(commander);
			table.insert(commanders, MOHandle(commander));
		end

		level = math.random(0, math.floor(level / 2));
	end

	return commanders;
end

-- TODO: make actual mine deployment areas
function MissionHandler:DeployInfantryMines(team, rate)
	local points = {};

	for actor in MovableMan.AddedActors do
		if actor.Team == team and IsAHuman(actor) then
			table.insert(points, actor.Pos);
		end
	end

	local randomPoints = self.activity.selection.randomSampleOfList(points, math.floor(#points * rate));

	for _, pos in pairs(randomPoints) do
		local mine = CreateMOSRotating("Anti Personnel Mine Active", "Base.rte");
		mine.Pos = pos;
		mine.Team = team;
		mine.Sharpness = team;
		mine.IgnoresTeamHits = true;
		mine.Vel = Vector(0, 10):RadRotate(RangeRand(-2, 2));
		MovableMan:AddParticle(mine);
	end
end

function MissionHandler:ScatterCrates()
	local activity = self.activity;
	local points = activity.missionPoints.getPointsArray(activity.pts, "Deployment", activity.missionDeploySet, "Crate");
	local amount = math.min(math.ceil(activity.constants.CratesRate * #points), #points);
	local positions = activity.selection.randomSampleOfList(points, amount);

	for i = 1, #positions do
		local cachePreset = math.random() < activity.constants.ActorCratesRate and "Crate" or "Case";
		local cacheClass = (cachePreset == "Case" and math.random() < 0.01) and "AHuman" or "Attachable";
		local cache = nil;

		if cacheClass == "AHuman" then
			cache = CreateAHuman(cachePreset, activity.ModuleName);
		else
			cache = CreateAttachable(cachePreset, activity.ModuleName);
		end

		if cache then
			cache.Pos = positions[i] + Vector(math.random(-10, 10), math.random(-3, 3));
			cache.RotAngle = math.random() * 0.6 - 0.3;

			if math.random() < activity.constants.CrateRandomLocationsRate then
				local materialThreshold = 100;
				local airPenalty = 50;
				local surroundingStrength = 0;
				local paddingX = SceneMan.SceneWrapsX and 0 or 50;
				local paddingY = SceneMan.SceneWrapsY and 0 or 50;
				local potentialX = math.random(paddingX, SceneMan.SceneWidth - paddingX);
				local potentialY = math.random(paddingY, SceneMan.SceneHeight - paddingY);
				local terrCheck = SceneMan:GetTerrMatter(potentialX, potentialY);

				if terrCheck == rte.airID then
					potentialY = potentialY + SceneMan:FindAltitude(Vector(potentialX, potentialY), 0, 0);
					potentialY = math.random(potentialY, SceneMan.SceneHeight - 50);
					terrCheck = SceneMan:GetTerrMatter(potentialX, potentialY);
				end

				if terrCheck ~= rte.airID then
					surroundingStrength = surroundingStrength + SceneMan:GetMaterialFromID(terrCheck).StructuralIntegrity;
					local radius = cache.Radius;
					local dots = 5;

					for i = 1, dots do
						local theta = (math.pi * 2) * (i / dots);
						local checkX = potentialX + radius * math.cos(theta);
						local checkY = potentialY + radius * math.sin(theta);
						terrCheck = SceneMan:GetTerrMatter(checkX, checkY);
						surroundingStrength = surroundingStrength + SceneMan:GetMaterialFromID(terrCheck).StructuralIntegrity;

						if terrCheck == rte.airID then
							surroundingStrength = surroundingStrength + airPenalty;
						end
					end

					if surroundingStrength < materialThreshold * (1 + dots) then
						cache.Pos = Vector(potentialX, potentialY);
						cache.RotAngle = math.random() * math.pi * 2;
					end
				end
			end

			cache.PinStrength = cache.GibImpulseLimit * 0.1;

			MovableMan:AddMO(cache);
		end
	end
end

function MissionHandler:GiveMissionRewards()
	local activity = self.activity;
	local mission = activity.mission;
	local reportData = activity.reportData;

	print("MISSION COMPLETED");
	if mission.missionContractor then
		activity.participants[mission.missionContractor].reputation = activity.participants[mission.missionContractor].reputation + mission.reputationReward;
	end
	if mission.missionTarget then
		activity.participants[mission.missionTarget].reputation = activity.participants[mission.missionTarget].reputation - math.ceil(mission.reputationReward * activity.constants.ReputationPenaltyRatio);
	end

	activity.economy.changePlayerGold(activity, mission.goldReward);

	local market = activity.blackMarkets["Station Ypsilon-2"];

	if market and market.actorsRefreshTime and (market.actorsRefreshTime + activity.constants.BlackMarketRefreshInterval) * RangeRand(0.5, 0.75) < activity.blackMarketTimer.ElapsedSimTimeS then
		market.actorsRefreshTime = nil;
	end

	reportData[#reportData + 1] = "MISSION COMPLETED";
	if mission.goldReward > 0 then
		reportData[#reportData + 1] = tostring(mission.goldReward) .. "oz of gold received";
	end

	local exppts = mission.experienceReward or math.floor((mission.reputationReward + mission.goldReward) / 8);

	local levelUp = false;

	if activity.areBrainsOnMission then
		levelUp = activity.experienceHandler:AwardBrainExperience(exppts);

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local brain = activity.brains.handles[player + 1] and activity.brains.handles[player + 1]:actor();

			if brain then
				local effect = activity.spawning.createTextEffect("+" .. exppts .. " exp" .. (levelUp and "\nLEVEL UP!" or ""));

				if effect then
					effect.Pos = brain.AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
					MovableMan:AddParticle(effect);
				end
			end
		end

		reportData[#reportData + 1] = tostring(exppts) .. " exp received";

		if levelUp then
			local s = "";

			if activity.PlayerCount > 1 then
				s = "s";
			end

			reportData[#reportData + 1] = "Brain" .. s .. " leveled up!";
		end
	end

	local actors = {};

	for actor in MovableMan.Actors do
		if activity.units.isCommonUnit(actor) and actor.Team == Activity.TEAM_1 then
			table.insert(actors, actor);
		end
	end

	activity.missionCombo = activity.missionCombo and activity.missionCombo + 1 or 1;
	local comboMult = math.sqrt(activity.missionCombo);

	if #actors > 0 then
		local gains = (1 + exppts * 0.1) * comboMult;

		for _, actor in pairs(actors) do
			activity.experienceHandler:GiveXP(actor, gains);
		end
	end

	if mission.reputationReward > 0 then
		reportData[#reportData + 1] = "+"
			.. mission.reputationReward
			.. " "
			.. activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, mission.missionContractor)].FriendlyName
			.. " reputation";
		if mission.missionTarget then
			reportData[#reportData + 1] = "-"
				.. math.ceil(mission.reputationReward * activity.constants.ReputationPenaltyRatio)
				.. " "
				.. activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, mission.missionTarget)].FriendlyName
				.. " reputation";
		end
	end

	if activity.missionCombo > 1 then
		reportData[#reportData + 1] = "Completion streak: "
			.. activity.missionCombo
			.. " / XP multiplier: "
			.. math.floor(comboMult * 10 + 0.5) * 0.1
			.. "x";
	end
end

function MissionHandler:GiveMissionPenalties()
	local activity = self.activity;
	local mission = activity.mission;
	local reportData = activity.reportData;

	print("MISSION FAILED");
	if mission.missionContractor then
		activity.participants[mission.missionContractor].reputation = activity.participants[mission.missionContractor].reputation - math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio);
	end
	if mission.missionTarget then
		activity.participants[mission.missionTarget].reputation = activity.participants[mission.missionTarget].reputation - math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio);
	end

	reportData[#reportData + 1] = "MISSION FAILED";

	activity.missionCombo = 0;
	if mission.reputationReward > 0 then
		reportData[#reportData + 1] = "-"
			.. math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio)
			.. " "
			.. activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, mission.missionContractor)].FriendlyName
			.. " reputation";
		reportData[#reportData + 1] = "-"
			.. math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio)
			.. " "
			.. activity.registry.presets.Faction[activity.factions.getPlayerFaction(activity, mission.missionTarget)].FriendlyName
			.. " reputation";
	end
end

--A new scene's doors are still among the added actors. They are gathered first, since removing one disturbs the list it is in.
function MissionHandler:WreckDoors(chance)
	local doors = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.ClassName == "ADoor" then
			table.insert(doors, actor);
		end
	end end

	for _, door in ipairs(doors) do
		door.Team = Activity.NOTEAM;

		if math.random() < chance then
			local attachables = {};

			for attachable in door.Attachables do
				table.insert(attachables, attachable);
			end

			for _, attachable in ipairs(attachables) do
				door:RemoveAttachable(attachable, false, false);
			end

			door.BodyHitSound = nil;
			door.AlarmSound = nil;
			door.PainSound = nil;
			door.DeathSound = nil;
			door.GibSound = nil;
			-- Ensures no EXP is mistakenly given
			MovableMan:AddParticle(MovableMan:RemoveActor(door));
			door:GibThis();
		end
	end
end

return MissionHandler;
