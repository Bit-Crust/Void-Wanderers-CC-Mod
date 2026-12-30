local Scaling = {};

--What follows a value closely while it is small, and gets ever nearer to a limit without reaching it as the value grows. Difficulty has no highest, so whatever can't grow with it forever goes through this.
function Scaling.approach(value, limit)
	return limit > 0 and limit * math.tanh(value / limit) or 0;
end

--How security is put into words: by the nearest of as many equal parts of a full garrison as there are words.
function Scaling.securityText(activity, occupancy)
	local texts = activity.constants.SecurityTexts;
	return texts[math.max(1, math.floor(occupancy * #texts + 0.5))];
end

--The security of a place whose defenders aren't a garrison, as the part of one that would be there at a difficulty.
function Scaling.typicalOccupancy(activity, difficulty)
	return Scaling.approach(difficulty / activity.constants.HighDifficulty, 1);
end

--The class of vessel sent at a difficulty, of which none is larger than the last.
function Scaling.vesselClass(activity, difficulty)
	local classes = activity.constants.VesselClasses;
	return classes[math.min(difficulty, #classes)];
end

return Scaling;
