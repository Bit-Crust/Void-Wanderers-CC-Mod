local EditHistory = {};
EditHistory.__index = EditHistory;

EditHistory.limit = 100;

--The states from before each change, and those undone. Each is kept as a copy, so that what is changed later is none of them.
function EditHistory.new(copy)
	return setmetatable({ copy = copy, done = {}, undone = {}, savedAt = 0 }, EditHistory);
end

--Keeps the state from before a change, unless the change is of the same group as the last one, as all of one drag are.
function EditHistory:change(state, group)
	if group ~= nil and group == self.group then
		return;
	end

	--What was undone is let go, and with it the saved state if it was among those.
	if self.savedAt > #self.done then
		self.savedAt = -1;
	end

	self.group = group;
	self.undone = {};
	table.insert(self.done, { self.copy(state) });

	if #self.done > self.limit then
		table.remove(self.done, 1);
		self.savedAt = self.savedAt - 1;
	end
end

--The next change is a step of its own.
function EditHistory:close()
	self.group = nil;
end

function EditHistory:canStep(isForward)
	return #(isForward and self.undone or self.done) > 0;
end

--Whether there is a state a step back or forward, and that state. The given state is kept, to step back to.
function EditHistory:step(state, isForward)
	local entry = table.remove(isForward and self.undone or self.done);

	if not entry then
		return false;
	end

	table.insert(isForward and self.done or self.undone, { self.copy(state) });
	self.group = nil;
	return true, entry[1];
end

function EditHistory:isSaved()
	return self.savedAt == #self.done;
end

function EditHistory:markSaved()
	self.savedAt = #self.done;
	self.group = nil;
end

return EditHistory;
