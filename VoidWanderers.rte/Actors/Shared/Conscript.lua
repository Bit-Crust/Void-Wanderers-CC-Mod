--Copying a pie menu, as cloning and saving do, drops the slices other objects added, so only the same object can hold this
--one, and it is looked up by UniqueID, which a deleted object gives up before the next takes its memory.
local function withdrawAll(self)
	for id in pairs(self.offeredTo) do
		local actor = MovableMan:FindObjectByUniqueID(id);

		if actor then
			ToActor(actor).PieMenu:RemovePieSlicesByOriginalSource(self);
		end
	end

	self.offeredTo = {};
end

function Create(self)
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	if not self:NumberValueExists("VW_ConscriptPrice") then
		self:SetNumberValue("VW_ConscriptPrice", math.ceil(self:GetTotalValue(0, 1, 1) * (1 + math.random())));
	end

	self.cost = self:GetNumberValue("VW_ConscriptPrice");
	self.text = "Conscript for " .. self.cost .. " gold";
	self.interactDist = 30;

	self.pieSliceToAdd = CreatePieSlice("Monetary Access");
	self.pieSliceToAdd.Description = self.text;

	self.offeredTo = {};
end

--MovableMan runs this while deleting, with objects it has already deleted still in its lists, so they must not be looked through.
function Destroy(self)
	withdrawAll(self);
end

function Update(self)
	local activity = ToGameActivity(ActivityMan:GetActivity());
	local offering = self.Status < Actor.DYING;

	for id in pairs(self.offeredTo) do
		local actor = MovableMan:FindObjectByUniqueID(id);
		actor = actor and ToActor(actor);

		if
			not (actor and offering and actor:IsPlayerControlled())
			or SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude > self.interactDist + actor.IndividualRadius
		then
			if actor then
				actor.PieMenu:RemovePieSlicesByOriginalSource(self);
			end

			self.offeredTo[id] = nil;
		end
	end

	if not offering then
		return;
	end

	for player = Activity.PLAYER_NONE + 1, Activity.MAXPLAYERCOUNT - 1 do
		local actor = activity:GetControlledActor(player);

		if actor then
			local distance = SceneMan:ShortestDistance(self.Pos, actor.Pos, true).Magnitude;

			if distance < self.interactDist + actor.IndividualRadius then
				actor.PieMenu:AddPieSliceIfPresetNameIsUnique(self.pieSliceToAdd, self, true, true);
				self.offeredTo[actor.UniqueID] = true;
			end

			if distance < self.interactDist + actor.IndividualRadius + 3 then
				if actor:GetNumberValue("VW_AttemptAccess") == self.UniqueID then
					if actor.GoldCarried >= self.cost then
						actor.GoldCarried = actor.GoldCarried - self.cost;
					else
						activity:ChangeTeamFunds(actor.GoldCarried - self.cost, actor.Team);
						actor.GoldCarried = 0;
					end

					actor:RemoveNumberValue("VW_AttemptAccess");

					withdrawAll(self);

					self:ClearAIWaypoints();
					self.units.setAlly(self, false);
					return;
				else
					for slice in actor.PieMenu.PieSlices do
						if slice.PresetName == self.pieSliceToAdd.PresetName and ToMovableObject(slice.OriginalSource).UniqueID == self.UniqueID then
							slice.Enabled = actor.GoldCarried >= self.cost or activity:GetTeamFunds(actor.Team) >= self.cost;
						end
					end
				end
			end
		end
	end
end