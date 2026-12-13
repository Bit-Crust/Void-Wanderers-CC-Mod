local Locations = {};

function Locations.isLocationHasAttribute(activity, location, attribute)
	for _, locationAttribute in ipairs(activity.registry.locations[location] and activity.registry.locations[location].attributes or {}) do
		if locationAttribute == attribute then
			return true;
		end
	end

	return false;
end

function Locations.getLocationSecurity(activity, location)
	local securityLevel = 0;

	if location then
		if activity.GS["Security_" .. location] ~= nil then
			securityLevel = tonumber(activity.GS["Security_" .. location]);
		else
			securityLevel = (activity.registry.locations[location] and activity.registry.locations[location].security);
		end
	end

	return securityLevel;
end

function Locations.setLocationSecurity(activity, location, securityLevel)
	activity.GS["Security_" .. location] = securityLevel;
end

return Locations;
