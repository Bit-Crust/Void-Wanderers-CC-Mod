local saveLoadHandler = dofile("Base.rte/Activities/Utility/SaveLoadHandler.lua");

--The base handler writes a string key bare, so one that is not a Lua name, as many of the game state's are, leaves the whole table
--unreadable; this wants fixing upstream. It also reads any string value with a Vector's, Area's, Timer's or MO's marker in it as
--one. So every string it is given is first encoded into letters and digits, which it can neither write wrongly nor misread.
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

	if type(value) == "function" or (type(value) == "table" and value.ClassName == "MOHandle") then
		error("SaveLoadHandler cannot save " .. path .. "; its owner's save should turn it into plain values.");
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
