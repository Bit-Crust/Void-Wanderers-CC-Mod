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
	for _, preset in ipairs(self.activity.registry.itemsToRemove[actor.PresetName] or {}) do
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

	for i = 1, #deployments do
		local deployment = deployments[i];

		local usablePositions = self.activity.missionPoints.getPointsArray(self.activity.Pts, setname, setnumber, deployment.PointName);
		local count = math.max(math.floor(spawnrate * #usablePositions), 1);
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
		local commander = activity.spawning.makeRPGBrain(activity, faction, true, level);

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

--What a craft has just taken aboard can't be reached until its hatch closes, so a handle that finds nothing may still be of a living commander.
function MissionHandler:RemoveDeadCommanders(commanders)
	for i = #commanders, 1, -1 do
		local commander = commanders[i]();

		if commander and commander:IsDead() or commanders[i].dead then
			table.remove(commanders, i);
		end
	end
end

function MissionHandler:ObtainBaseBoxes(setname, setnumber)
	local boxes = {};
	local corners = self.activity.missionPoints.getPointsArray(self.activity.Pts, setname, setnumber, "Base");

	for i = 1, #corners, 2 do
		local c1, c2 = corners[i], corners[i + 1];

		if c1.X > c2.X then
			if c1.Y > c2.Y then
				table.insert(boxes, Box(c1.X, c1.Y, SceneMan.Scene.Width, SceneMan.Scene.Height));
				table.insert(boxes, Box(0, c1.Y, c2.X, SceneMan.Scene.Height));
				table.insert(boxes, Box(c1.X, 0, SceneMan.Scene.Width, c2.Y));
				table.insert(boxes, Box(0, 0, c2.X, c2.Y));
			else
				table.insert(boxes, Box(c1.X, c1.Y, SceneMan.Scene.Width, c2.Y));
				table.insert(boxes, Box(0, c1.Y, c2.X, c2.Y));
			end
		else
			if c1.Y > c2.Y then
				table.insert(boxes, Box(c1.X, c1.Y, c2.X, SceneMan.Scene.Height));
				table.insert(boxes, Box(c1.X, 0, c2.X, c2.Y));
			else
				table.insert(boxes, Box(c1.X, c1.Y, c2.X, c2.Y));
			end
		end
	end

	return boxes;
end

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

function MissionHandler:GiveMissionRewards(disablepenalties)
	local activity = self.activity;
	local GS = activity.GS;
	local mission = activity.mission;
	local reportData = activity.reportData;

	print("MISSION COMPLETED");
	GS["Participant" .. mission.missionContractor .. "Reputation"] = tonumber(
		GS["Participant" .. mission.missionContractor .. "Reputation"]
	) + mission.reputationReward;
	if not disablepenalties then
		GS["Participant" .. mission.missionTarget .. "Reputation"] = tonumber(
			GS["Participant" .. mission.missionTarget .. "Reputation"]
		) - math.ceil(mission.reputationReward * activity.constants.ReputationPenaltyRatio);
	end

	activity.economy.changePlayerGold(activity, mission.goldReward);

	GS["BlackMarket" .. "Station Ypsilon-2" .. "LastRefresh"] = nil;

	if GS["BlackMarket" .. "Station Ypsilon-2" .. "ActorsLastRefresh"] ~= nil then
		local last = tonumber(GS["BlackMarket" .. "Station Ypsilon-2" .. "ActorsLastRefresh"]);
		if (last + activity.constants.BlackMarketRefreshInterval) * RangeRand(0.5, 0.75) < tonumber(GS["Time"]) then
			GS["BlackMarket" .. "Station Ypsilon-2" .. "ActorsLastRefresh"] = nil;
		end
	end

	reportData[#reportData + 1] = "MISSION COMPLETED";
	if mission.goldReward > 0 then
		reportData[#reportData + 1] = tostring(mission.goldReward) .. "oz of gold received";
	end

	local exppts = math.floor((mission.reputationReward + mission.goldReward) / 8);

	local levelUp = false;

	if GS["BrainsOnMission"] == "True" then
		levelUp = activity.experienceHandler:AwardBrainExperience(exppts);

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local brain = MovableMan:FindObjectByUniqueID(activity.playerBrainIDs[player + 1] or -1);

			if brain then
				local effect = activity.spawning.createTextEffect("+" .. exppts .. " exp" .. (levelUp and "\nLEVEL UP!" or ""));

				if effect then
					effect.Pos = ToActor(brain).AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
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
			.. activity.registry.factions[activity.factions.getPlayerFaction(activity, mission.missionContractor)].name
			.. " reputation";
		if not disablepenalties then
			reportData[#reportData + 1] = "-"
				.. math.ceil(mission.reputationReward * activity.constants.ReputationPenaltyRatio)
				.. " "
				.. activity.registry.factions[activity.factions.getPlayerFaction(activity, mission.missionTarget)].name
				.. " reputation";
		end
		if activity.missionCombo > 1 then
			reportData[#reportData + 1] = "Completion streak: "
				.. activity.missionCombo
				.. " / XP multiplier: "
				.. math.floor(comboMult * 10 + 0.5) * 0.1
				.. "x";
		end
	end
end

function MissionHandler:GiveMissionPenalties()
	local activity = self.activity;
	local GS = activity.GS;
	local mission = activity.mission;
	local reportData = activity.reportData;

	print("MISSION FAILED");
	if mission.missionContractor then
		GS["Participant" .. mission.missionContractor .. "Reputation"] = tonumber(
			GS["Participant" .. mission.missionContractor .. "Reputation"]
		) - math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio);
	end
	if mission.missionTarget then
		GS["Participant" .. mission.missionTarget .. "Reputation"] = tonumber(
			GS["Participant" .. mission.missionTarget .. "Reputation"]
		) - math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio);
	end

	reportData[#reportData + 1] = "MISSION FAILED";

	activity.missionCombo = 0;
	local loss = math.floor((mission.reputationReward + mission.goldReward) * 0.005);
	for actor in MovableMan.Actors do
		if activity.units.isCommonUnit(actor) and actor.Team == Activity.TEAM_1 then
			activity.experienceHandler:GiveXP(actor, -(loss + actor:GetNumberValue("VW_XP") * 0.1));
		end
	end
	if mission.reputationReward > 0 then
		reportData[#reportData + 1] = "-"
			.. math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio)
			.. " "
			.. activity.registry.factions[activity.factions.getPlayerFaction(activity, mission.missionContractor)].name
			.. " reputation";
		reportData[#reportData + 1] = "-"
			.. math.ceil(mission.reputationReward * activity.constants.MissionFailedReputationPenaltyRatio)
			.. " "
			.. activity.registry.factions[activity.factions.getPlayerFaction(activity, mission.missionTarget)].name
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

function MissionHandler:InitExplorationPoints()
	local mission = self.activity.mission;
	local set = mission.pointSets.Vessel;
	local pts = self.activity.missionPoints.getPointsArray(self.activity.Pts, "Vessel", set, "Explore");
	mission.explorationPoint = pts[math.random(#pts)];

	mission.explorationRecovered = false;

	local hologram = CreateMOSRotating("Hologram", "VoidWanderers.rte");
	hologram.Pos = mission.explorationPoint * 1;
	self:DecideHologramReward(hologram);
	MovableMan:AddParticle(hologram);
	mission.explorationHologram = MOHandle(hologram);

	mission.explorationText = {};
	mission.explorationTextStart = -100;
end

--Decided when the hologram is placed and saved with it, so that loading a save does not draw another.
function MissionHandler:DecideHologramReward(hologram)
	local activity = self.activity;
	local difficulty = activity.mission.difficulty;
	local rewards = { "Gold", "Experience", "Reputation", "Blueprint", "Nothing" };
	local reward = rewards[math.random(#rewards)];

	if reward == "Gold" then
		hologram:SetNumberValue("VW_RewardAmount", math.floor(math.random(difficulty * 200, difficulty * 400)));
	elseif reward == "Experience" then
		hologram:SetNumberValue("VW_RewardAmount", math.floor(math.random(difficulty * 25, difficulty * 50)));
	elseif reward == "Reputation" then
		hologram:SetNumberValue("VW_RewardAmount", math.floor(math.random(difficulty * 50, difficulty * 100)));
		hologram:SetNumberValue("VW_RewardParticipant", math.random(tonumber(activity.GS["ActiveCPUs"])));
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

function MissionHandler:GrantHologramReward(hologram)
	local activity = self.activity;
	local GS = activity.GS;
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
		local rep = tonumber(GS["Participant" .. plr .. "Reputation"]);
		GS["Participant" .. plr .. "Reputation"] = rep + amount;

		return {
			"Intelligence data found.",
			"+" .. amount .. " " .. activity.factions.getPlayerFaction(activity, plr) .. " reputation."
		};
	elseif reward == "Blueprint" then
		local preset = hologram:GetStringValue("VW_RewardPreset");
		activity.factions.setEntityUnlocked(activity, "Quantum", hologram:GetStringValue("VW_RewardClass"), preset, hologram:GetStringValue("VW_RewardModule"), true);

		return {
			"Quantum schematic found.",
			preset .. " unlocked. "
		};
	end
end

function MissionHandler:ProcessExplorationPoints()
	local activity = self.activity;
	local GS = activity.GS;
	local mission = activity.mission;
	local pos = mission.explorationPoint;

	if pos ~= nil then
		if not mission.explorationRecovered then
			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_1 and SceneMan:ShortestDistance(actor.Pos, pos, true).Magnitude < 25 then
					if activity.units.isCommander(actor) then
						local hologram = mission.explorationHologram();
						local text = hologram and self:GrantHologramReward(hologram) or { "Nothing of value was found." };

						for i = 1, #text do
							activity.reportData[#activity.reportData + 1] = text[i];
						end

						activity.missionBoard.saveMissionReport(activity, activity.reportData);

						mission.explorationText = text;
						mission.explorationRecovered = true;

						if hologram then
							MovableMan:RemoveParticle(hologram);
						end

						mission.explorationTextStart = tonumber(GS["Time"]);
						mission.stage = activity.constants.MissionStages.COMPLETED;

						break;
					else
						local text = "Only a commander can decrypt this holorecord";
						activity:AddObjectivePoint(text, pos + Vector(0, -30), Activity.TEAM_1, GameActivity.ARROWDOWN);
					end
				end
			end
		end
	end

	if tonumber(GS["Time"]) > mission.explorationTextStart and tonumber(GS["Time"]) < mission.explorationTextStart + 10 then
		local text = "";

		for i = 1, #mission.explorationText do
			text = text .. mission.explorationText[i] .. "\n";
		end

		activity:AddObjectivePoint(text, pos + Vector(0, -30), Activity.TEAM_1, GameActivity.ARROWDOWN);
	end
end

return MissionHandler;
