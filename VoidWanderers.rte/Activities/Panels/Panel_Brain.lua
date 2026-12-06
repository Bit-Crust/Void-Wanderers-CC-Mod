local BrainPanel = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BrainPanel:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BrainPanel:Create() end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function BrainPanel:Destroy() end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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
					local brain = CF. MakeBrain(faction, false);

					if brain then
						brain.Pos = actor.Pos + Vector(0, 20);
						brain.Team = Activity.TEAM_1;
						brain.Vel = Vector(0, 4);
						brain.AIMode = Actor.AIMODE_SENTRY;
						brain.Health = actor.Health / actor.MaxHealth * brain.MaxHealth;
						brain.PieMenu:AddPieSlice(CreatePieSlice("RPG Brain PDA", "VoidWanderers.rte"), nil);
						brain:SetNumberValue("VW_BrainOfPlayer", player + 1);

						for j = 1, CF.MaxSavedItemsPerActor do
							if activity.GS["Brain" .. player .. "Item" .. j .. "Preset"] ~= nil then
								local item = CF.MakeItem(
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

						-- Only add to scene after everything is sorted
						MovableMan:AddActor(brain);

						-- Then switch
						activity:SwitchToActor(brain, player, CF.PlayerTeam);
						activity:SetPlayerBrain(brain, player);
						CF.SetBrain(brain, true);

						-- Then record
						activity.GS["Brain" .. player .. "Detached"] = "True";
						activity.createdBrainCases[player] = nil;
						actor.ToDelete = true;

						-- Maintain identity only if it was ever determined
						if activity.GS["Brain" .. player .. "Identity"] ~= nil then
							brain:SetNumberValue("Identity", tonumber(activity.GS["Brain" .. player .. "Identity"]));
						end
					end
				end
				-- Process brain attachment
			elseif actor.Team == activity.vesselData["team"] and actor:GetNumberValue("VW_BrainOfPlayer") - 1 ~= Activity.PLAYER_NONE then
				local readytoattach = actor.Pos.X > activity.BrainPos[player + 1].X - 10
					and actor.Pos.X < activity.BrainPos[player + 1].X + 10
					and actor.Pos.Y > activity.BrainPos[player + 1].Y
					and CF.Dist(actor.Pos, activity.BrainPos[player + 1]) < 100;
					
				local cont = activity:GetPlayerController(player);

				if cont:IsState(Controller.PRESS_UP) and readytoattach then
					local brain = CreateActor("Brain Case", "Base.rte")

					if brain then
						brain.Team = CF.PlayerTeam
						brain.Pos = activity.BrainPos[player + 1] + Vector(0, 8)
						brain.Health = actor.Health/actor.MaxHealth * brain.MaxHealth
						brain:SetNumberValue("VW_BrainOfPlayer", player + 1)
						-- Clear inventory
						for j = 1, CF.MaxSavedItemsPerActor do
							activity.GS["Brain" .. player .. "Item" .. j .. "Preset"] = nil
							activity.GS["Brain" .. player .. "Item" .. j .. "Class"] = nil
							activity.GS["Brain" .. player .. "Item" .. j .. "Module"] = nil
						end
						-- Save inventory
						local pre, cls, mdl = CF.GetInventory(actor)
						for j = 1, #pre do
							activity.GS["Brain" .. player .. "Item" .. j .. "Preset"] = pre[j]
							activity.GS["Brain" .. player .. "Item" .. j .. "Class"] = cls[j]
							activity.GS["Brain" .. player .. "Item" .. j .. "Module"] = mdl[j]
						end
						activity.GS["Brain" .. player .. "Detached"] = "False"
						activity.createdBrainCases[player] = brain

						if actor.GoldCarried > 0 then
							CF.ChangePlayerGold(activity.GS, actor.GoldCarried);
						end

						if activity.GS["Brain" .. player .. "Identity"] == nil then
							activity.GS["Brain" .. player .. "Identity"] = actor:GetNumberValue("Identity");
						end

						actor.ToDelete = true;
						MovableMan:AddActor(brain);
						activity:SwitchToActor(brain, player, CF.PlayerTeam);
						activity:SetPlayerBrain(brain, player);
					end
				end
			end
		end
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return BrainPanel;
