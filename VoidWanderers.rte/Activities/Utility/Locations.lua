local Locations = {};

function Locations.isLocationHasAttribute(activity, location, attribute)
	local attributes = activity.registry.LocationAttributes[location];

	if attributes ~= nil then
		for i = 1, #attributes do
			if attributes[i] == attribute then
				return true;
			end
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
			securityLevel = activity.registry.LocationSecurity[location];
		end
	end

	return securityLevel;
end

function Locations.setLocationSecurity(activity, location, securityLevel)
	activity.GS["Security_" .. location] = securityLevel;
end

return Locations;
