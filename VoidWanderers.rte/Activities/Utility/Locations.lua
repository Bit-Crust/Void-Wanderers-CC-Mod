local Locations = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
-- Gets the current security at a location
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
-- Sets the security of a location
-----------------------------------------------------------------------
function Locations.setLocationSecurity(activity, location, securityLevel)
	activity.GS["Security_" .. location] = securityLevel;
end
-----------------------------------------------------------------------
-- Change the security of a location
-----------------------------------------------------------------------
function Locations.changeLocationSecurity(activity, location, increment)
	Locations.setLocationSecurity(activity, location, Locations.getLocationSecurity(activity, location) + increment);
end

return Locations;
