local mission = {};

-----------------------------------------------------------------------
--	Objective:	Kill the target's squad commander, an RPG brain carrying a blueprint, and
--				any other enemy brain. There is a commander for each player, all weaker
--				than the first; the rest are of its squad until one has to succeed it.
--	Points:		Squad<n>: Commander, Trooper; troopers cycle through the points.
--	Events:		3-8 troopers escort the commander; stragglers brainhunt after 25 seconds.
--				With the player near, the commander holds and its squad brainhunts after 25
--				seconds, or with no squad left brainhunts itself. Without a brain every
--				enemy brainhunts.
-----------------------------------------------------------------------
function mission:create(activity)
	print("SQUAD CREATE");
	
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

	local set = self.pointSets.Squad;
	local troops = activity.missionPoints.getPointsArray(activity.Pts, "Squad", set, "Trooper");
	local brainPoints = activity.missionPoints.getPointsArray(activity.Pts, "Squad", set, "Commander");

	local commanders = activity.missionHandler:SpawnCommanders(self.missionTarget, brainPoints, math.floor((diff + math.random()) * 21), Actor.AIMODE_NONE);
	self.brain = table.remove(commanders, 1);
	local brain = self.brain and self.brain();

	if brain then
		brain:AddInventoryItem(activity.spawning.createBluePrint(activity, self.missionContractor));
	end

	self.sentryRadius = 100 + math.sqrt(FrameMan.PlayerScreenHeight ^ 2 + FrameMan.PlayerScreenWidth ^ 2) * 0.5;
	self.squad = {};
	self.brainHuntTriggered = false;
	self.assaultWaitTime = tonumber(activity.GS["Time"]);

	for _, handle in ipairs(commanders) do
		local commander = handle();
		commander.AIMode = Actor.AIMODE_GOTO;
		commander:AddAIMOWaypoint(brain);

		table.insert(self.squad, { Actor = handle, Abandoned = tonumber(activity.GS["Time"]) });
	end

	for i = 1, diff + 2 do
		local actor = activity.missionHandler:SpawnViaTable{
			Preset = squad[math.random(#squad)],
			Team = Activity.TEAM_2,
			Player = self.missionTarget,
			AIMode = Actor.AIMODE_GOTO,
			Pos = troops[(i - 1) % #troops + 1]
		};
		actor:AddAIMOWaypoint(brain);

		table.insert(self.squad, { Actor = MOHandle(actor), Abandoned = tonumber(activity.GS["Time"]) });
	end
end

function mission:update(activity)
	if self.stage == activity.constants.MissionStages.ACTIVE then
		local count = 0;
		local brain = self.brain and self.brain:actor();
		brain = brain and not brain:IsDead() and brain or nil;

		local enemydist = 100000;

		for actor in MovableMan.Actors do
			if actor.Team == Activity.TEAM_2 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				count = count + 1;

				if tonumber(activity.GS["Time"]) % 4 == 1 then
					if not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1) then
						activity:AddObjectivePoint("KILL", actor.AboveHUDPos, Activity.TEAM_1, GameActivity.ARROWDOWN);
					end
				end
			end

			if actor.Team == Activity.TEAM_1 and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab") then
				if brain then
					local dist = SceneMan:ShortestDistance(brain.Pos, actor.Pos, true);

					if dist:MagnitudeIsLessThan(enemydist) then
						enemydist = dist.Magnitude;
					end
				end
			end
		end

		self.missionStatus = "Enemies left: " .. tostring(count);

		for i = #self.squad, 1, -1 do
			if not (self.squad[i]["Actor"] and self.squad[i]["Actor"]:actor()) then
				table.remove(self.squad, i);
			end
		end

		if brain then
			if enemydist < self.sentryRadius then
				if #self.squad > 0 then
					if brain.AIMode ~= Actor.AIMODE_SENTRY then
						brain.AIMode = Actor.AIMODE_SENTRY;

						self.assaultWaitTime = tonumber(activity.GS["Time"]) + 25;
					end
				else
					if brain.AIMode ~= Actor.AIMODE_BRAINHUNT then
						brain.AIMode = Actor.AIMODE_BRAINHUNT;
					end
				end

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
				local abandoned = 0;

				for i = 1, #self.squad do
					local member = self.squad[i]["Actor"] and self.squad[i]["Actor"]:actor();

					if member then
						if SceneMan:ShortestDistance(brain.Pos, member.Pos, true).Magnitude < 200 then
							self.squad[i]["Abandoned"] = tonumber(activity.GS["Time"]);
						else
							abandoned = abandoned + 1;
							if member.AIMode ~= Actor.AIMODE_GOTO then
								member.AIMode = Actor.AIMODE_GOTO;
								member:ClearAIWaypoints();
								member:AddAIMOWaypoint(brain);
							end
						end

						if tonumber(activity.GS["Time"]) > self.squad[i]["Abandoned"] + 25 then
							member.AIMode = Actor.AIMODE_BRAINHUNT;
							self.squad[i]["Actor"] = nil;
						end
					end
				end

				if abandoned > 1 then
					if brain.AIMode ~= Actor.AIMODE_SENTRY then
						brain.AIMode = Actor.AIMODE_SENTRY;
					end
				else
					if brain.AIMode ~= Actor.AIMODE_BRAINHUNT then
						brain.AIMode = Actor.AIMODE_BRAINHUNT;
					end
				end
			end
		else
			local brainwasfound = false;

			for actor in MovableMan.Actors do
				if actor.Team == Activity.TEAM_2 and not actor:IsDead() and activity.units.isAnyBrain(actor) then
					self.brain = MOHandle(actor);
					brain = actor;
					brain:ClearAIWaypoints();
					brainwasfound = true;
					break;
				end
			end

			if brainwasfound then
				for i = #self.squad, 1, -1 do
					local member = self.squad[i].Actor:actor();

					if self.squad[i].Actor.tag == self.brain.tag then
						table.remove(self.squad, i);
					elseif member and member.AIMode == Actor.AIMODE_GOTO then
						member:ClearAIWaypoints();
						member:AddAIMOWaypoint(brain);
						self.squad[i].Abandoned = tonumber(activity.GS["Time"]);
					end
				end
			end

			if not brainwasfound then
				if not self.brainHuntTriggered then
					for actor in MovableMan.Actors do
						if actor.Team == Activity.TEAM_2 then
							actor.AIMode = Actor.AIMODE_BRAINHUNT;
						end
					end
					self.brainHuntTriggered = true;
				end
			end
		end

		if not brain then
			activity.missionHandler:GiveMissionRewards();
			self.stage = activity.constants.MissionStages.COMPLETED;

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
	end
end

function mission:save(activity, saved)
	saved.brain = self.brain and self.brain.tag;

	saved.squad = {};

	for i, member in ipairs(self.squad) do
		saved.squad[i] = { Actor = member.Actor and member.Actor.tag, Abandoned = member.Abandoned };
	end
end

function mission:hydrate(activity)
	self.brain = self.brain and MOHandle(self.brain);

	for _, member in ipairs(self.squad) do
		member.Actor = member.Actor and MOHandle(member.Actor);
	end
end

return mission;
