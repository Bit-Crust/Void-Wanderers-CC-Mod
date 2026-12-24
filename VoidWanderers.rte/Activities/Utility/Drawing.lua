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
Drawing.emptyBlend = { 000, 000, 000, 000 };
-- There is no additive blend mode; Screen is the nearest. In indexed color only the alpha amount weighs a blend, and 0 is full strength.
Drawing.menuBlendMode = DrawBlendMode.Screen;
Drawing.menuBlendAmount = 0;

--By veterancy, from green to seasoned. The palette has no violet, so the hues go by way of yellow.
Drawing.badgeBaseColor = {
	[0] = {19,66,13},
	{32,50,6},
	{72,40,8},
	{72,40,8},
	{56,8,8},
	{49,6,6}
};

Drawing.badgeRaisedColor = {
	[0] = {69,166,49},
	{175,208,73},
	{249,243,56},
	{237,155,25},
	{237,90,14},
	{234,21,7}
};

Drawing.badgeEmbossColor = {
	[0] = {36,130,17},
	{88,130,30},
	{198,133,64},
	{170,24,8},
	{124,22,7},
	{124,22,7}
};

for _, part in pairs{ Drawing.badgeBaseColor, Drawing.badgeRaisedColor, Drawing.badgeEmbossColor } do
	for _, palette in pairs(part) do
		for channel = 1, #palette do
			palette[channel] = (1 - palette[channel] / 255) * 100;
		end
	end
end

Drawing.badgeShadePath = {};
Drawing.badgeBasePath = {};
Drawing.badgeRaisedPath = {};
Drawing.badgeEmbossedPath = {};

for i = 0, 5 do
	Drawing.badgeShadePath[i] = "VoidWanderers.rte/GUIs/PieSlices/Prestige/BadgeShade00" .. i .. ".png";
	Drawing.badgeBasePath[i] = "VoidWanderers.rte/GUIs/PieSlices/Prestige/BadgeBase00" .. i .. ".png";
	Drawing.badgeRaisedPath[i] = "VoidWanderers.rte/GUIs/PieSlices/Prestige/BadgeRaised00" .. i .. ".png";
	Drawing.badgeEmbossedPath[i] = "VoidWanderers.rte/GUIs/PieSlices/Prestige/BadgeHigh00" .. i .. ".png";
end

--For what everyone is to know, drawn over whatever text the screens have. A primitive for no player is drawn on every screen, but
--text for no screen is ignored.
--TODO: For the next release, screen text set or cleared for no screen should be so for every one.
function Drawing.showScreenText(text, centered)
	for screen = 0, Activity.MAXPLAYERCOUNT - 1 do
		FrameMan:ClearScreenText(screen);
		FrameMan:SetScreenText(text, screen, 0, 1000, centered ~= false);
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

function Drawing.drawProgressBar(player, left, top, right, bottom, progress, palette, blendMode, blend)
	player = player or Activity.PLAYER_NONE;
	blendMode = blendMode or DrawBlendMode.NoBlend;
	blend = blend or Drawing.emptyBlend;

	local width = right - left + 1;
	local height = bottom - top - 4;
	local primitives = {};

	local start, stop;
	start, stop = Vector(left + 1, bottom), Vector(right, bottom);
	table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));
	start, stop = Vector(right, top + 1), Vector(right, bottom - 1);
	table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));

	start, stop = Vector(left, top), Vector(right - 1, bottom - 1);
	table.insert(primitives, BoxPrimitive(player, start, stop, palette[1]));

	local n = math.floor(progress * (width / 2 - 2));
	for i = 1, n do
		start, stop = Vector(left + i * 2 - 1, top + 1), Vector(left + i * 2, top + 1);
		table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));
		start, stop = Vector(left + i * 2 - 1, bottom - 2), Vector(left + i * 2, bottom - 2);
		table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));
		start, stop = Vector(left + i * 2 - 1, top + 2), Vector(left + i * 2 - 1, bottom - 3);
		table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));
		start, stop = Vector(left + i * 2, top + 2), Vector(left + i * 2, top + 2);
		table.insert(primitives, LinePrimitive(player, start, stop, palette[2]));
		start, stop = Vector(left + i * 2, bottom - 3), Vector(left + i * 2, bottom - 3);
		table.insert(primitives, LinePrimitive(player, start, stop, palette[2]));
		start, stop = Vector(left + i * 2, top + 3), Vector(left + i * 2, bottom - 4);
		table.insert(primitives, LinePrimitive(player, start, stop, palette[1]));
	end

	start, stop = Vector(left + 1 + n * 2, top + 1), Vector(right - 2, bottom - 2);
	table.insert(primitives, BoxFillPrimitive(player, start, stop, palette[3]));
	PrimitiveMan:DrawPrimitives(DrawBlendMode.NoBlend, 0, 0, 0, 0, primitives);
end

function Drawing.drawBadge(player, pos, veterancy, prestige)
	player = player or Activity.PLAYER_NONE;
	if veterancy then
		local badge = math.min(prestige, #Drawing.badgeShadePath);
		local primitive, pal;

		primitive = BitmapPrimitive(player, pos, Drawing.badgeShadePath[badge], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.NoBlend, 000, 000, 000, 0, { primitive });

		pal = Drawing.badgeBaseColor;
		primitive = BitmapPrimitive(player, pos, Drawing.badgeBasePath[badge], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, pal[veterancy][1], pal[veterancy][2], pal[veterancy][3], 0, { primitive });
		
		pal = Drawing.badgeRaisedColor;
		primitive = BitmapPrimitive(player, pos, Drawing.badgeRaisedPath[badge], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, pal[veterancy][1], pal[veterancy][2], pal[veterancy][3], 0, { primitive });
		
		pal = Drawing.badgeEmbossColor;
		primitive = BitmapPrimitive(player, pos, Drawing.badgeEmbossedPath[badge], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, pal[veterancy][1], pal[veterancy][2], pal[veterancy][3], 0, { primitive });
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
