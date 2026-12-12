local BombsPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BombsPanel:Initialize(activity)
	self.activity = activity;
	self.inBombMode = false;
	self.lastKnownPosition = nil;
	self.target = nil;
	self.startTime = nil;
	self.loadTime = nil;
	self.range = nil;
	self.payload = {};
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BombsPanel:Create()
	local panelActor = CreateActor("Bomb Control Panel");
	if panelActor ~= nil then
		panelActor.Pos = Vector(0, 0);
		panelActor.Team = self.activity.constants.PlayerTeam;
		MovableMan:AddActor(panelActor);
		self.actor = MOHandle(panelActor);
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BombsPanel:Destroy()
	local panelActor = self.actor and self.actor:actor();

	if panelActor then
		panelActor.ToDelete = true;
	end

	self.actor = nil;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BombsPanel:Update()
	local activity = self.activity;
	local panelActor = self.actor and self.actor:actor();

	if panelActor then
		local isactive = false;

		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local act = activity:GetControlledActor(player);

			if act and MovableMan:IsActor(act) and act.PresetName == "Bomb Control Panel" then
				self.inBombMode = true;
				isactive = true;
				local pos = panelActor.Pos;
				local cont = activity:GetPlayerController(player);

				local left = false;
				local right = false;

				if self.target == nil then
					if cont:IsState(Controller.PRESS_LEFT) then
						left = true;
					end

					if cont:IsState(Controller.PRESS_RIGHT) then
						right = true;
					end

					if activity.HoldTimer[player + 1]:IsPastSimMS(activity.constants.KeyRepeatDelay) then
						activity.HoldTimer[player + 1]:Reset();

						if cont:IsState(Controller.HOLD_LEFT) then
							left = true;
						end

						if cont:IsState(Controller.HOLD_RIGHT) then
							right = true;
						end
					end

					if left then
						pos.X = pos.X - 15;
						if pos.X < 0 then
							pos.X = SceneMan.Scene.Width - math.abs(pos.X);
						end
					end

					if right then
						pos.X = pos.X + 15;
						if pos.X > SceneMan.Scene.Width then
							pos.X = pos.X - SceneMan.Scene.Width;
						end
					end
				end

				local bombpos = SceneMan:MovePointToGround(Vector(pos.X, 0), 20, 3);

				if bombpos.Y < 0 then
					bombpos.Y = 0;
				end

				if bombpos.Y > SceneMan.Scene.Height then
					bombpos.Y = SceneMan.Scene.Height;
				end

				panelActor.Pos = bombpos;

				local range;

				if SceneMan:IsUnseen(bombpos.X, bombpos.Y, activity.constants.PlayerTeam) then
					range = activity.constants.BombUnseenRange;
				else
					range = activity.constants.BombSeenRange;
				end

				local s = "SELECT TARGET";

				if self.target ~= nil then
					s = "";
					if tonumber(activity.GS["Time"]) <= self.startTime + self.loadTime then
						s = "LOADING BOMBS\nT-"
							.. tostring(self.startTime + self.loadTime + activity.constants.BombFlightInterval - tonumber(activity.GS["Time"]));
					elseif tonumber(activity.GS["Time"]) <= self.startTime + self.loadTime + activity.constants.BombFlightInterval then
						s = "BOMBS RELEASED\nT-"
							.. tostring(self.startTime + self.loadTime + activity.constants.BombFlightInterval - tonumber(activity.GS["Time"]));
					end
				else
					self.lastKnownPosition = bombpos;
				end
				activity:AddObjectivePoint(s, bombpos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);

				local x = pos.X - range / 4;
				if x < 0 then
					x = SceneMan.Scene.Width - math.abs(x);
				end
				local targetpos = SceneMan:MovePointToGround(Vector(x, 0), 20, 3);
				activity:AddObjectivePoint("", targetpos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);

				local x = pos.X - range / 2;
				if x < 0 then
					x = SceneMan.Scene.Width - math.abs(x);
				end
				local targetpos = SceneMan:MovePointToGround(Vector(x, 0), 20, 3);
				activity:AddObjectivePoint("", targetpos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);

				local x = pos.X + range / 4;
				if x > SceneMan.Scene.Width then
					x = x - SceneMan.Scene.Width;
				end
				local targetpos = SceneMan:MovePointToGround(Vector(x, 0), 20, 3);
				activity:AddObjectivePoint("", targetpos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);

				local x = pos.X + range / 2;
				if x > SceneMan.Scene.Width then
					x = x - SceneMan.Scene.Width;
				end
				local targetpos = SceneMan:MovePointToGround(Vector(x, 0), 20, 3);
				activity:AddObjectivePoint("", targetpos, activity.constants.PlayerTeam, GameActivity.ARROWDOWN);

				if activity.firePressState[player] == activity.pressStates.FRESH then
					if self.target == nil then
						self.target = bombpos.X;
						self.startTime = tonumber(activity.GS["Time"]);
						self.loadTime = math.ceil(
							#self.payload / tonumber(activity.GS["PlayerVesselBombBays"])
						) * activity.constants.BombLoadInterval;
						self.range = range;
						self.lastBombShot = tonumber(activity.GS["Time"]);
						self.count = 1;

						-- Commit bombs to storage
						activity.storage.setBombsArray(activity, activity.Bombs);
					end
				end
			end
		end

		-- Destroy bomb actor if it's not selected anymore
		if not isactive then
			-- If we started to drop the bombs then LZ update routine will delete bombing actor once everything is finished
			-- we need to allow player to watch the results of bombing
			if self.target == nil then
				self:Destroy();
			end
		end
	end

	if self.target ~= nil then
		if tonumber(activity.GS["Time"]) > self.startTime + self.loadTime + activity.constants.BombFlightInterval then
			if tonumber(activity.GS["Time"]) > self.lastBombShot + activity.constants.BombInterval then
				self.lastBombShot = tonumber(activity.GS["Time"]);
				self.inBombMode = true;

				for returningUnits = 1, tonumber(activity.GS["PlayerVesselBombBays"]) do
					local bombpos = Vector(
						self.target - self.range / 2 + math.random(self.range),
						-40
					);

					local bomb = activity.spawning.makeItem(
						self.payload[self.count].Class,
						self.payload[self.count].Preset,
						self.payload[self.count].Module
					);
					if bomb then
						bomb.Pos = bombpos;
						MovableMan:AddItem(bomb);
					end

					self.count = self.count + 1;
					if self.count > #self.payload then
						break;
					end
				end

				-- Alert all enemy units in target area when bombs fall
				if self.count == 2 and #self.payload > 1 then
					for actor in MovableMan.Actors do
						if
							actor.Team ~= activity.constants.PlayerTeam
							and actor.AIMode == Actor.AIMODE_SENTRY
							and (actor.ClassName == "AHuman" or actor.ClassName == "ACrab")
						then
							if SceneMan:ShortestDistance(actor.Pos, self.lastKnownPosition, true).Magnitude < self.range * 1.5 then
								actor.AIMode = Actor.AIMODE_PATROL;
							end
						end
					end
				end

				-- Bombing over, clean everything
				if self.count > #self.payload then
					self:Destroy();

					self.target = nil;
					self.startTime = nil;
					self.loadTime = nil;
					self.range = nil;
					self.count = nil;
					self.inBombMode = false;
				end
			end
		end
	end
	
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return BombsPanel;
