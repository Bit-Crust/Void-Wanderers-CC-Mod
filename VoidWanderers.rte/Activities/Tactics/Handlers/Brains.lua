local Brains = {};

local function hasLivingBrain(actor)
	return actor.Health > 0 and not (IsAHuman(actor) and ToAHuman(actor).Head == nil);
end

--The dead are among the particles, and are loaded there.
local function findBodies(isBrain)
	local bodies = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Particles, MovableMan.AddedParticles } do for object in set do
		if IsActor(object) and isBrain(object) then
			local actor = ToActor(object);
			table.insert(bodies, hasLivingBrain(actor) and 1 or #bodies + 1, actor);
		end
	end end

	return bodies;
end

function Brains:Initialize(activity)
	self.activity = activity;
	self.handles = {};
	self.records = {};
	self.lossTimers = {};
	activity.lostBrains = activity.lostBrains or {};
end

function Brains:Give(actor, player, takeControl)
	local activity = self.activity;
	activity:SetPlayerBrain(actor, player);
	self.handles[player + 1] = MOHandle(actor);

	if takeControl then
		activity:SwitchToActor(actor, player, activity:GetTeamOfPlayer(player));
	end

	actor:SendMessage("VW_SkillsChanged");
	activity.units.setBrain(actor, true);
	activity:GetBanner(GUIBanner.RED, player):ClearText();
end

--A medikit revives the dead as a living copy. A dead actor just loaded is not marked as dead until its health is looked at.
function Brains:FindRevived(player)
	local activity = self.activity;

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if
			actor:GetNumberValue("VW_BrainOfPlayer") - 1 == player
			and actor.Team == activity:GetTeamOfPlayer(player)
			and actor.Health > 0
			and not actor:IsDead()
			and not actor.ToDelete
		then
			return actor;
		end
	end end

	return nil;
end

function Brains:Make(player, arrival)
	local activity = self.activity;
	local brain = activity.spawning.makeBrain(activity, activity.playerFaction, false);
	brain.Team = Activity.TEAM_1;
	brain.AIMode = Actor.AIMODE_SENTRY;
	brain:SetNumberValue("VW_BrainOfPlayer", player + 1);
	brain:SetNumberValue("VW_ShieldEnabled", 1);

	for name, value in pairs(arrival.Values or {}) do
		brain:SetNumberValue(name, value);
	end

	for _, item in ipairs(arrival.Items) do
		local object = activity.spawning.makeItem(item.Class, item.Preset, item.Module);

		if object then
			brain:AddInventoryItem(object);
		end
	end

	return brain;
end

function Brains:Point(player)
	local activity = self.activity;

	if activity.isOnMission then
		return activity.landingZone:FindUnitPoint();
	end

	local commanderPoints = activity.sceneAreas.centers(activity.sceneData, activity.sceneAreas.pointAreaName("Garrison", activity.vessel.set, "Commander"));

	return commanderPoints[player % #commanderPoints + 1];
end

--Takes a player's brain, living or dead, out of wherever it is, as an object owned by Lua. A body without a head is only a body.
function Brains:Take(isBrain)
	local activity = self.activity;
	local bodies = findBodies(isBrain);
	local carriers = activity:savedActors();

	if activity.offSceneHolder then
		for object in activity.offSceneHolder.Inventory do
			table.insert(carriers, ToActor(object));
		end
	end

	local brain = nil;

	for _, body in ipairs(bodies) do
		if IsAHuman(body) and ToAHuman(body).Head == nil then
			body:RemoveNumberValue("VW_BrainOfPlayer");
			activity.units.setBrain(body, false);
		elseif not brain then
			brain = activity:takeOutOfScene(body);
		end
	end

	brain = brain or activity:takeFromOffScene(isBrain);

	for _, carrier in ipairs(carriers) do
		brain = brain or activity:takeFromInventory(carrier, isBrain);
	end

	return brain;
end

--Whoever plays a campaign that is started or resumed has a brain, whatever became of theirs before: their own if there is still a
--body with it, or else a new one. It is where the other brains are, unless its body lies in the scene, but one lost on a mission is
--only given back in the ship. The brain of one who is not playing is held off scene until they are. Returns whose brains were given to
--them.
function Brains:Seat()
	local activity = self.activity;
	local areBrainsHere = not activity.isOnMission or activity.areBrainsOnMission;
	local arrivals = activity.arrivals and activity.arrivals.brains or {};
	local seated = {};

	activity.deadPlayers = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local isPlaying = activity:PlayerActive(player) and activity:PlayerHuman(player);
		local isInPlace = false;
		local bodyPos = nil;

		local function isBrain(object)
			return object:GetNumberValue("VW_BrainOfPlayer") - 1 == player;
		end

		for _, body in ipairs(findBodies(isBrain)) do
			isInPlace = isInPlace or hasLivingBrain(body);
			bodyPos = bodyPos or body.Pos * 1;
		end

		for _, actor in ipairs(activity:savedActors()) do
			if actor.Team == Activity.TEAM_1 then
				for item in actor.Inventory do
					isInPlace = isInPlace or isBrain(item) and hasLivingBrain(ToActor(item));
				end
			end
		end

		if activity.offSceneHolder and not areBrainsHere then
			for object in activity.offSceneHolder.Inventory do
				isInPlace = isInPlace or isBrain(object) and not object:NumberValueExists("VW_Absent");
			end
		end

		if not (isPlaying and (isInPlace or activity.isOnMission and activity.lostBrains[player + 1])) then
			local brain = self:Take(isBrain);

			if not brain then
				--What is left of a body without a head is not where a new one is put.
				bodyPos = nil;

				if arrivals[player + 1] or isPlaying then
					brain = self:Make(player, arrivals[player + 1] or { Items = activity:brainItems(), Values = activity.lostBrains[player + 1] });
					activity.lostBrains[player + 1] = nil;
				end
			end

			if brain then
				local actor = ToActor(brain);
				actor:RemoveNumberValue("VW_AboardX");
				actor:RemoveNumberValue("VW_AboardY");
				actor:RemoveNumberValue("VW_Absent");

				if actor.Health <= 0 then
					actor:RemoveWounds(actor.WoundCount);
					actor.Health = actor.MaxHealth;
					actor.Status = Actor.STABLE;
				end

				if not isPlaying then
					actor:SetNumberValue("VW_Absent", 1);
					activity:holdOffScene(brain);
				elseif areBrainsHere then
					actor.Team = activity:GetTeamOfPlayer(player);
					actor.Pos = bodyPos or self:Point(player);
					activity:putIntoScene(brain);
					seated[player + 1] = true;
				else
					activity:holdOffScene(brain);
				end
			end
		end
	end

	return seated;
end

--Gives those who play the brains that are here. Returns whose brains were given to them anew.
function Brains:Start(isNewScene)
	local activity = self.activity;
	local isComingAboard = not activity.isOnMission and not activity.hardcoreId;
	local seated = (activity.arrivals or not isNewScene or isComingAboard) and self:Seat() or {};

	--The engine gives a loaded game's brains to its players in no order, and lets nobody control another's, so all are taken back
	--before any is given. It denies units to whoever had a brain and has none, so one whose brain is not in this scene never had any.
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity.units.isPlayerAlive(activity, player) then
			activity:SetPlayerBrain(nil, player);
			activity:SetPlayerHadBrain(player, false);
		end
	end

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity.deadPlayers[player + 1] then
			--A loaded game forgets who had a brain, and the engine gives actors to whoever never did.
			activity:SetPlayerBrain(nil, player);
			activity:SetPlayerHadBrain(player, true);
		elseif activity.units.isPlayerAlive(activity, player) then
			for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors, MovableMan.Particles, MovableMan.AddedParticles } do for object in set do
				if IsActor(object) and object:GetNumberValue("VW_BrainOfPlayer") - 1 == player then
					local actor = ToActor(object);
					self:Give(actor, player, (isNewScene or seated[player + 1]) and not actor:IsDead());
				end
			end end
		end
	end

	return seated;
end

--The engine's update comes before the activity's and tries the whole team for each player it finds without a unit, sounding an
--error for every one already taken, so units are handed out before its first. Whoever is left without one watches the landing zone.
function Brains:AssignUnits()
	local activity = self.activity;
	local held = {};
	local unitless = {};

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local controlled = activity:GetControlledActor(player);

		--What the engine still has as controlled may be of the scene left, its memory since taken by an actor of this one.
		if MovableMan:IsActor(controlled) and controlled:IsPlayerControlled() and controlled:GetController().Player == player then
			held[controlled.UniqueID] = true;
		elseif activity.units.isPlayerAlive(activity, player) and not activity.panelAccess:IsBusy(player) then
			table.insert(unitless, player);
		end
	end

	for _, player in ipairs(unitless) do
		local unit = nil;

		for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
			if
				actor.Team == Activity.TEAM_1
				and actor:IsControllable()
				and actor.PlayerControllable
				and not actor:IsDead()
				and not held[actor.UniqueID]
				and not activity:IsOtherPlayerBrain(actor, player)
			then
				unit = unit or actor;
			end
		end end

		if unit then
			activity:SwitchToActor(unit, player, Activity.TEAM_1);
			held[unit.UniqueID] = true;
		elseif activity.isOnMission then
			activity.panels.lz:GiveTo(player);
		end
	end
end

--What becomes of whoever loses their brain. In a hardcore game they are out until it is revived. In any other its body is gibbed,
--they go on with what units there are, and a brain with all that it had learned awaits them aboard the ship.
function Brains:Lose(player, body)
	local activity = self.activity;
	self.handles[player + 1] = nil;
	activity.panelAccess:Forget(player);
	activity:SetPlayerBrain(nil, player);

	if activity.hardcoreId then
		activity.deadPlayers[player + 1] = true;
		return;
	end

	local controlled = activity:GetControlledActor(player);
	local hasUnit = MovableMan:IsActor(controlled) and controlled:IsPlayerControlled() and not (body and controlled.UniqueID == body.UniqueID);

	activity.lostBrains[player + 1] = self.records[player + 1] or {};
	self.lossTimers[player + 1] = Timer();
	self.lossTimers[player + 1]:SetSimTimeLimitS(activity.constants.BrainReturnDelay);

	--The engine makes whoever had a brain and has none let go of their unit and watch, but not whoever never had one.
	activity:SetPlayerHadBrain(player, not hasUnit);

	if body and MovableMan:ValidMO(body) then
		--Gibbing would play it again.
		body.DeathSound = nil;
		body:GibThis();
	end

	FrameMan:SetScreenText(activity.isOnMission and "BRAIN LOST\nReturn to the ship to restore it" or "BRAIN LOST", activity:ScreenOfPlayer(player), 0, activity.constants.BrainReturnDelay * 1000, true);
end

--Once its death has been seen, a brain lost in the ship is replaced, and whoever lost theirs elsewhere is given another unit.
function Brains:MoveOnFromLosses()
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local timer = self.lossTimers[player + 1];

		if timer and timer:IsPastSimTimeLimit() then
			local isWatching = activity:GetViewState(player) == Activity.OBSERVE and not activity.panelAccess:IsBusy(player);
			self.lossTimers[player + 1] = nil;

			if not activity.isOnMission then
				local brain = self:Make(player, { Items = activity:brainItems(), Values = activity.lostBrains[player + 1] });
				activity.lostBrains[player + 1] = nil;
				brain.Pos = self:Point(player);
				activity:putIntoScene(brain);
				self:Give(brain, player, isWatching);
				brain:FlashWhite(500);
			elseif isWatching then
				activity:SetPlayerHadBrain(player, false);
				activity:SetViewState(Activity.NORMAL, player);
				activity:GetBanner(GUIBanner.RED, player):ClearText();
				self:AssignUnits();
			end
		end
	end
end

--Only a brain that was in this scene can have died in it; one left aboard is not looked for on the ground. One carried off to
--orbit is gone with its craft.
function Brains:Update()
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local handle = self.handles[player + 1];

		if activity:PlayerActive(player) and activity:PlayerHuman(player) and activity.deadPlayers[player + 1] then
			local brain = self:FindRevived(player);

			if brain then
				activity.deadPlayers[player + 1] = nil;
				self:Give(brain, player, true);
			end
		elseif activity.units.isPlayerAlive(activity, player) and handle then
			local brain = handle();
			local team = activity:GetTeamOfPlayer(player);

			if handle.dead or brain and brain.Status >= Actor.DYING then
				self:Lose(player, brain);
			else
				if brain then
					local record = {};

					for _, name in ipairs(activity.units.brainValues) do
						if brain:NumberValueExists(name) then
							record[name] = brain:GetNumberValue(name);
						end
					end

					self.records[player + 1] = record;
				end

				--The engine gives a craft's team to whatever it carries, and whoever takes it in is not to change sides.
				if brain and brain.Team ~= team then
					brain.Team = team;
				end

				--A craft takes in a copy and deletes the original, which the engine then forgets as the player's brain and takes the
				--player's control away. Whatever holds the brain is made the player's brain instead, as the engine's evacuation
				--expects, unless it is a craft of another team, which SetPlayerBrain and SwitchToActor would give the player's team.
				local holder;

				for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
					if not holder and not actor.ToDelete and actor:HasObjectInGroup(handle.tag) then
						holder = actor;
					end
				end end

				local engineBrain = activity:GetPlayerBrain(player);

				if holder and holder.Team == team then
					if not engineBrain or engineBrain.UniqueID ~= holder.UniqueID then
						activity:SetPlayerBrain(holder, player);

						if not activity:GetControlledActor(player) and not activity.panelAccess:IsBusy(player) then
							activity:SwitchToActor(holder, player, team);
						end
					end
				elseif holder and activity:PlayerHadBrain(player) then
					--Without a brain, units are still given to whoever never had one.
					activity:SetPlayerBrain(nil, player);
					activity:SetPlayerHadBrain(player, false);
				end
			end
		end
	end

	self:MoveOnFromLosses();
end

return Brains;
