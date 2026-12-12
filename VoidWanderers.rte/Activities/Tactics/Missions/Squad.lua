local mission = {};

-----------------------------------------------------------------------
--	Objective: 	Kill all CF.CPUTeam enemies
--	Set used: 	Squad
--	Events:
--
-----------------------------------------------------------------------
function mission:create(activity)
	print("SQUAD CREATE");
	
	-- Mission difficulty settings
	local diff = self.difficulty;

	for actor in MovableMan.Actors do
		if actor.ClassName == "ADoor" then
			actor.Team = Activity.NOTEAM;

			if math.random() < 0.50 then
				for attachable in actor.Attachables do
					actor:RemoveAttachable(attachable, false, false);
				end
				
				actor.BodyHitSound = nil;
				actor.AlarmSound = nil;
				actor.PainSound = nil;
				actor.DeathSound = nil;
				actor.GibSound = nil;
				actor:GibThis();
			end
		end
	end

	local squad = {
		activity.constants.PresetTypes.INFANTRY1,
		activity.constants.PresetTypes.INFANTRY2,
		activity.constants.PresetTypes.SNIPER,
		activity.constants.PresetTypes.SNIPER,
		activity.constants.PresetTypes.HEAVY1,
		activity.constants.PresetTypes.HEAVY2,
		activity.constants.PresetTypes.SHOTGUN,
		activity.constants.PresetTypes.SHOTGUN,
	};

	-- Use generic enemy set
	local set = activity.missionPoints.getRandomMissionPointsSet(activity.Pts, "Squad");
	local troops = activity.missionPoints.getPointsArray(activity.Pts, "Squad", set, "Trooper");
	local brainPoints = activity.missionPoints.getPointsArray(activity.Pts, "Squad", set, "Commander");

	-- Spawn commander
	local faction = activity.factions.getPlayerFaction(activity, self.missionTarget);
	local brain = activity.spawning.makeRPGBrain(activity, faction, true, math.floor((diff + math.random()) * 21));

	if brain then
		brain.Team = activity.constants.CPUTeam;
		brain.Pos = brainPoints[math.random(#brainPoints)];
		MovableMan:AddActor(brain);
		brain:AddInventoryItem(activity.spawning.createBluePrint(activity, self.missionContractor));
		self.brain = MOHandle(brain);
	end

	self.sentryRadius = 100 + math.sqrt(FrameMan.PlayerScreenHeight ^ 2 + FrameMan.PlayerScreenWidth ^ 2) * 0.5;
	self.squad = {};
	self.brainHuntTriggered = false;
	self.assaultWaitTime = tonumber(activity.GS["Time"]);

	for i = 1, diff + 2 do
		local actor = activity.missionHandler:SpawnViaTable{
			Preset = squad[math.random(#squad)],
			Team = activity.constants.CPUTeam,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_GOTO,
			Pos = troops[(i - 1) % #troops + 1]
		};
		actor:AddAIMOWaypoint(brain);

		table.insert(self.squad, { Actor = MOHandle(actor), Abandoned = tonumber(activity.GS["Time"]) });
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;
		local brain = self.brain and self.brain:actor();

		local enemydist = 100000;

		for actor in MovableMan.Actors do
			if actor.Team == activity.constants.CPUTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				count = count + 1;

				if tonumber(activity.GS["Time"]) % 4 == 1 then
					if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, activity.constants.PlayerTeam) then
						activity:AddObjectivePoint("KILL", actor.AboveHUDPos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);
					end
				end
			end

			if actor.Team == activity.constants.PlayerTeam and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				if brain then
					local dist = SceneMan:ShortestDistance(brain.Pos, actor.Pos, true);

					if dist:MagnitudeIsLessThan(enemydist) then
						enemydist = dist.Magnitude;
					end
				end
			end
		end

		self.missionStatus = "Enemies left: " .. tostring(count);

		-- Give squad orders
		if brain then
			--brain.Health = 10

			-- If we're close to enemy send squad to fight
			if enemydist < self.sentryRadius then
				-- Brain itself will wait
				if #self.squad > 0 then
					if brain.AIMode ~= Actor.AIMODE_SENTRY then
						brain.AIMode = Actor.AIMODE_SENTRY;
						--brain:FlashWhite(500)

						-- Start waiting for squad to assemble
						self.assaultWaitTime = tonumber(activity.GS["Time"]) + 25;
					end
				else
					if brain.AIMode ~= Actor.AIMODE_BRAINHUNT then
						brain.AIMode = Actor.AIMODE_BRAINHUNT;
					end
				end

				-- Send troops to fight
				if tonumber(activity.GS["Time"]) > self.assaultWaitTime then
					for i = 1, #self.squad do
						local member = self.squad[i]["Actor"] and self.squad[i]["Actor"]:actor();

						if member then
							if member.AIMode ~= Actor.AIMODE_BRAINHUNT then
								member.AIMode = Actor.AIMODE_BRAINHUNT;
							end
						end
					end
				end
			else
				-- Wait for troops
				local abandoned = 0;

				for i = 1, #self.squad do
					local member = self.squad[i]["Actor"] and self.squad[i]["Actor"]:actor();

					if member then
						if SceneMan:ShortestDistance(brain.Pos, member.Pos, true).Magnitude < 200 then
							self.squad[i]["Abandoned"] = tonumber(activity.GS["Time"]);
						else
							abandoned = abandoned + 1;
							--self.squad[i]["Actor"]:FlashWhite(500)
							if member.AIMode ~= Actor.AIMODE_GOTO then
								member.AIMode = Actor.AIMODE_GOTO;
								member:ClearAIWaypoints();
								member:AddAIMOWaypoint(brain);
							end
						end

						-- if actor is abandoned for too long, i.e. fell somewhere then just exclude it from squad
						if tonumber(activity.GS["Time"]) > self.squad[i]["Abandoned"] + 25 then
							member.AIMode = Actor.AIMODE_BRAINHUNT;
							self.squad[i]["Actor"] = nil;
						end
					end
				end

				if abandoned > 1 then
					-- Stop the brain to wait for units
					if brain.AIMode ~= Actor.AIMODE_SENTRY then
						brain.AIMode = Actor.AIMODE_SENTRY;
						--brain:FlashWhite(500)
					end
				else
					if brain.AIMode ~= Actor.AIMODE_BRAINHUNT then
						brain.AIMode = Actor.AIMODE_BRAINHUNT;
					end
				end
			end
		else
			local brainwasfound = false;

			-- Attempt to find another commander
			for actor in MovableMan.Actors do
				if actor.Team == activity.constants.CPUTeam and activity.units.isAnyBrain(actor) then
					self.brain = MOHandle(actor);
					brain = actor;
					brainwasfound = true;
					break;
				end
			end

			if not brainwasfound then
				if not self.brainHuntTriggered then
					for actor in MovableMan.Actors do
						if actor.Team == activity.constants.CPUTeam then
							actor.AIMode = Actor.AIMODE_BRAINHUNT;
						end
					end
					self.brainHuntTriggered = true;
				end
			end
		end

		-- Start checking for victory only when all units were spawned
		if not brain or brain:IsStatus(Actor.DEAD) then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;

			-- Remember when we started showing misison status message
			self.statusShowStart = tonumber(activity.GS["Time"]);
		end
	elseif self.stage == activity.constants.MissionStages.COMPLETED then
		self.missionStatus = "MISSION COMPLETED";
		if not self.endMusicPlayed then
			activity.soundHandler:StartMusic(activity.constants.MusicTypes.VICTORY);
			self.endMusicPlayed = true;
		end

		if tonumber(activity.GS["Time"]) < self.statusShowStart + activity.constants.MissionResultShowInterval then
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				FrameMan:ClearScreenText(player);
				FrameMan:SetScreenText(self.missionStatus, player, 0, 1000, true);
			end
		end
	end --]]--
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:save(activity, saved)
	saved.brain = self.brain and self.brain.tag;

	saved.squad = {};

	for i, member in ipairs(self.squad) do
		saved.squad[i] = { Actor = member.Actor and member.Actor.tag, Abandoned = member.Abandoned };
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function mission:hydrate(activity)
	self.brain = self.brain and MOHandle(self.brain);

	for _, member in ipairs(self.squad) do
		member.Actor = member.Actor and MOHandle(member.Actor);
	end
end

return mission;
