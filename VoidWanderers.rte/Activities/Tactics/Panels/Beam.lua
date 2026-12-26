local BeamPanel = { presetName = "Beam Control Panel" };

function BeamPanel:Create()
	local vessel = self.activity.vessel;

	self.pos = vessel:systemCenters(self.activity, "Beam Control Panel")[1] or vessel.beamArea:GetCenterPoint();
end

function BeamPanel:DrawIdle(screen)
	self.activity.drawing.drawPanelIcon(screen, self.pos, "VoidWanderers.rte/Actors/ControlPanels/Beam/Icon.png");
end

function BeamPanel:Update()
	if not self.isOn then
		return;
	end

	local activity = self.activity;
	local drawing = activity.drawing;
	local vessel = activity.vessel;
	local pos = self.pos;
	local user = self:User(1);

	self:DrawIdleToOthers(1);

	if user then
		local screen = activity:ScreenOfPlayer(user);
		local survey = vessel:surveyBeam(activity);
		local title = survey.brains == 0 and "DEPLOY [ " .. survey.living .. "/" .. survey.limit .. " ]" or "DEPLOY";

		vessel:highlightBeam(activity, survey);

		drawing.drawMenuBox(screen, pos.X - 70, pos.Y - 24, pos.X + 70, pos.Y + 24, survey.canDeploy and drawing.menuNormalIdle or drawing.menuDangerIdle);
		drawing.drawString(title, pos + Vector(0, -20), 130, 11, nil, nil, 1, nil, nil, screen);
		drawing.drawString(survey.status, pos + Vector(0, 6), 124, 36, nil, nil, 1, 1, nil, screen);

		if survey.canDeploy and activity.firePressState[user] == activity.pressStates.FRESH then
			vessel:beamDown(activity, survey);
		end
	end
end

return BeamPanel;
