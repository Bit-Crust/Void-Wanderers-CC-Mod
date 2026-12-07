local DataFiles = {};
-----------------------------------------------------------------------
-- Returns true if string ends with 'End'
-----------------------------------------------------------------------
function DataFiles.stringEnds(String, End)
	return End == "" or string.sub(String, -string.len(End)) == End;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function DataFiles.parseLine(s)
	local pos1, pos2;
	pos = string.find(s, "=");

	if pos ~= nil then
		local param, value;
		s = string.gsub(s, "\n", "");
		s = string.gsub(s, "\r", "");
		param = string.sub(s, 1, pos - 1);
		value = string.sub(s, pos + 1, string.len(s));
		return param, value;
	else
		return nil;
	end
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function DataFiles.readDataFile(filePath)
	local config = nil;

	if LuaMan:FileExists(filePath) then
		config = {};
		local file = LuaMan:FileOpen(filePath, "r");

		while not LuaMan:FileEOF(file) do
			local param, value = DataFiles.parseLine(LuaMan:FileReadLine(file));

			if param then
				config[param] = value;
			end
		end

		LuaMan:FileClose(file);
	end

	return config;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function DataFiles.writeDataFile(data, filePath)
	local file = LuaMan:FileOpen(filePath, "w");
	local sorted = DataFiles.getSortedListFromTable(data);

	for i = 1, #sorted do
		LuaMan:FileWriteLine(file, tostring(sorted[i].Key) .. "=" .. tostring(sorted[i].Value) .. "\n");
	end

	return LuaMan:FileClose(file);
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function DataFiles.getSortedListFromTable(arr)
	local newArray = {};

	for key, value in pairs(arr) do
		table.insert(newArray, {
			Key = key,
			Value = value,
		})
	end

	for i = 1, #newArray do
		for j = 1, #newArray - 1 do
			if newArray[j].Key > newArray[j + 1].Key then
				table.insert(newArray, j + 1, table.remove(newArray, j));
			end
		end
	end

	return newArray;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function DataFiles.isFileExists(filename)
	return LuaMan:FileExists(filename);
end

return DataFiles;
