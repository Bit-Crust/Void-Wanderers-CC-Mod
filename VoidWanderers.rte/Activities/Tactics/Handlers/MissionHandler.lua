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

function MissionHandler:DeployGenericMissionEnemies(setnumber, setname, plr, team, spawnrate)
	local deployments = {};

	table.insert(deployments, { PointName = "Turret", Presets = { self.activity.constants.PresetTypes.TURRET } });
	table.insert(deployments, { PointName = "Sniper", Presets = { self.activity.constants.PresetTypes.SNIPER } });
	table.insert(deployments, { PointName = "Heavy", Presets = { self.activity.constants.PresetTypes.HEAVY1, self.activity.constants.PresetTypes.HEAVY2 } });
	table.insert(deployments, { PointName = "Shotgun", Presets = { self.activity.constants.PresetTypes.SHOTGUN } });
	table.insert(deployments, { PointName = "Armor", Presets = { self.activity.constants.PresetTypes.ARMOR1, self.activity.constants.PresetTypes.ARMOR2 } });
	table.insert(deployments, { PointName = "Rifle", Presets = { self.activity.constants.PresetTypes.INFANTRY1, self.activity.constants.PresetTypes.INFANTRY2 } });
	table.insert(deployments, { PointName = "Any", Presets = nil });

	local baseEffectiveArea = 0;
	local baseBoxes = self.activity.sceneData[self.activity.sceneAreas.pointAreaName(setname, setnumber, "Base")] or {};
	local deckBoxes = self.activity.sceneData[self.activity.sceneAreas.pointAreaName(setname, setnumber, "Deck")] or {};

	for _, box in ipairs(baseBoxes) do
		baseEffectiveArea = baseEffectiveArea + box.width * box.height;
	end

	for _, box in ipairs(deckBoxes) do
		baseEffectiveArea = baseEffectiveArea + box.width * box.height / 2;
	end

	-- At maximum spawn rate, one actor for every small room.
	local moduleArea = self.activity.constants.ModuleSize ^ 2;
	local totalUnits = baseEffectiveArea / moduleArea / 4;
	local unitsPerSpecialization = totalUnits / #deployments;

	for i = 1, #deployments do
		local deployment = deployments[i];

		local usablePositions = self.activity.missionPoints.getPointsArray(self.activity.pts, setname, setnumber, deployment.PointName);
		local count = math.max(1, math.floor(unitsPerSpecialization * spawnrate));
		local positions = self.activity.selection.randomSampleOfList(usablePositions, count);

		for j = 1, #positions do
			local newUnit = {};

			newUnit.Preset = deployment.Presets and deployment.Presets[math.random(#deployment.Presets)] or math.random(self.activity.constants.PresetTypes.ARMOR2);
			newUnit.Team = team;
			newUnit.Player = plr;
			newUnit.Pos = positions[j];
			newUnit.Ally = team == Activity.TEAM_1;
			newUnit.AIMode = (not SceneMan:CastStrengthRay(positions[j] + Vector(-50, 0), Vector(100, 0), 40, Vector(), 10, rte.grassID, true)) and Actor.AIMODE_PATROL or Actor.AIMODE_SENTRY;

			self:SpawnViaTable(newUnit);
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
			local brain = activity.playerBrains[player + 1] and activity.playerBrains[player + 1]:actor();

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
