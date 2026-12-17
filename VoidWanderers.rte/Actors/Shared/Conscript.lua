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

--Returns what is offered, its price and who is paid, or nothing while the unit has others to answer for.
local function offerOf(self)
	if self:GetNumberValue("VW_Subordinates") > 0 then
		return nil;
	end

	local superior = self:NumberValueExists("VW_SuperiorID") and MovableMan:FindObjectByUniqueID(self:GetNumberValue("VW_SuperiorID"));

	if superior and IsActor(superior) then
		superior = ToActor(superior);
		return "Conscript for " .. self.price .. " gold, paid to " .. self.units.nameOf(superior), self.price, superior;
	elseif self:NumberValueExists("VW_Employer") and self:GetNumberValue("VW_Employer") == 0 then
		return "Ask to join", 0;
	end

	return "Conscript for " .. self.price .. " gold", self.price;
end

function Create(self)
	self.units = dofile("VoidWanderers.rte/Activities/Utility/Units.lua");
	if not self:NumberValueExists("VW_ConscriptPrice") then
		self:SetNumberValue("VW_ConscriptPrice", math.ceil(self:GetTotalValue(0, 1, 1) * (1 + math.random())));
	end

	self.price = self:GetNumberValue("VW_ConscriptPrice");
	self.interactDist = 30;

	self.pieSliceToAdd = CreatePieSlice("Monetary Access");

	self.offeredTo = {};
end

--MovableMan runs this while deleting, with objects it has already deleted still in its lists, so they must not be looked through.
function Destroy(self)
	withdrawAll(self);
end

function Update(self)
	local activity = ToGameActivity(ActivityMan:GetActivity());
	local text, cost, superior = offerOf(self);
	local offering = text and self.Status < Actor.DYING;

	if text ~= self.text then
		withdrawAll(self);
		self.text = text;
		self.pieSliceToAdd.Description = text or "";
	end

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
					if actor.GoldCarried >= cost then
						actor.GoldCarried = actor.GoldCarried - cost;
					else
						activity:ChangeTeamFunds(actor.GoldCarried - cost, actor.Team);
						actor.GoldCarried = 0;
					end

					if superior then
						superior.GoldCarried = superior.GoldCarried + cost;
					end

					actor:RemoveNumberValue("VW_AttemptAccess");

					withdrawAll(self);

					self:ClearAIWaypoints();
					self.units.setAlly(self, false);
					return;
				else
					for slice in actor.PieMenu.PieSlices do
						if slice.PresetName == self.pieSliceToAdd.PresetName and ToMovableObject(slice.OriginalSource).UniqueID == self.UniqueID then
							slice.Enabled = actor.GoldCarried >= cost or activity:GetTeamFunds(actor.Team) >= cost;
						end
					end
				end
			end
		end
	end
end