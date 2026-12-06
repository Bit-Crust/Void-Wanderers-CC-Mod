local VesselHandler = {};
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VesselHandler:Initialize(activity)
	self.activity = activity;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VesselHandler:GiveFocusToBridge()
	local activity = self.activity;
	local bridgeEmpty = true;
	local playerCandidate = Activity.PLAYER_NONE;

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local actor = activity:GetControlledActor(player);

		if actor and MovableMan:IsActor(actor) then
			if actor.PresetName ~= "Ship Control Panel" and playerCandidate == Activity.PLAYER_NONE then
				playerCandidate = player;
			end

			if actor.PresetName == "Ship Control Panel" then
				bridgeEmpty = false;
			end
		end
	end

	local shipPanel = activity.panels.ship;
	local shipPanelActor = shipPanel.actor and shipPanel.actor:actor();

	if playerCandidate ~= Activity.PLAYER_NONE and bridgeEmpty and shipPanelActor then
		activity:SwitchToActor(shipPanelActor, playerCandidate, activity.constants.PlayerTeam);
	end

	shipPanel.mode = shipPanel.modes.REPORT;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
function VesselHandler:SendTransmission(message, options)
	local vesselData = self.activity.vesselData;
	vesselData["dialog"] = { message=message, options=options };
	vesselData["dialogDefaultTimer"]:Reset();
	vesselData["dialogOptionSelected"] = 1;
	vesselData["dialogOptionChosen"] = 0;
end
-----------------------------------------------------------------------
--
-----------------------------------------------------------------------
return VesselHandler;
