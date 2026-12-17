local LandingZone = {};

function LandingZone:Initialize(activity)
	self.activity = activity;
	self.positions = activity.missionPoints.getPointsArray(activity.Pts, "Deployment", activity.MissionDeploySet, "Player LZ");

	local sum = Vector();

	for _, pos in ipairs(self.positions) do
		sum = sum + pos;
	end

	self.center = sum / math.max(1, #self.positions);

	local radius = activity.constants.DeploymentRadius;
	self.area = Area("Landing Zone");

	for _, pos in ipairs(self.positions) do
		self.area:AddBox(Box(pos - Vector(radius, radius), radius * 2, radius * 2));
	end
end

--Where a deployed unit appears: in the open with a landing zone, so not inside of a vessel that is landed on.
function LandingZone:FindUnitPoint()
	return self.activity.spawning.findFreePoint(self.area, self.activity.constants.UnitClearance, function(point)
		for _, lzPos in ipairs(self.positions) do
			if SceneMan:CastStrengthSumRay(lzPos, point, 2, rte.grassID) == 0 then
				return true;
			end
		end

		return false;
	end);
end

function LandingZone:IsInProximity(pos)
	for _, lzPos in ipairs(self.positions) do
		local dist = SceneMan:ShortestDistance(lzPos, pos, true);

		if
			math.abs(dist.X) < FrameMan.PlayerScreenWidth * 0.5
			and math.abs(dist.Y) < FrameMan.PlayerScreenHeight * 0.5
			and SceneMan:CastStrengthSumRay(lzPos, pos, 10, rte.grassID) < 500
		then
			return true;
		end
	end

	return false;
end

--Who would go up with a return now: the living and dead of the team at the landing zone, everyone else living if the scene is
--safe, and items at the landing zone that storage has room for.
function LandingZone:Survey()
	local activity = self.activity;
	local survey = { safeUnits = {}, unsafeUnits = {}, enemyPositions = {}, unsafeBrains = 0, items = {} };

	for actor in MovableMan.Actors do
		if (IsAHuman(actor) or IsACrab(actor)) and actor.Team ~= Activity.NOTEAM and not actor:IsDead() then
			if actor.Team ~= Activity.TEAM_1 then
				table.insert(survey.enemyPositions, actor.Pos);
			elseif not activity.units.isAlly(actor) then
				if self:IsInProximity(actor.Pos) then
					table.insert(survey.safeUnits, actor);
				else
					table.insert(survey.unsafeUnits, actor);

					if activity.units.isAnyBrain(actor) then
						survey.unsafeBrains = survey.unsafeBrains + 1;
					end
				end
			end
		end
	end

	for particle in MovableMan.Particles do
		if (IsAHuman(particle) or IsACrab(particle)) and particle.Team == Activity.TEAM_1 then
			local actor = ToActor(particle);

			if actor:IsDead() and not activity.units.isAlly(actor) and self:IsInProximity(actor.Pos) then
				table.insert(survey.safeUnits, actor);
			end
		end
	end

	survey.isSafe = #survey.enemyPositions == 0 or (#survey.safeUnits + #survey.unsafeUnits) / 4 > #survey.enemyPositions;
	survey.canReturn = survey.unsafeBrains == 0 or survey.isSafe;

	if survey.isSafe then
		local room = tonumber(activity.GS["PlayerVesselStorageCapacity"]) - activity.storage.countUsedStorageInArray(activity.storage.getStorageArray(activity, false));

		for item in MovableMan.Items do
			if #survey.items >= room then
				break;
			end

			if IsHeldDevice(item) and not ToHeldDevice(item).UnPickupable and self:IsInProximity(item.Pos) then
				table.insert(survey.items, item);
			end
		end
	end

	return survey;
end

function LandingZone:Highlight(survey)
	local activity = self.activity;
	local glowing = { survey.safeUnits, survey.isSafe and survey.unsafeUnits or {}, survey.items };

	for _, objects in ipairs(glowing) do
		for _, object in ipairs(objects) do
			local radius = IsActor(object) and object.IndividualRadius or object.Radius;
			local part = CreateMOSParticle("Tiny Blue Glow", activity.ModuleName);
			part.Pos = object.Pos + Vector(radius * RangeRand(0, 1.25), 0):RadRotate(RangeRand(-math.pi, math.pi));
			MovableMan:AddParticle(part);

			if IsActor(object) and math.floor(object.Age / TimerMan.DeltaTimeMS) % 60 == 0 then
				object:FlashWhite(50);
			end
		end
	end

	activity:AddObjectivePoint("LANDING ZONE", self.center, Activity.TEAM_1, GameActivity.ARROWDOWN);

	if not survey.isSafe then
		if tonumber(activity.GS["Time"]) % 2 == 0 then
			for _, pos in ipairs(survey.enemyPositions) do
				activity:AddObjectivePoint("HOSTILE", pos + Vector(0, -30), Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		else
			for _, actor in ipairs(survey.unsafeUnits) do
				activity:AddObjectivePoint("ABANDONED", actor.Pos + Vector(0, -40), Activity.TEAM_1, GameActivity.ARROWDOWN);
			end
		end
	end
end

function LandingZone:Return(survey)
	local activity = self.activity;
	local actors = {};

	for _, actor in ipairs(survey.safeUnits) do
		table.insert(actors, actor);
	end

	if survey.isSafe then
		for _, actor in ipairs(survey.unsafeUnits) do
			table.insert(actors, actor);
		end
	end

	local totalGoldCarried = 0;

	for _, actor in ipairs(actors) do
		totalGoldCarried = totalGoldCarried + actor.GoldCarried;
		actor.GoldCarried = 0;
	end

	if #survey.items > 0 then
		local storage = activity.storage.getStorageArray(activity, false);

		for _, item in ipairs(survey.items) do
			activity.storage.putItemToStorageArray(storage, item.PresetName, item.ClassName, item.ModuleName);
			activity.storage.storeSceneItem(activity, item);
		end

		activity.reportData[#activity.reportData + 1] = tostring(#survey.items) .. " item" .. (#survey.items > 1 and "s" or "") .. " collected";
	end

	if totalGoldCarried > 0 then
		activity.reportData[#activity.reportData + 1] = totalGoldCarried .. " oz of gold collected.";
		activity.economy.changePlayerGold(activity, totalGoldCarried);
	end

	activity.missionBoard.saveMissionReport(activity, activity.reportData);

	activity.GS["Mode"] = "Vessel";
	activity.GS["Scene"] = activity.registry.vessels[activity.GS["PlayerVessel"]].scene;

	activity.sceneToLaunch = activity.GS["Scene"];
	activity.modeToLaunch = "Tactics";
	activity.deploymentToSerialize = actors;
	activity.onboardToSerialize = nil;

	if activity.mission.stage and activity.mission.stage ~= activity.constants.MissionStages.COMPLETED then
		activity.missionHandler:GiveMissionPenalties();
	end

	if activity.mission.advanceMissions then
		activity.missionBoard.generateRandomMissions(activity);
	end

	local deployedTroops = tonumber(activity.GS["MissionDeployedTroops"]) or 0;

	if deployedTroops > #actors then
		local lost = deployedTroops - #actors;

		if #actors == 0 then
			activity.reportData[#activity.reportData + 1] = "ALL UNITS LOST";
		else
			activity.reportData[#activity.reportData + 1] = lost .. (lost > 1 and " UNITS LOST" or " UNIT LOST");
		end
	elseif deployedTroops < #actors then
		local recruited = #actors - deployedTroops;
		activity.reportData[#activity.reportData + 1] = recruited .. (recruited > 1 and " UNITS GAINED" or " UNIT GAINED");
	else
		activity.reportData[#activity.reportData + 1] = "NO CASUALTIES";
	end

	if activity.sceneScript and activity.sceneScript.destroy then
		activity.sceneScript:destroy(activity);
	end

	if activity.mission.destroy then
		activity.mission:destroy(activity);
	end

	activity.mission = nil;
	activity.sceneScript = nil;
end

return LandingZone;
