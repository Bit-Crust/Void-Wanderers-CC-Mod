local Command = {};

function Command:Initialize(activity)
	self.activity = activity;
	self.superior = nil;
	self.hasCommander = false;
end

--Allied troops answer to the foremost of their officers in the scene, and to the next should that one fall. Whom each answers to,
--and how many answer to them, is kept on the units, as their scripts may run in another Lua state than the activity's.
function Command:Update()
	local units = self.activity.units;
	local allies = {};
	local foremost = 0;

	self.superior = nil;
	self.hasCommander = false;

	for actor in MovableMan.Actors do
		if (IsAHuman(actor) or IsACrab(actor)) and actor.Team == Activity.TEAM_1 and not actor:IsDead() then
			if units.isAlly(actor) then
				local standing = units.officerStanding(actor);
				table.insert(allies, actor);

				if standing > foremost then
					foremost = standing;
					self.superior = actor;
				end
			elseif units.officerStanding(actor) > 0 then
				self.hasCommander = true;
			end
		end
	end

	local superiorID = self.superior and self.superior.UniqueID;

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

--Returns why the allied unit takes no orders from the players, or nothing if it does.
function Command:Refusal(ally)
	local activity = self.activity;
	local mission = activity.mission;

	if mission and mission.keepsAtTask and mission:keepsAtTask(activity, ally) then
		return "ON DUTY";
	elseif self.superior and ally.UniqueID == self.superior.UniqueID then
		return "IN COMMAND";
	elseif self.superior then
		return "ANSWERS TO " .. activity.units.nameOf(self.superior):upper();
	elseif not self.hasCommander then
		return "NEEDS A COMMANDER PRESENT";
	end

	return nil;
end

return Command;
