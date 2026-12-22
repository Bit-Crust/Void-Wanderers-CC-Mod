local Selection = {};

function Selection.randomSampleOfList(list, n)
	local selection = {};

	if #list > 0 and n > 0 then
		local remainder = {};

		for i = 1, #list do
			table.insert(remainder, i);
		end

		for i = 1, math.min(#list, n) do
			local index = math.random(#remainder);
			table.insert(selection, list[remainder[index]]);
			table.remove(remainder, index);
		end

		if #list < n then
			for i = 1, n - #list do
				table.insert(selection, list[math.random(#list)]);
			end
		end
	end

	return selection;
end

function Selection.weightedSelection(list)
	if list or error("No list passed to Selection.weightedSelection", 2) then
		local candidates = {};
		local sum = 0;

		for i = 1, #list do
			sum = sum + list[i];
			table.insert(candidates, sum);
		end

		local pick = math.random() * sum;

		for i = 1, #candidates do
			if pick <= candidates[i] then
				return i;
			end
		end
	end
	
	return nil;
end

return Selection;
