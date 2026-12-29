local Command = {};

function Command:Initialize(activity)
	self.activity = activity;
end

--Allied troops answer to the foremost of their officers in the scene, and to the next should that one fall. Whom each answers to,
--and how many answer to them, is kept on the units, as their scripts may run in another Lua state than the activity's.
function Command:Update()
	local units = self.activity.units;
	local allies = {};
	local foremost = 0;
	local superiorID = nil;

	for actor in MovableMan.Actors do
		if (IsAHuman(actor) or IsACrab(actor)) and actor.Team == Activity.TEAM_1 and units.isAlly(actor) and not actor:IsDead() then
			local standing = units.officerStanding(actor);
			table.insert(allies, actor);

			if standing > foremost then
				foremost = standing;
				superiorID = actor.UniqueID;
			end
		end
	end

	for _, ally in ipairs(allies) do
		if not superiorID then
			ally:RemoveNumberValue("VW_SuperiorID");
			ally:RemoveNumberValue("VW_Subordinates");
		elseif ally.UniqueID == superiorID then
			ally:RemoveNumberValue("VW_SuperiorID");
			ally:SetNumberValue("VW_Subordinates", #allies - 1);
		else
			ally:SetNumberValue("VW_SuperiorID", superiorID);
			ally:RemoveNumberValue("VW_Subordinates");
		end
	end
end

return Command;
