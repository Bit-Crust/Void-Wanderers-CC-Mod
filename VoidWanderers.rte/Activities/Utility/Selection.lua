local Selection = {};
-----------------------------------------------------------------------
--	Returns array of n random elements from array list
-----------------------------------------------------------------------
function Selection.randomSampleOfList(list, n)
	local selection = {};

	-- If empty set or no elements requested, return empty selection
	-- If need real number, properly grab a handful
	if #list > 0 and n > 0 then
		-- Make a list of indices not once picked
		local remainder = {};

		for i = 1, #list do
			table.insert(remainder, i);
		end

		-- For as many as requested, or as many indices as there are, whichever is smaller, grab of remaining options
		for i = 1, math.min(#list, n) do
			local index = math.random(#remainder);
			table.insert(selection, list[remainder[index]]);
			table.remove(remainder, index);
		end

		-- And if we need even more, pick randomly from there
		if #list < n then
			for i = 1, n - #list do
				table.insert(selection, list[math.random(#list)]);
			end
		end
	end

	return selection;
end
-----------------------------------------------------------------------
-- Returns a weighted selection out of a list of values
-----------------------------------------------------------------------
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
