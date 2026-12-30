local UnitDisplay = {};

function UnitDisplay:Initialize(activity)
	self.activity = activity;

	self.loadoutIcons = {
		{ path = "VoidWanderers.rte/GUIs/Icons/Elite.png", groups = { "Artifacts" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Breacher.png", groups = { "Tools - Breaching" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Digger.png", groups = { "Tools - Diggers" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Builder.png", groups = { "Tools - Constructors" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Explosives.png", groups = { "Weapons - Explosive" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Sniper.png", groups = { "Weapons - Sniper" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Melee.png", groups = { "Weapons - Melee" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Shield.png", groups = { "Shields" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Scanner.png", names = { "Scanner" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Engineer.png", names = { "Disarmer" } },
		{ path = "VoidWanderers.rte/GUIs/Icons/Medic.png", names = { "Medikit", "Medical Dart Gun", "First Aid Kit", "Medical Healer Mk3" } },
	};
end

function UnitDisplay:Update()
	for actor in MovableMan.Actors do
		local isSeen = not SceneMan:IsUnseen(actor.Pos.X, actor.Pos.Y, Activity.TEAM_1);

		self:HideUnseen(actor, isSeen);

		if self.activity.constants.EnableIcons and isSeen and actor.HUDVisible and (actor.Team == Activity.TEAM_1 or SettingsMan.ShowEnemyHUD) then
			self:Draw(actor);
		end
	end
end

--The engine hides only other teams' HUDs in the unseen, and allies are of the players' team without revealing it.
function UnitDisplay:HideUnseen(actor, isSeen)
	if not isSeen and actor.HUDVisible then
		actor.HUDVisible = false;
		actor:SetNumberValue("VW_HUDUnseen", 1);
	elseif isSeen and actor:NumberValueExists("VW_HUDUnseen") then
		actor.HUDVisible = true;
		actor:RemoveNumberValue("VW_HUDUnseen");
	end
end

function UnitDisplay:Draw(actor)
	local activity = self.activity;
	local units = activity.units;
	local isFriendly = actor.Team == Activity.TEAM_1;
	local name = actor:GetStringValue("VW_Name") or "";
	local isNamed = name ~= "" or activity.naming:IsNaming(actor);
	local hasBadge = not units.isBrain(actor) and (isFriendly or actor:GetNumberValue("VW_Veterancy") > 0 or actor:GetNumberValue("VW_Prestige") > 0);
	local travel = actor.Vel * rte.PxTravelledPerFrame;
	local hasIconColumn = false;

	if isFriendly and not actor:GetController():IsState(Controller.PIE_MENU_ACTIVE) then
		local pos = (actor.Pos + travel + Vector(-8, -math.ceil(actor.Height * 0.5) + 8)).Floored;

		if units.isAlly(actor) or units.isBrain(actor) and not units.isPlayerBrain(actor) then
			local path = units.isBrain(actor) and "VoidWanderers.rte/GUIs/Icons/Brain.png" or "VoidWanderers.rte/GUIs/Icons/Ally.png";
			PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos, path, 0, false, false);
		else
			hasIconColumn = self:DrawLoadout(actor, pos + Vector(-13, 0), Vector(0, isNamed and 13 or -13));
		end
	end

	if isNamed or hasBadge then
		local offsetY = actor:IsPlayerControlled() and actor.ItemInReach and -8 or -1;
		local namePos = (actor.AboveHUDPos + travel + Vector(1, offsetY - 7)).Floored;
		local badgePos = (actor.Pos + travel + Vector(hasIconColumn and -34 or -20, 8 - actor.Height * 0.5)).Floored;
		local controllingPlayer = actor:GetController().Player;

		if controllingPlayer == Activity.PLAYER_NONE then
			self:DrawOverhead(actor, Activity.PLAYER_NONE, name, namePos, hasBadge and badgePos);
		else
			for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
				local screen = activity:ScreenOfPlayer(player);

				if screen >= 0 and player == controllingPlayer then
					self:DrawInCorner(actor, screen, name, hasBadge);
				elseif screen >= 0 then
					self:DrawOverhead(actor, screen, name, namePos, hasBadge and badgePos);
				end
			end
		end
	end
end

--Returns whether there was anything to draw.
function UnitDisplay:DrawLoadout(actor, pos, step)
	local isAnyDrawn = false;

	for _, icon in ipairs(self.loadoutIcons) do
		local isCarried = false;

		for _, group in ipairs(icon.groups or {}) do
			isCarried = isCarried or actor:HasObjectInGroup(group);
		end

		for _, name in ipairs(icon.names or {}) do
			isCarried = isCarried or actor:HasObject(name);
		end

		if isCarried then
			PrimitiveMan:DrawBitmapPrimitive(Activity.PLAYER_NONE, pos, icon.path, 0, false, false);
			pos = pos + step;
			isAnyDrawn = true;
		end
	end

	return isAnyDrawn;
end

function UnitDisplay:DrawOverhead(actor, screen, name, namePos, badgePos)
	PrimitiveMan:DrawTextPrimitive(screen, namePos, name, false, 1);

	if badgePos then
		self.activity.drawing.drawBadge(screen, badgePos, actor:GetNumberValue("VW_Veterancy"), actor:GetNumberValue("VW_Prestige"));
	end
end

--Whoever controls a unit sees its name and badge in the corner of their screen, and how far it is to its next rank.
function UnitDisplay:DrawInCorner(actor, screen, name, hasBadge)
	local units = self.activity.units;
	local drawing = self.activity.drawing;
	local corner = CameraMan:GetOffset(screen);

	PrimitiveMan:DrawTextPrimitive(screen, corner + Vector(27, units.isBrain(actor) and 35 or 24), name, false, 0);

	if hasBadge then
		local veterancy = actor:GetNumberValue("VW_Veterancy");
		local prestige = actor:GetNumberValue("VW_Prestige");
		local reached = units.veterancyThresholds[veterancy] or 0;
		local needed = units.veterancyThresholds[veterancy + 1];
		local progress = needed and (actor:GetNumberValue("VW_XP") - reached) / (needed - reached) or 1;

		PrimitiveMan:DrawTextPrimitive(screen, corner + Vector(83, 12), prestige > 0 and "+" .. prestige or "", false, 0);
		drawing.drawBadge(screen, corner + Vector(19, 20), veterancy, prestige);
		drawing.drawProgressBar(screen, corner.X + 27, corner.Y + 16, corner.X + 78, corner.Y + 23, progress, { 118, 71, 80 });
	end
end

return UnitDisplay;
