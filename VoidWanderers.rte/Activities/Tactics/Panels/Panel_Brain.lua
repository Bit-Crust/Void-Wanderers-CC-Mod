local BrainPanel = {};

function BrainPanel:Initialize(activity)
	self.activity = activity;
end

local function isJar(object)
	return object.PresetName == "Brain Case" and object:GetNumberValue("VW_BrainOfPlayer") ~= 0;
end

function BrainPanel:Create()
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if activity:PlayerActive(player) and activity:PlayerHuman(player) and not activity.playersWithBrains[player + 1] then
			local isPlayersJar = function(object)
				return isJar(object) and object:GetNumberValue("VW_BrainOfPlayer") - 1 == player;
			end;

			local jar = nil;

			for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
				if isPlayersJar(actor) then
					jar = actor;
					break;
				end
			end end

			if not jar then
				local object = activity:takeFromOffScene(isPlayersJar);

				if object then
					activity:putIntoScene(object);
					jar = ToActor(object);
				else
					jar = CreateActor("Brain Case", "Base.rte");
					jar:SetNumberValue("VW_BrainOfPlayer", player + 1);
					MovableMan:AddActor(jar);
				end
			end

			jar.Team = activity.constants.PlayerTeam;
			jar.Pos = activity.BrainPos[player + 1];
			activity.units.restoreBrainStateBackup(activity, jar, player);
			activity:SetPlayerBrain(jar, player);
			activity:SwitchToActor(jar, player, activity.constants.PlayerTeam);
		end
	end
end

function BrainPanel:Destroy()
	local jars = {};

	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if isJar(actor) and not actor.ToDelete then
			table.insert(jars, actor);
		end
	end end

	for _, jar in ipairs(jars) do
		self.activity:holdOffScene(MovableMan:RemoveActor(jar));
	end
end

function BrainPanel:Update()
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local actor = activity:GetControlledActor(player);

		if actor and MovableMan:IsActor(actor) then
			if actor.PresetName == "Brain Case" then
				local cont = actor:GetController();
				local pos = actor.Pos;

				if cont:IsState(Controller.PRESS_DOWN) then
					local faction = activity.GS["PlayerFaction"];
					local brain = activity.spawning.makeBrain(activity, faction, false);

					if brain then
						brain.Pos = actor.Pos + Vector(0, 20);
						brain.Team = Activity.TEAM_1;
						brain.Vel = Vector(0, 4);
						brain.AIMode = Actor.AIMODE_SENTRY;
						brain.Health = actor.Health / actor.MaxHealth * brain.MaxHealth;
						brain:SetNumberValue("VW_BrainOfPlayer", player + 1);
						activity.units.copyBrainState(actor, brain);

						for j = 1, activity.constants.MaxSavedItemsPerActor do
							if activity.GS["Brain" .. player .. "Item" .. j .. "Preset"] ~= nil then
								local item = activity.spawning.makeItem(
									activity.GS["Brain" .. player .. "Item" .. j .. "Class"],
									activity.GS["Brain" .. player .. "Item" .. j .. "Preset"],
									activity.GS["Brain" .. player .. "Item" .. j .. "Module"]
								);

								if item then
									brain:AddInventoryItem(item);
								end
							else
								break;
							end
						end

						MovableMan:AddActor(brain);

						activity:SwitchToActor(brain, player, activity.constants.PlayerTeam);
						activity:SetPlayerBrain(brain, player);
						activity.units.setPlayerBrainSkills(activity, brain, player);
						activity.units.setBrain(brain, true);

						activity.GS["Brain" .. player .. "Detached"] = "True";
						actor.ToDelete = true;
					end
				end
			elseif actor.Team == activity.vesselData["team"] and actor:GetNumberValue("VW_BrainOfPlayer") - 1 ~= Activity.PLAYER_NONE then
				local readytoattach = actor.Pos.X > activity.BrainPos[player + 1].X - 10
					and actor.Pos.X < activity.BrainPos[player + 1].X + 10
					and actor.Pos.Y > activity.BrainPos[player + 1].Y
					and SceneMan:ShortestDistance(actor.Pos, activity.BrainPos[player + 1], true).Magnitude < 100;
					
				local cont = activity:GetPlayerController(player);

				if cont:IsState(Controller.PRESS_UP) and readytoattach then
					local brain = CreateActor("Brain Case", "Base.rte");

					if brain then
						brain.Team = activity.constants.PlayerTeam;
						brain.Pos = activity.BrainPos[player + 1] + Vector(0, 8);
						brain.Health = actor.Health/actor.MaxHealth * brain.MaxHealth;
						brain:SetNumberValue("VW_BrainOfPlayer", player + 1);
						activity.units.copyBrainState(actor, brain);
						for j = 1, activity.constants.MaxSavedItemsPerActor do
							activity.GS["Brain" .. player .. "Item" .. j .. "Preset"] = nil;
							activity.GS["Brain" .. player .. "Item" .. j .. "Class"] = nil;
							activity.GS["Brain" .. player .. "Item" .. j .. "Module"] = nil;
						end
						local pre, cls, mdl = activity.units.getInventory(activity, actor);
						for j = 1, #pre do
							activity.GS["Brain" .. player .. "Item" .. j .. "Preset"] = pre[j];
							activity.GS["Brain" .. player .. "Item" .. j .. "Class"] = cls[j];
							activity.GS["Brain" .. player .. "Item" .. j .. "Module"] = mdl[j];
						end
						activity.GS["Brain" .. player .. "Detached"] = "False";

						if actor.GoldCarried > 0 then
							activity.economy.changePlayerGold(activity, actor.GoldCarried);
						end

						actor.ToDelete = true;
						MovableMan:AddActor(brain);
						activity:SwitchToActor(brain, player, activity.constants.PlayerTeam);
						activity:SetPlayerBrain(brain, player);
					end
				end
			end
		end
	end
end

return BrainPanel;
