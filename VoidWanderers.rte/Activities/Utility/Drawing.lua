local Drawing = {};

Drawing.elementTypes = { BUTTON = 0, LABEL = 1, PLANET = 2, SLIDER = 3, TOGGLE = 4 };
Drawing.pressableTypes = { [Drawing.elementTypes.BUTTON] = true, [Drawing.elementTypes.SLIDER] = true, [Drawing.elementTypes.TOGGLE] = true };
Drawing.elementStates = { IDLE = 0, MOUSE_OVER = 1, PRESSED = 2 };

Drawing.menuNormalIdle = { 228, 50, 191 };
Drawing.menuNormalMouseOver = { 228, 50, 190 };
Drawing.menuNormalPressed = { 228, 224, 190 };
Drawing.menuNormalPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuNormalIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuNormalMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuNormalPressed,
};

Drawing.menuHighlightIdle = { 228, 50, 104 };
Drawing.menuHighlightMouseOver = { 228, 50, 107 };
Drawing.menuHighlightPressed = { 228, 224, 107 };
Drawing.menuHighlightPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuHighlightIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuHighlightMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuHighlightPressed,
};

Drawing.menuDangerIdle = { 228, 50, 240 };
Drawing.menuDangerMouseOver = { 228, 50, 241 };
Drawing.menuDangerPressed = { 228, 224, 241 };
Drawing.menuDangerPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuDangerIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuDangerMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuDangerPressed,
};

Drawing.menuWarningIdle = { 228, 50, 80 };
Drawing.menuWarningMouseOver = { 228, 50, 81 };
Drawing.menuWarningPressed = { 228, 224, 81 };
Drawing.menuWarningPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuWarningIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuWarningMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuWarningPressed,
};

Drawing.menuLegacyIdle = { 228, 50, 170 };
Drawing.menuLegacyMouseOver = { 228, 50, 171 };
Drawing.menuLegacyPressed = { 228, 224, 171 };
Drawing.menuLegacyPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuLegacyIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuLegacyMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuLegacyPressed,
};

--Plates light up under the cursor, and keep the border of a plain one whatever they are filled with.
Drawing.menuPlatePalette = {
	[Drawing.elementStates.IDLE] = { 228, 227, 189 },
	[Drawing.elementStates.MOUSE_OVER] = { 228, 50, 191 },
	[Drawing.elementStates.PRESSED] = { 228, 191, 224 },
};

Drawing.menuPlatePlayerPalette = {
	[Drawing.elementStates.IDLE] = { 228, 227, 192 },
	[Drawing.elementStates.MOUSE_OVER] = { 228, 50, 193 },
	[Drawing.elementStates.PRESSED] = { 228, 191, 192 },
};

Drawing.menuPlateTakenPalette = {
	[Drawing.elementStates.IDLE] = { 228, 227, 6 },
	[Drawing.elementStates.MOUSE_OVER] = { 228, 50, 240 },
	[Drawing.elementStates.PRESSED] = { 228, 191, 6 },
};

Drawing.fontIcons = {
	[242] = "VoidWanderers.rte/GUIs/Glyphs/242.png",
	[243] = "VoidWanderers.rte/GUIs/Glyphs/243.png",
	[244] = "VoidWanderers.rte/GUIs/Glyphs/244.png",
};
Drawing.fontGlows = {
	[244] = "VoidWanderers.rte/GUIs/Glyphs/244G.png",
};
Drawing.defaultPos = Vector(0, 0);
Drawing.widthCaches = { [true] = {}, [false] = {} };

function Drawing.getStringPixelWidth(str, width, smallFont)
	smallFont = smallFont or false;
	width = width or math.huge;

	local fontCache = Drawing.widthCaches[smallFont];
	local totalX = 0;
	local length = #str;
	for i = 1, #str do
		local ch = str:sub(i, i);
		local w = fontCache[ch:byte()];

		if not w then
			if ch ~= "\t" then
				w = FrameMan:CalculateTextWidth(ch, smallFont);
				fontCache[ch:byte()] = w;
			else
				w = 13;
				fontCache[ch:byte()] = w;
			end
		end

		totalX = totalX + w;

		if totalX > width then
			break;
		end
	end

	return totalX;
end

function Drawing.splitStringToFitWidth(str, width, smallFont)
	smallFont = smallFont or false;

	local fontCache = Drawing.widthCaches[smallFont];
	local totalX = 0;
	local string = "";
	local lastIndex = 0;
	local lastWhiteSpace;
	local lastWhiteIndex;
	local lastLine = 1;
	local length = #str;
	local offsets = {};

	for i = 1, length do
		local ch = str:sub(i, i);
		local w = fontCache[ch:byte()];

		if not w then
			if ch ~= "\t" then
				w = FrameMan:CalculateTextWidth(ch, smallFont);
				fontCache[ch:byte()] = w;
			else
				w = 13;
				fontCache[ch:byte()] = w;
			end
		end

		totalX = totalX + w;

		local isNewLine = ch == "\n";
		local isWhiteSpace = isNewLine or ch == "\t" or ch == " ";
		local isLastChar = i == length;
		local isWidthExceeded = totalX > width;

		if isWhiteSpace and not isWidthExceeded then
			lastWhiteIndex = i;
		end

		if (isWhiteSpace or (isWidthExceeded and lastWhiteIndex)) and (isWidthExceeded or isNewLine) or isLastChar then
			if isLastChar and isWidthExceeded and lastWhiteIndex then
				string = string .. str:sub(lastLine, lastWhiteIndex) .. "\n";
				lastLine = lastWhiteIndex + 1;
			end

			local endLine = isLastChar and i or (lastWhiteIndex and lastWhiteIndex or i);
			string = string .. str:sub(lastLine, endLine) .. (not (isLastChar or isNewLine) and "\n" or "");
			lastLine = lastWhiteIndex and (lastWhiteIndex + 1) or (i + 1);
			lastWhiteIndex = nil;
			totalX = FrameMan:CalculateTextWidth(str:sub(endLine + 1, i), smallFont);
		end
	end

	return string;
end

function Drawing.drawString(str, pos, width, height, smallFont, lineOffset, halignment, valignment, rotation, player)
	str = str or (error("You forgot the valid string!!!", 2));
	pos = pos or Drawing.defaultPos;
	width = width or math.huge;
	height = height or math.huge;
	smallFont = smallFont or false;
	lineOffset = lineOffset or (smallFont and 9 or 11);
	halignment = halignment or 0;
	valignment = valignment or 0;
	rotation = rotation or 0;
	player = player or Activity.PLAYER_NONE;

	local fontCache = Drawing.widthCaches[smallFont];
	local totalX = 0;
	local totalY = 0;
	local lineString = "";
	local lastIndex = 0;
	local length = #str;
	local offsets = {};
	local lines = {};
	local lineWidths = {};
	local icons = {};
	local iconOffsets = {};
	local iconFromLine = {};

	-- Convert string to byte array upfront to avoid str:sub(i,i) JIT bug
	local bytes = {};
	for charIndex = 1, length do
		bytes[charIndex] = str:byte(charIndex);
	end

	for i = 1, length do
		local byte = bytes[i];
		local ch = string.char(byte);
		local w = fontCache[byte];

		if not w then
			if byte >= 242 and byte < 255 then
				w = 8;
				table.insert(icons, byte);
				table.insert(iconOffsets, Vector(totalX + 4, totalY + 7));
				table.insert(iconFromLine, #lines + 1);
				ch = "   ";
			elseif ch == "\t" then
				w = 15;
				ch = "     ";
				fontCache[ch:byte()] = w;
			else
				w = FrameMan:CalculateTextWidth(ch, smallFont);
				fontCache[byte] = w;
			end
		end

		local newLine = ch == "\n";
		local drawFlag = newLine or totalX + w > width;

		if not drawFlag then
			lineString = lineString .. ch;
			lastIndex = i;
			totalX = totalX + w;
		end

		if i == length or drawFlag then
			table.insert(offsets, Vector(0, totalY));
			table.insert(lines, lineString);
			table.insert(lineWidths, totalX);

			if i ~= length and totalY + lineOffset * 2 <= height then
				totalY = totalY + lineOffset;

				if not newLine then
					totalX = w;
					lineString = ch;
				else
					totalX = 0;
					lineString = "";
				end
			else
				break;
			end
		end
	end

	-- Offset has to be adjusted by both the number of lines and a constant 4
	local alignmentOffset = Vector(0, - (lineOffset * #lines + (smallFont and -4 or 4)) * valignment / 2);

	-- TODO: For the next release, blended text primitives should skip the mask color of the bitmap they are drawn through; until then text, and iconography alongside it, can only be drawn flatly.
	for i, line in pairs(lines) do
		local offset = offsets[i] + alignmentOffset;
		PrimitiveMan:DrawTextPrimitive(player, (pos + offset:RadRotate(rotation)).Rounded, line, smallFont, halignment, rotation);
	end

	for i, icon in pairs(icons) do
		local offset = Vector(iconOffsets[i].X - lineWidths[iconFromLine[i]] * halignment / 2, iconOffsets[i].Y) + alignmentOffset;
		local path = Drawing.fontIcons[icon] or Drawing.fontGlows[icon];
		if path then
			PrimitiveMan:DrawBitmapPrimitive(player, (pos + offset:RadRotate(rotation)).Rounded, path, rotation, false, false);
		end
	end

	return Vector(0, totalY + lineOffset), str:sub(lastIndex + 1, -1);
end
-- There is no additive blend mode; Screen is the nearest. In indexed color only the alpha amount weighs a blend, and 0 is full strength.
Drawing.menuBlendMode = DrawBlendMode.Screen;
Drawing.menuBlendAmount = 0;

--A badge's color is its prestige, its shape its veterancy; an experience bar of the same prestige takes its light, middle and dark.
Drawing.prestigePalettes = {
	[0] = { 118, 71, 25 },
	{ 13, 12, 242 },
	{ 149, 121, 139 },
	{ 197, 210, 225 },
	{ 53, 183, 1 },
	{ 5, 210, 201 },
	{ 53, 243, 239 },
	{ 86, 12, 242 }
};

--For what everyone is to know, drawn over whatever text the screens have. A primitive for no player is drawn on every screen, but
--text for no screen is ignored.
--TODO: For the next release, screen text set or cleared for no screen should be so for every one.
function Drawing.showScreenText(text, centered)
	for screen = 0, Activity.MAXPLAYERCOUNT - 1 do
		FrameMan:ClearScreenText(screen);
		FrameMan:SetScreenText(text, screen, 0, 1000, centered ~= false);
	end
end

Drawing.floatingTextRise = 20;

--The wider the text, the longer it stays and the slower it rises.
function Drawing.showFloatingText(activity, text, pos)
	local timer = Timer();
	timer:SetSimTimeLimitS(math.sqrt(FrameMan:CalculateTextWidth(text, false)) / 2);

	--A vector sent from another Lua state is still that state's, to be collected at any time, so it is copied to be kept.
	pos = Vector(pos.X, pos.Y);
	SceneMan:WrapPosition(pos);

	table.insert(activity.floatingTexts, { text = text, pos = pos, timer = timer });
end

--TODO: For the next release, Lua should be able to draw a glow, which would go behind these. PostProcessMan:RegisterPostEffect is
--bound but takes a bitmap, which Lua has no way to get; it should take a file path, as DrawBitmapPrimitive does.
function Drawing.drawFloatingTexts(activity)
	for i = #activity.floatingTexts, 1, -1 do
		local floatingText = activity.floatingTexts[i];

		if floatingText.timer:IsPastSimTimeLimit() then
			table.remove(activity.floatingTexts, i);
		else
			local rise = Vector(0, Drawing.floatingTextRise * floatingText.timer.SimTimeLimitProgress);
			PrimitiveMan:DrawTextPrimitive(Activity.PLAYER_NONE, floatingText.pos - rise, floatingText.text, false, 1);
		end
	end
end

function Drawing.highlightObject(object)
	local radius = IsActor(object) and object.IndividualRadius or object.Radius;
	local part = CreateMOSParticle("Tiny Blue Glow", "VoidWanderers.rte");
	part.Pos = object.Pos + Vector(radius * RangeRand(0, 1.25), 0):RadRotate(RangeRand(-math.pi, math.pi));
	MovableMan:AddParticle(part);

	if IsActor(object) and math.floor(object.Age / TimerMan.DeltaTimeMS) % 60 == 0 then
		object:FlashWhite(50);
	end
end

--Only Transparency weighs the color channels apart. The red is the sprite's own, and the green and blue mostly what is behind it.
function Drawing.drawReplaced(player, pos, object)
	PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, 0, 80, 80, 0, { BitmapPrimitive(player, pos, ToMOSprite(object), 0, 0, false, false) });
end

function Drawing.drawMenuBox(player, x1, y1, x2, y2, palette)
	player = player or Activity.PLAYER_NONE;
	palette = palette or Drawing.menuNormalIdle;

	local outter = BoxPrimitive(player, Vector(x1, y1), Vector(x2, y2), palette[1]);
	local inner = BoxPrimitive(player, Vector(x1 + 1, y1 + 1), Vector(x2 - 1, y2 - 1), palette[2]);
	local panel = BoxFillPrimitive(player, Vector(x1 + 2, y1 + 2), Vector(x2 - 2, y2 - 2), palette[3]);
	PrimitiveMan:DrawPrimitives(Drawing.menuBlendMode, Drawing.menuBlendAmount, { outter, inner, panel });
end

function Drawing.drawPanelIcon(player, pos, path, radius)
	radius = radius or 24;
	Drawing.drawMenuBox(player, pos.X - radius, pos.Y - radius, pos.X + radius, pos.Y + radius);
	PrimitiveMan:DrawBitmapPrimitive(player, pos, path, 0, false, false);
end

function Drawing.drawBadge(player, pos, veterancy, prestige)
	local path = "VoidWanderers.rte/GUIs/PieSlices/Prestige/Prestige" .. math.min(prestige, #Drawing.prestigePalettes) .. "Veterancy" .. veterancy .. ".png";
	PrimitiveMan:DrawBitmapPrimitive(player or Activity.PLAYER_NONE, pos, path, 0, false, false);
end

--Fills evenly up to the last threshold, with a notch where each of the others is reached.
function Drawing.drawExperienceBar(player, topLeft, bottomRight, experience, thresholds, prestige)
	local light, middle, dark = unpack(Drawing.prestigePalettes[math.min(prestige, #Drawing.prestigePalettes)]);
	local start = topLeft + Vector(1, 1);
	local stop = bottomRight - Vector(1, 1);
	local width = stop.X - start.X + 1;
	local mostExperience = thresholds[#thresholds];
	local filled = math.floor(width * math.min(experience / mostExperience, 1));

	PrimitiveMan:DrawBoxFillPrimitive(player, start, bottomRight + Vector(1, 1), dark);
	PrimitiveMan:DrawBoxFillPrimitive(player, topLeft, bottomRight, middle);
	PrimitiveMan:DrawBoxFillPrimitive(player, start, stop, dark);

	if filled > 0 then
		PrimitiveMan:DrawBoxFillPrimitive(player, start, Vector(start.X + filled - 1, stop.Y), light);
	end

	for i = 1, #thresholds - 1 do
		local notch = start.X + math.floor(width * thresholds[i] / mostExperience);
		PrimitiveMan:DrawLinePrimitive(player, Vector(notch, start.Y), Vector(notch, stop.Y), middle);
	end
end

function Drawing.drawLabel(el, player)
	player = player or Activity.PLAYER_NONE;

	local w = el.Width;
	local h = el.Height;

	if el.Visible == false then
		return;
	end

	if el.Backdrop then
		local x = el.Pos.X;
		local y = el.Pos.Y;
		local palettes = el.Palettes or Drawing.menuNormalPalette;
		local state = el.State or Drawing.elementStates.IDLE;
		Drawing.drawMenuBox(player, x - w / 2, y - h / 2, x + w / 2 - 1, y + h / 2 - 1, palettes[state]);
		w = w - 6;
		h = h - 6;
	end

	if el.Text then
		Drawing.drawString(Drawing.splitStringToFitWidth(el.Text, w, el.SmallFont), el.Pos - Vector(0, 1), w, h, el.SmallFont, nil, el.Centered and 1 or 0, el.Centered and 1 or 0, nil, player);
	end
end

Drawing.sliderMargin = 5;

function Drawing.drawSlider(el, player)
	player = player or Activity.PLAYER_NONE;

	local left = el.Pos.X - el.Width / 2;
	local top = el.Pos.Y - el.Height / 2;
	local right = left + el.Width - 1;
	local bottom = top + el.Height - 1;
	local palette = (el.Palettes or Drawing.menuNormalPalette)[el.State or Drawing.elementStates.IDLE];
	local progress = (el.Value - el.Minimum) / (el.Maximum - el.Minimum);
	local levelName;

	for _, level in ipairs(el.Levels) do
		levelName = level.name;

		if el.Value <= level.maximum then
			break;
		end
	end

	Drawing.drawMenuBox(player, left, top, right, bottom, palette);
	Drawing.drawString(el.Text .. "\n" .. levelName .. " " .. el.Value, Vector(el.Pos.X, top + 2), nil, nil, true, nil, 1, 0, nil, player);

	local trackLeft = left + Drawing.sliderMargin;
	local trackRight = right - Drawing.sliderMargin;
	PrimitiveMan:DrawBoxPrimitive(player, Vector(trackLeft, bottom - 8), Vector(trackRight, bottom - 4), palette[2]);
	PrimitiveMan:DrawBoxFillPrimitive(player, Vector(trackLeft, bottom - 8), Vector(trackLeft + (trackRight - trackLeft) * progress, bottom - 4), palette[2]);
end

function Drawing.drawToggle(el, player)
	player = player or Activity.PLAYER_NONE;

	local x = el.Pos.X;
	local y = el.Pos.Y;
	local w = el.Width;
	local h = el.Height;
	local palettes = el.Value and Drawing.menuHighlightPalette or Drawing.menuNormalPalette;
	local text = el.Text .. (el.Value and ": ON" or ": OFF");

	Drawing.drawMenuBox(player, x - w / 2, y - h / 2, x + w / 2 - 1, y + h / 2 - 1, palettes[el.State or Drawing.elementStates.IDLE]);
	Drawing.drawString(Drawing.splitStringToFitWidth(text, w - 6), el.Pos - Vector(0, 1), w - 6, h - 6, nil, nil, 1, 1, nil, player);
end

function Drawing.drawButton(el, player)
	player = player or Activity.PLAYER_NONE;

	if el.Visible == false then
		return;
	end

	local x = el.Pos.X;
	local y = el.Pos.Y;
	local w = el.Width;
	local h = el.Height;
	local palettes = el.Palettes or Drawing.menuNormalPalette;
	local state = el.State or Drawing.elementStates.IDLE;

	if el.Backdrop ~= false then
		Drawing.drawMenuBox(player, x - w / 2, y - h / 2, x + w / 2 - 1, y + h / 2 - 1, palettes[state]);
	else
		local x1, y1, x2, y2 = x - w / 2, y - h / 2, x + w / 2 - 1, y + h / 2 - 1;
		local palette = palettes[state];
		PrimitiveMan:DrawPrimitives(Drawing.menuBlendMode, Drawing.menuBlendAmount, {
			BoxPrimitive(player, Vector(x1, y1), Vector(x2, y2), palette[1]),
			BoxPrimitive(player, Vector(x1 + 1, y1 + 1), Vector(x2 - 1, y2 - 1), palette[2]),
			BoxFillPrimitive(player, Vector(x1 + 2, y1 + 2), Vector(x2 - 2, y1 + 11), palette[3]),
			BoxFillPrimitive(player, Vector(x1 + 2, y1 + 11), Vector(x1 + 11, y2 - 11), palette[3]),
			BoxFillPrimitive(player, Vector(x2 - 11, y1 + 11), Vector(x2 - 2, y2 - 11), palette[3]),
			BoxFillPrimitive(player, Vector(x1 + 2, y2 - 11), Vector(x2 - 2, y2 - 2), palette[3]),
		});
	end

	if el.Text then
		Drawing.drawString(Drawing.splitStringToFitWidth(el.Text, el.Width - 6), el.Pos - Vector(0, 1), el.Width - 6, el.Height - 6, nil, nil, 1, 1, nil, player);
	end
end

return Drawing;
