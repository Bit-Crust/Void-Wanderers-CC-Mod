local Scaling = {};

--What follows a value closely while it is small, and gets ever nearer to a limit without reaching it as the value grows. Difficulty has no highest, so whatever can't grow with it forever goes through this.
function Scaling.approach(value, limit)
	return limit > 0 and limit * math.tanh(value / limit) or 0;
end

--Past the last of its names, difficulty is counted.
function Scaling.securityText(activity, difficulty)
	local texts = activity.constants.LocationDifficultyTexts;
	return difficulty <= #texts and texts[difficulty] or texts[#texts] .. " +" .. difficulty - #texts;
end

--The class of vessel sent at a difficulty, of which none is larger than the last.
function Scaling.vesselClass(activity, difficulty)
	local classes = activity.constants.VesselClasses;
	return classes[math.min(difficulty, #classes)];
end

return Scaling;
