--What every panel is: a unit stood at each of its positions, which players use by taking control of it.
local Panel = {};

function Panel:Initialize(activity)
	self.activity = activity;
	self.actors = {};
	self.isOn = false;
end

function Panel:Positions()
	return { self.pos };
end

--A resumed scene already has the units its panels are, though those of earlier saves have no number.
function Panel:Find(number)
	for _, set in ipairs{ MovableMan.Actors, MovableMan.AddedActors } do for actor in set do
		if actor.PresetName == self.presetName and math.max(1, actor:GetNumberValue("VW_PanelNumber")) == number and not actor.ToDelete then
			return actor;
		end
	end end

	return nil;
end

function Panel:Open()
	local positions = self:Positions();

	for number, pos in ipairs(positions) do
		local actor = self.actors[number] and self.actors[number]:actor();

		if not actor then
			actor = self:Find(number);

			if not actor then
				actor = CreateActor(self.presetName, "VoidWanderers.rte");
				actor.Team = Activity.TEAM_1;
				MovableMan:AddActor(actor);
			end

			actor:SetNumberValue("VW_PanelNumber", number);
			self.actors[number] = MOHandle(actor);
		end

		actor.Pos = pos;
		actor.Health = 100;
	end

	self.isOn = #positions > 0;
end

function Panel:Close()
	for _, handle in pairs(self.actors) do
		local actor = handle:actor();

		if actor then
			actor.ToDelete = true;
		end
	end

	self.actors = {};
	self.isOn = false;
end

--Whoever controls the panel, even while they are choosing another unit.
function Panel:Holder(number)
	local actor = self.actors[number] and self.actors[number]:actor();

	if actor then
		for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
			local controlled = self.activity:GetControlledActor(player);

			if MovableMan:IsActor(controlled) and controlled.UniqueID == actor.UniqueID then
				return player;
			end
		end
	end

	return nil;
end

function Panel:User(number)
	local holder = self:Holder(number);

	return holder and self.activity:GetViewState(holder) == Activity.NORMAL and holder or nil;
end

function Panel:GiveTo(player)
	self.activity:SwitchToActor(self.actors[1]:actor(), player, Activity.TEAM_1);
end

--An open panel is shown to its user, and to everyone else only where it is.
function Panel:DrawIdleToOthers(number)
	local activity = self.activity;
	local user = self:User(number);

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if player ~= user and activity:PlayerActive(player) and activity:PlayerHuman(player) then
			self:DrawIdle(activity:ScreenOfPlayer(player), number);
		end
	end
end

return Panel;
