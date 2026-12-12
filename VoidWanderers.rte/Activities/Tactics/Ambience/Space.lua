local ambience = {};

function ambience:create(activity)
	self.nextHealthDamage = tonumber(activity.GS["Time"]);
end

function ambience:update(activity)
end

return ambience;
