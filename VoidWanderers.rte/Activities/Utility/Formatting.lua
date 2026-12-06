local Formatting = {};
-----------------------------------------------------------------------
-- Converts time in second to string h:mm:ss
-----------------------------------------------------------------------
function Formatting.convertTimeToString(period)
	local timestr = "";

	local hours = (period - period % 3600) / 3600;
	period = period - hours * 3600;
	local minutes = (period - period % 60) / 60;
	period = period - minutes * 60;
	local seconds = period;

	if hours > 0 then
		timestr = timestr .. string.format("%d", hours) .. ":";
	end

	local s;
	s = tostring(minutes);

	if #s < 2 then
		s = "0" .. s;
	end

	timestr = timestr .. s .. ":";

	s = tostring(seconds);

	if #s < 2 then
		s = "0" .. s;
	end

	timestr = timestr .. s;

	return timestr;
end
-----------------------------------------------------------------------
--	Truncate a number to a whole value with digits of precision, rounded up
-----------------------------------------------------------------------
function Formatting.truncateNumber(value, digits)
	local digitFactor = math.pow(10, math.max(0, math.floor(math.log10(value)) - digits));
	return math.ceil(value / digitFactor) * digitFactor;
end
-----------------------------------------------------------------------
--	Format a large quantity for display
-----------------------------------------------------------------------
function Formatting.formatLargeQuantity(value)
	local number = Formatting.truncateNumber(value, 2);
	local thousands = math.min(1, math.max(0, math.floor(math.log10(number) / 3)));
	number = number / math.pow(1000, thousands);
	return tostring(number) .. ({[0] = "", [1] = "k"})[thousands];
end

return Formatting;
