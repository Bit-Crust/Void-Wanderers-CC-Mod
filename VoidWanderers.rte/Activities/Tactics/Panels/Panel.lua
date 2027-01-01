--What every panel is: a place, or several, which players go to as they would to a unit and use from there.
local Panel = {};

function Panel:Initialize(activity)
	self.activity = activity;
	self.isOn = false;
end

function Panel:Positions()
	return { self.pos };
end

function Panel:Open()
	self.isOn = #self:Positions() > 0;
end

function Panel:Close()
	self.isOn = false;
end

function Panel:IsUsedBy(player, number)
	return self.activity.panelAccess:IsUsing(player, self, number);
end

--Whoever is at the panel, even while they are choosing where to go next.
function Panel:Holder(number)
	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if self.activity.panelAccess:IsHolding(player, self, number) then
			return player;
		end
	end

	return nil;
end

function Panel:User(number)
	local holder = self:Holder(number);

	return holder and self:IsUsedBy(holder, number) and holder or nil;
end

function Panel:GiveTo(player)
	self.activity.panelAccess:Use(player, self, 1);
end

--An open panel is shown to its user, and to everyone else only where it is.
function Panel:DrawIdleToOthers(number)
	local activity = self.activity;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		if not self:IsUsedBy(player, number) and activity:PlayerActive(player) and activity:PlayerHuman(player) then
			self:DrawIdle(activity:ScreenOfPlayer(player), number);
		end
	end
end

return Panel;
