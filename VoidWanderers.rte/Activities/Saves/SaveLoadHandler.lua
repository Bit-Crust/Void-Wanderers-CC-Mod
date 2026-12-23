local saveLoadHandler = dofile("Base.rte/Activities/Utility/SaveLoadHandler.lua");

--The base handler writes a string key bare, so one that is not a Lua name, as many of the game state's are, leaves the whole table
--unreadable; this wants fixing upstream. It also reads any string value with a Vector's, Area's, Timer's or MO's marker in it as
--one. So every string it is given is first encoded into letters and digits, which it can neither write wrongly nor misread.
--It also forgets a Timer's limit, and keeps only the name of an Area, which is lost unless the scene has one by that name. So
--these, and an MOHandle, which it does not know, are encoded into strings as well, and the first letter of an encoded string
--tells which it was.
function saveLoadHandler:encodeString(text)
	return "S" .. text:gsub("[^A-PR-Za-z0-9]", function(character)
		return string.format("Q%02X", character:byte());
	end);
end

function saveLoadHandler:decodeString(text)
	return (text:sub(2):gsub("Q(%x%x)", function(code)
		return string.char(tonumber(code, 16));
	end));
end

function saveLoadHandler:encodeValue(value, path)
	if type(value) == "string" then
		return self:encodeString(value);
	end

	if type(value) == "userdata" and value.ElapsedSimTimeMS then
		return string.format("T%.17g_%.17g_%.17g", value.ElapsedSimTimeMS, value.ElapsedRealTimeMS, value:GetSimTimeLimitMS());
	end

	if type(value) == "userdata" and value.ClassName == "Area" then
		local encoded = "A" .. self:encodeString(value.Name);

		for box in value.Boxes do
			encoded = encoded .. string.format("_%.17g_%.17g_%.17g_%.17g", box.Corner.X, box.Corner.Y, box.Width, box.Height);
		end

		return encoded;
	end

	if type(value) == "table" and value.ClassName == "MOHandle" then
		return "H" .. self:encodeString(value.tag);
	end

	if type(value) == "function" then
		error("SaveLoadHandler cannot save " .. path .. ", which is a function.");
	end

	if type(value) ~= "table" then
		return value;
	end

	local encoded = {};

	for key, field in pairs(value) do
		encoded[type(key) == "string" and self:encodeString(key) or key] = self:encodeValue(field, path .. "." .. tostring(key));
	end

	return encoded;
end

function saveLoadHandler:decodeValue(value)
	if type(value) == "string" then
		local kind = value:sub(1, 1);

		if kind == "T" then
			local elapsedSimTime, elapsedRealTime, simTimeLimit = value:match("^T(.-)_(.-)_(.+)$");
			local timer = Timer();
			timer.ElapsedSimTimeMS = tonumber(elapsedSimTime);
			timer.ElapsedRealTimeMS = tonumber(elapsedRealTime);
			timer:SetSimTimeLimitMS(tonumber(simTimeLimit));

			return timer;
		elseif kind == "A" then
			local name, boxes = value:match("^A(%w+)(.*)$");
			local area = Area(self:decodeString(name));

			for x, y, width, height in boxes:gmatch("_([^_]+)_([^_]+)_([^_]+)_([^_]+)") do
				area:AddBox(Box(Vector(tonumber(x), tonumber(y)), tonumber(width), tonumber(height)));
			end

			return area;
		elseif kind == "H" then
			return MOHandle(self:decodeString(value:sub(2)));
		end

		return self:decodeString(value);
	end

	if type(value) ~= "table" then
		return value;
	end

	local decoded = {};

	for key, field in pairs(value) do
		decoded[type(key) == "string" and self:decodeString(key) or key] = self:decodeValue(field);
	end

	return decoded;
end

function saveLoadHandler:SaveTableAsString(name, tab)
	getmetatable(self).__index.SaveTableAsString(self, name, self:encodeValue(tab, name));
end

function saveLoadHandler:ReadSavedStringAsTable(name)
	return self:decodeValue(getmetatable(self).__index.ReadSavedStringAsTable(self, name));
end

return saveLoadHandler;
