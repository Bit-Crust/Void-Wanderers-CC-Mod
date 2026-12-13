local DataFiles = {};

function DataFiles.readDataFile(filePath)
	local config = nil;

	if LuaMan:FileExists(filePath) then
		config = {};
		local file = LuaMan:FileOpen(filePath, "r");

		while not LuaMan:FileEOF(file) do
			local line = LuaMan:FileReadLine(file);
			local pos = string.find(line, "=");

			if pos ~= nil then
				line = string.gsub(line, "[\r\n]", "");
				config[string.sub(line, 1, pos - 1)] = string.sub(line, pos + 1);
			end
		end

		LuaMan:FileClose(file);
	end

	return config;
end

function DataFiles.writeDataFile(data, filePath)
	local file = LuaMan:FileOpen(filePath, "w");
	local keys = {};

	for key in pairs(data) do
		keys[#keys + 1] = key;
	end

	table.sort(keys);

	for _, key in ipairs(keys) do
		LuaMan:FileWriteLine(file, tostring(key) .. "=" .. tostring(data[key]) .. "\n");
	end

	return LuaMan:FileClose(file);
end

function DataFiles.sceneDataDirectory(moduleName)
	if moduleName == "VoidWanderers.rte" then
		return "VoidWanderers.rte/Scenes/Data/";
	end

	return "VoidWanderers.rte/Support/" .. moduleName .. "/Scenes/Data/";
end

return DataFiles;
