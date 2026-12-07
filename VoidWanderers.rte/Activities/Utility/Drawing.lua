local Drawing = {};

Drawing.elementTypes = { BUTTON = 0, LABEL = 1, PLANET = 2 };
Drawing.elementStates = { IDLE = 0, MOUSE_OVER = 1, PRESSED = 2 };

Drawing.menuNormalIdle = { 228, 50, 191 };
Drawing.menuNormalMouseOver = { 228, 50, 190 };
Drawing.menuNormalPressed = { 228, 224, 190 };
Drawing.menuNormalPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuNormalIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuNormalMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuNormalPressed,
};

Drawing.menuSelectIdle = { 228, 50, 192 };
Drawing.menuSelectMouseOver = { 228, 50, 191 };
Drawing.menuSelectPressed = { 228, 224, 191 };
Drawing.menuSelectPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuSelectIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuSelectMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuSelectPressed,
};

Drawing.menuDeniedIdle = { 228, 50, 240 };
Drawing.menuDeniedMouseOver = { 228, 50, 241 };
Drawing.menuDeniedPressed = { 228, 224, 241 };
Drawing.menuDeniedPalette = {
	[Drawing.elementStates.IDLE] = Drawing.menuDeniedIdle,
	[Drawing.elementStates.MOUSE_OVER] = Drawing.menuDeniedMouseOver,
	[Drawing.elementStates.PRESSED] = Drawing.menuDeniedPressed,
};

Drawing.fontIcons = {
	[242] = "Mods/VoidWanderers.rte/GUIs/Letters/242.png",
	[243] = "Mods/VoidWanderers.rte/GUIs/Letters/243.png",
	[244] = "Mods/VoidWanderers.rte/GUIs/Letters/244.png",
};
Drawing.fontGlows = {
	[244] = "Mods/VoidWanderers.rte/GUIs/Letters/244G.png",
};
-----------------------------------------------------------------------
-- String processing
-----------------------------------------------------------------------
Drawing.defaultPos = Vector(0, 0);
Drawing.widthCaches = { [true] = {}, [false] = {} };

-----------------------------------------------------------------------
-- Return size of string in pixels
-----------------------------------------------------------------------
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
-----------------------------------------------------------------------
-- Split a string for display
-----------------------------------------------------------------------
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
			local endLine = isLastChar and i or (lastWhiteIndex and lastWhiteIndex or i);
			string = string .. str:sub(lastLine, endLine) .. (not (isLastChar or isNewLine) and "\n" or "");
			lastLine = lastWhiteIndex and (lastWhiteIndex + 1) or (i + 1);
			lastWhiteIndex = nil;
			totalX = FrameMan:CalculateTextWidth(str:sub(endLine + 1, i), smallFont);
		end
	end

	return string;
end
-----------------------------------------------------------------------
-- Draw string on screen at speicified pos not wider that width and not higher than height
-----------------------------------------------------------------------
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
		-- Get character from byte array instead of using str:sub(i,i)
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

	for i, line in pairs(lines) do
		local offset = offsets[i] + alignmentOffset;
			-- + Vector(0, lineOffset * (1 - math.cos(rotation)) / 2);
		PrimitiveMan:DrawTextPrimitive(player, (pos + offset:RadRotate(rotation)).Rounded, line, smallFont, halignment, rotation);
	end

	for i, icon in pairs(icons) do
		local offset = Vector(iconOffsets[i].X - lineWidths[iconFromLine[i]] * halignment / 2, iconOffsets[i].Y) + alignmentOffset;
		if Drawing.fontIcons[icon] then
			PrimitiveMan:DrawBitmapPrimitive(player, (pos + offset:RadRotate(rotation)).Rounded, Drawing.fontIcons[icon], rotation, false, false);
		elseif Drawing.fontGlows[icon] then
			PrimitiveMan:DrawBitmapPrimitive(player, (pos + offset:RadRotate(rotation)).Rounded, Drawing.fontGlows[icon], rotation, false, false);
		end
	end

	return Vector(0, totalY + lineOffset), str:sub(lastIndex + 1, -1);
end
-----------------------------------------------------------------------
-- Menu drawing functions
-----------------------------------------------------------------------
Drawing.emptyBlend = { 000, 000, 000, 000 };

Drawing.rankBaseColor = {
	{72,40,8},
	{56,8,8},
	{24,44,8},
	{8,8,40},
	{56,40,56},
	{8,24,40},
	{80,20,40},
	{56,8,8}
};

Drawing.rankRaisedColor = {
	{250,234,121},
	{230,24,8},
	{121,178,68},
	{125,190,246},
	{218,218,226},
	{76,238,255},
	{218,218,226},
	{234,153,28}
};

Drawing.rankEmbossColor = {
	{198,133,64},
	{170,24,8},
	{109,121,20},
	{52,113,198},
	{165,170,170},
	{52,113,198},
	{170,93,101},
	{170,24,8}
};

for _, part in pairs{ Drawing.rankBaseColor, Drawing.rankRaisedColor, Drawing.rankEmbossColor } do
	for _, palette in pairs(part) do
		for channel = 1, #palette do
			palette[channel] = (1 - palette[channel] / 255) * 100;
		end
	end
end

Drawing.rankShadePath = {};
Drawing.rankBasePath = {};
Drawing.rankRaisedPath = {};
Drawing.rankEmbossedPath = {};

for i = 0, 5 do
	Drawing.rankShadePath[i] = "Mods/VoidWanderers.rte/GUIs/PieSlices/Prestige/RankShade00" .. i .. ".png";
	Drawing.rankBasePath[i] = "Mods/VoidWanderers.rte/GUIs/PieSlices/Prestige/RankBase00" .. i .. ".png";
	Drawing.rankRaisedPath[i] = "Mods/VoidWanderers.rte/GUIs/PieSlices/Prestige/RankRaised00" .. i .. ".png";
	Drawing.rankEmbossedPath[i] = "Mods/VoidWanderers.rte/GUIs/PieSlices/Prestige/RankHigh00" .. i .. ".png";
end
-----------------------------------------------------------------------
-- Draw boxes for menus
-----------------------------------------------------------------------
function Drawing.drawMenuBox(player, x1, y1, x2, y2, palette, blendMode, blend)
	player = player or Activity.PLAYER_NONE;
	palette = palette or Drawing.menuNormalIdle;
	blendMode = blendMode or DrawBlendMode.NoBlend;
	blend = blend or Drawing.emptyBlend;

	local outter = BoxPrimitive(player, Vector(x1, y1), Vector(x2, y2), palette[1]);
	local inner = BoxPrimitive(player, Vector(x1 + 1, y1 + 1), Vector(x2 - 1, y2 - 1), palette[2]);
	local panel = BoxFillPrimitive(player, Vector(x1 + 2, y1 + 2), Vector(x2 - 2, y2 - 2), palette[3]);
	PrimitiveMan:DrawPrimitives(blendMode, blend[1], blend[2], blend[3], blend[4], { outter, inner, panel });
end
-----------------------------------------------------------------------
-- Draw questionable frames for menus
-----------------------------------------------------------------------
function Drawing.drawMenuFrame(player, x1, y1, x2, y2, palette, blendMode, blend)
	player = player or Activity.PLAYER_NONE;
	palette = palette or Drawing.menuNormalIdle;
	blendMode = blendMode or DrawBlendMode.NoBlend;
	blend = blend or Drawing.emptyBlend;

	PrimitiveMan:DrawPrimitives(blendMode, blend[1], blend[2], blend[3], blend[4], {
		BoxPrimitive(player, Vector(x1, y1), Vector(x2, y2), palette[1]),
		BoxPrimitive(player, Vector(x1 + 1, y1 + 1), Vector(x2 - 1, y2 - 1), palette[2]),
		BoxFillPrimitive(player, Vector(x1 + 2, y1 + 2), Vector(x2 - 2, y1 + 11), palette[3]),
		BoxFillPrimitive(player, Vector(x1 + 2, y1 + 11), Vector(x1 + 11, y2 - 11), palette[3]),
		BoxFillPrimitive(player, Vector(x2 - 11, y1 + 11), Vector(x2 - 2, y2 - 11), palette[3]),
		BoxFillPrimitive(player, Vector(x1 + 2, y2 - 11), Vector(x2 - 2, y2 - 2), palette[3]),
	});
end
-----------------------------------------------------------------------
-- Draw progress bars for menus
-----------------------------------------------------------------------
function Drawing.drawProgressBar(player, left, top, right, bottom, progress, palette, blendMode, blend)
	player = player or Activity.PLAYER_NONE;
	blendMode = blendMode or DrawBlendMode.NoBlend;
	blend = blend or Drawing.emptyBlend;

	local width = right - left + 1;
	local height = bottom - top - 4;
	local primitives = {};

	-- Shade
	local start, stop;
	start, stop = Vector(left + 1, bottom), Vector(right, bottom);
	table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));
	start, stop = Vector(right, top + 1), Vector(right, bottom - 1);
	table.insert(primitives, LinePrimitive(player, start, stop, palette[3]));

	-- Box
	start, stop = Vector(left, top), Vector(right - 1, bottom - 1);
	table.insert(primitives, BoxPrimitive(player, start, stop, palette[1]));

	-- Segments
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

	-- Remainder
	start, stop = Vector(left + 1 + n * 2, top + 1), Vector(right - 2, bottom - 2);
	table.insert(primitives, BoxFillPrimitive(player, start, stop, palette[3]));
	PrimitiveMan:DrawPrimitives(DrawBlendMode.NoBlend, 0, 0, 0, 0, primitives);
end
-----------------------------------------------------------------------
-- Draw rank icons
-----------------------------------------------------------------------
function Drawing.drawRankIcon(player, pos, rank, prestige)
	player = player or Activity.PLAYER_NONE;
	if rank then
		local p = math.min(prestige + 1, 8);
		local primitive, pal;

		primitive = BitmapPrimitive(player, pos, Drawing.rankShadePath[rank], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.NoBlend, 000, 000, 000, 0, { primitive });

		pal = Drawing.rankBaseColor;
		primitive = BitmapPrimitive(player, pos, Drawing.rankBasePath[rank], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, pal[p][1], pal[p][2], pal[p][3], 0, { primitive });
		
		pal = Drawing.rankRaisedColor;
		primitive = BitmapPrimitive(player, pos, Drawing.rankRaisedPath[rank], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, pal[p][1], pal[p][2], pal[p][3], 0, { primitive });
		
		pal = Drawing.rankEmbossColor;
		primitive = BitmapPrimitive(player, pos, Drawing.rankEmbossedPath[rank], 0, false, false);
		PrimitiveMan:DrawPrimitives(DrawBlendMode.Transparency, pal[p][1], pal[p][2], pal[p][3], 0, { primitive });
	end
end
-----------------------------------------------------------------------
-- Draw label element
-----------------------------------------------------------------------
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
		Drawing.drawString(el.Text, el.Pos - Vector(0, 1), w, h, el.SmallFont, nil, el.Centered and 1 or 0, el.Centered and 1 or 0, nil, player);
	end
end
-----------------------------------------------------------------------
-- Draw button element
-----------------------------------------------------------------------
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
		Drawing.drawMenuFrame(player, x - w / 2, y - h / 2, x + w / 2 - 1, y + h / 2 - 1, palettes[state]);
	end

	if el.Text then
		Drawing.drawString(el.Text, el.Pos - Vector(0, 1), el.Width - 6, el.Height - 6, nil, nil, 1, 1, nil, player);
	end
end

return Drawing;
