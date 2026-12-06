local MissionHandler = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:Initialize(activity)
	self.activity = activity;
	self.itemRemoveQueue = {};
end
-----------------------------------------------------------------------
-- Removes one queued pre-equipped item per update
-----------------------------------------------------------------------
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
	local count = 0;

	if human.EquippedItem and human.EquippedItem.PresetName == itemPreset then
		human.EquippedItem.ToDelete = true;
		count = 1;
	end

	human:UnequipBGArm();

	if not actor:IsInventoryEmpty() then
		actor:AddInventoryItem(CreateTDExplosive("VoidWanderersInventoryMarker", self.activity.ModuleName));

		for _ = 1, 20 do
			local item = actor:Inventory();

			if item.PresetName == "VoidWanderersInventoryMarker" then
				actor:SwapNextInventory(nil, true);
				break;
			elseif item.PresetName == itemPreset and count < 1 then
				actor:SwapNextInventory(nil, true);
				count = count + 1;
			else
				actor:SwapNextInventory(item, true);
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:AddPreEquippedItemsToRemovalQueue(actor)
	for _, preset in ipairs(CF.ItemsToRemove[actor.PresetName] or {}) do
		table.insert(self.itemRemoveQueue, { actor = actor, preset = preset });
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:SpawnViaTable(nm)
	local actor = CF.MakeUnitWithPreset(self.activity.GS, nm.Player, nm.Preset)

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
			CF.SetAlly(actor, true);
		end

		actor.HFlipped = math.random() < 0.5;
		MovableMan:AddActor(actor);
	end

	return actor;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:DeployGenericMissionEnemies(setnumber, setname, plr, team, spawnrate)
	local deployments = {};

	table.insert(deployments, { PointName = "Defender", Presets = { CF.PresetTypes.DEFENDER } });
	table.insert(deployments, { PointName = "Sniper", Presets = { CF.PresetTypes.SNIPER } });
	table.insert(deployments, { PointName = "Heavy", Presets = { CF.PresetTypes.HEAVY1, CF.PresetTypes.HEAVY2 } });
	table.insert(deployments, { PointName = "Shotgun", Presets = { CF.PresetTypes.SHOTGUN } });
	table.insert(deployments, { PointName = "Armor", Presets = { CF.PresetTypes.ARMOR1, CF.PresetTypes.ARMOR2 } });
	table.insert(deployments, { PointName = "Rifle", Presets = { CF.PresetTypes.INFANTRY1, CF.PresetTypes.INFANTRY2 } });
	table.insert(deployments, { PointName = "Any", Presets = nil });

	for i = 1, #deployments do
		local deployment = deployments[i];

		local usablePositions = CF.GetPointsArray(self.activity.Pts, setname, setnumber, deployment.PointName);
		local count = math.max(math.floor(spawnrate * #usablePositions), 1);
		local positions = CF.RandomSampleOfList(usablePositions, count);

		for j = 1, #positions do
			local newUnit = {};

			newUnit.Preset = deployment.Presets and deployment.Presets[math.random(#deployment.Presets)] or math.random(CF.PresetTypes.ARMOR2);
			newUnit.Team = team;
			newUnit.Player = plr;
			newUnit.Pos = positions[j];
			newUnit.Ally = team == CF.PlayerTeam;
			newUnit.AIMode = (not SceneMan:CastStrengthRay(positions[j] + Vector(-50, 0), Vector(100, 0), 40, Vector(), 10, rte.grassID, true)) and Actor.AIMODE_PATROL or Actor.AIMODE_SENTRY;

			self:SpawnViaTable(newUnit);
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:ObtainBaseBoxes(setname, setnumber)
	local boxes = {};
	local corners = CF.GetPointsArray(self.activity.Pts, setname, setnumber, "Base");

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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:DeployInfantryMines(team, rate)
	local points = {};

	for actor in MovableMan.AddedActors do
		if actor.Team == team and IsAHuman(actor) then
			table.insert(points, actor.Pos);
		end
	end

	local randomPoints = CF.RandomSampleOfList(points, math.floor(#points * rate));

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
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:GiveMissionRewards(disablepenalties)
	local activity = self.activity;
	local GS = activity.GS;
	local mission = activity.mission;
	local reportData = activity.reportData;

	print("MISSION COMPLETED")
	GS["Participant" .. mission.missionContractor .. "Reputation"] = tonumber(
		GS["Participant" .. mission.missionContractor .. "Reputation"]
	) + mission.reputationReward
	if not disablepenalties then
		GS["Participant" .. mission.missionTarget .. "Reputation"] = tonumber(
			GS["Participant" .. mission.missionTarget .. "Reputation"]
		) - math.ceil(mission.reputationReward * CF.ReputationPenaltyRatio)
	end

	CF.ChangePlayerGold(GS, mission.goldReward)

	-- Refresh Black Market listing after every completed mission
	GS["BlackMarket" .. "Station Ypsilon-2" .. "LastRefresh"] = nil

	if GS["BlackMarket" .. "Station Ypsilon-2" .. "ActorsLastRefresh"] ~= nil then
		local last = tonumber(GS["BlackMarket" .. "Station Ypsilon-2" .. "ActorsLastRefresh"])
		if (last + CF.BlackMarketRefreshInterval) * RangeRand(0.5, 0.75) < tonumber(GS["Time"]) then
			GS["BlackMarket" .. "Station Ypsilon-2" .. "ActorsLastRefresh"] = nil
		end
	end

	reportData[#reportData + 1] = "MISSION COMPLETED"
	if mission.goldReward > 0 then
		reportData[#reportData + 1] = tostring(mission.goldReward) .. "oz of gold received"
	end

	local exppts = math.floor((mission.reputationReward + mission.goldReward) / 8)

	local levelUp = false

	if GS["BrainsOnMission"] == "True" then
		levelUp = CF.AwardBrainExperience(GS, exppts);

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			if activity.playerBrains[player + 1] then
				local effect = CF.CreateTextEffect("+" .. exppts .. " exp" .. (levelUp and "\nLEVEL UP!" or ""));

				if effect then
					effect.Pos = activity.playerBrains[player + 1].AboveHUDPos + Vector(math.random(-5, 5), -math.random(5));
					MovableMan:AddParticle(effect);
				end
			end
		end

		reportData[#reportData + 1] = tostring(exppts) .. " exp received"

		if levelUp then
			local s = ""

			if activity.PlayerCount > 1 then
				s = "s"
			end

			reportData[#reportData + 1] = "Brain" .. s .. " leveled up!"
		end
	end

	local actors = {};

	for actor in MovableMan.Actors do
		if CF.IsCommonUnit(actor) and actor.Team == CF.PlayerTeam then
			table.insert(actors, actor);
		end
	end

	CF.MissionCombo = CF.MissionCombo and CF.MissionCombo + 1 or 1;
	local comboMult = math.sqrt(CF.MissionCombo);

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
			.. CF.FactionNames[CF.GetPlayerFaction(GS, mission.missionContractor)]
			.. " reputation"
		if not disablepenalties then
			reportData[#reportData + 1] = "-"
				.. math.ceil(mission.reputationReward * CF.ReputationPenaltyRatio)
				.. " "
				.. CF.FactionNames[CF.GetPlayerFaction(GS, mission.missionTarget)]
				.. " reputation"
		end
		if CF.MissionCombo > 1 then
			reportData[#reportData + 1] = "Completion streak: "
				.. CF.MissionCombo
				.. " / XP multiplier: "
				.. math.floor(comboMult * 10 + 0.5) * 0.1
				.. "x"
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:GiveMissionPenalties()
	local activity = self.activity;
	local GS = activity.GS;
	local mission = activity.mission;
	local reportData = activity.reportData;

	print("MISSION FAILED")
	if mission.missionContractor then
		GS["Participant" .. mission.missionContractor .. "Reputation"] = tonumber(
			GS["Participant" .. mission.missionContractor .. "Reputation"]
		) - math.ceil(mission.reputationReward * CF.MissionFailedReputationPenaltyRatio)
	end
	if mission.missionTarget then
		GS["Participant" .. mission.missionTarget .. "Reputation"] = tonumber(
			GS["Participant" .. mission.missionTarget .. "Reputation"]
		) - math.ceil(mission.reputationReward * CF.MissionFailedReputationPenaltyRatio)
	end

	reportData[#reportData + 1] = "MISSION FAILED"

	CF.MissionCombo = 0
	local loss = math.floor((mission.reputationReward + mission.goldReward) * 0.005)
	for actor in MovableMan.Actors do
		if CF.IsCommonUnit(actor) and actor.Team == CF.PlayerTeam then
			activity.experienceHandler:GiveXP(actor, -(loss + actor:GetNumberValue("VW_XP") * 0.1))
		end
	end
	if mission.reputationReward > 0 then
		reportData[#reportData + 1] = "-"
			.. math.ceil(mission.reputationReward * CF.MissionFailedReputationPenaltyRatio)
			.. " "
			.. CF.FactionNames[CF.GetPlayerFaction(GS, mission.missionContractor)]
			.. " reputation"
		reportData[#reportData + 1] = "-"
			.. math.ceil(mission.reputationReward * CF.MissionFailedReputationPenaltyRatio)
			.. " "
			.. CF.FactionNames[CF.GetPlayerFaction(GS, mission.missionTarget)]
			.. " reputation"
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:InitExplorationPoints()
	local mission = self.activity.mission;
	local set = CF.GetRandomMissionPointsSet(self.activity.Pts, "Exploration");
	local pts = CF.GetPointsArray(self.activity.Pts, "Exploration", set, "Explore");
	mission.explorationPoint = pts[math.random(#pts)];

	mission.explorationRecovered = false;

	local hologram = ToMOSRotating(PresetMan:GetPreset("MOSRotating", "Hologram", "VoidWanderers.rte")):Clone();
	hologram.Frame = math.random(hologram.FrameCount - 1);
	hologram.Pos = mission.explorationPoint * 1;
	MovableMan:AddParticle(hologram);
	mission.explorationHologram = MOHandle(hologram);

	mission.explorationText = {};
	mission.explorationTextStart = -100;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:ProcessExplorationPoints()
	local activity = self.activity;
	local GS = activity.GS;
	local mission = activity.mission;
	local pos = mission.explorationPoint;

	if pos ~= nil then
		if not mission.explorationRecovered then
			for actor in MovableMan.Actors do
				if actor.Team == CF.PlayerTeam and CF.Dist(actor.Pos, pos) < 25 then
					if CF.IsCommander(actor) then
						mission.explorationText = self:GiveRandomExplorationReward();
						mission.explorationRecovered = true;
						local hologram = mission.explorationHologram();

						if hologram then
							MovableMan:RemoveParticle(hologram);
						end
						mission.explorationTextStart = tonumber(GS["Time"]);
						mission.stage = CF.MissionStages.COMPLETED;

						break;
					else
						local text = "Only a commander can decrypt this holorecord";
						activity:AddObjectivePoint(text, pos + Vector(0, -30), CF.PlayerTeam, GameActivity.ARROWDOWN);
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

		activity:AddObjectivePoint(text, pos + Vector(0, -30), CF.PlayerTeam, GameActivity.ARROWDOWN);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function MissionHandler:GiveRandomExplorationReward()
	local activity = self.activity;
	local GS = activity.GS;
	local difficulty = activity.mission.difficulty;
	local rewards = { gold = 1, experience = 2, reputation = 3, blueprints = 4, nothing = 5 };
	local text = { "Nothing of value was found." };

	local r = math.random(rewards.gold, rewards.nothing);

	if r == rewards.gold then
		local amount = math.floor(math.random(difficulty * 200, difficulty * 400));
		CF.ChangePlayerGold(GS, amount);

		text = {
			"Bank account access codes found.",
			tostring(amount) .. "oz of gold received."
		};
	elseif r == rewards.experience then
		local exppts = math.floor(math.random(difficulty * 25, difficulty * 50));
		local levelUp = CF.AwardBrainExperience(GS, exppts);

		text = {
			"Captain's log found.",
			"+" .. exppts .. " exp",
			levelUp and "LEVEL UP!" or ""
		};
	elseif r == rewards.reputation then
		local amount = math.floor(math.random(difficulty * 50, difficulty * 100));
		local plr = math.random(tonumber(GS["ActiveCPUs"]));
		local rep = tonumber(GS["Participant" .. plr .. "Reputation"]);
		GS["Participant" .. plr .. "Reputation"] = rep + amount;

		text = {
			"Intelligence data found.",
			"+" .. amount .. " " .. CF.GetPlayerFaction(GS, plr) .. " reputation."
		};
	elseif r == rewards.blueprints then
		local id = CF.UnlockRandomQuantumItems(GS);

		text = {
			"Quantum schematic found.",
			CF.QuantumItmPresets[id] .. " unlocked. "
		};
	end

	for i = 1, #text do
		activity.reportData[#activity.reportData + 1] = text[i];
	end

	CF.SaveMissionReport(GS, activity.reportData);

	return text;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return MissionHandler;
