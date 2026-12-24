local Landing = {jump = 0, viewAll = 7, maxFavorites = 6}
local highlightWidth = 6
local panelBorder = 3
local viewBoxSize = 52

function Landing.build(count, ids, favorites, lastPlayed)
    local tiles = {}
    local used = {}
    local firstOther
    for i = 0, count - 1 do
        if ids[i] == lastPlayed then
            tiles[Landing.jump] = i
            break
        end
        if not firstOther and not favorites[i] then
            firstOther = i
        end
    end
    if not tiles[Landing.jump] and count > 0 then
        tiles[Landing.jump] = firstOther or 0
    end
    if tiles[Landing.jump] then
        used[ids[tiles[Landing.jump]]] = true
    end

    local slot = 1
    for i = 0, count - 1 do
        if slot > Landing.maxFavorites then break end
        if favorites[i] and not used[ids[i]] then
            tiles[slot] = i
            used[ids[i]] = true
            slot = slot + 1
        end
    end

    -- Fill the bottom row right to left, then the top row right to left.
    local filler = Landing.maxFavorites
    for i = 0, count - 1 do
        if filler < slot then break end
        if not used[ids[i]] then
            tiles[filler] = i
            used[ids[i]] = true
            filler = filler - 1
        end
    end
    return tiles
end

function Landing.move(tiles, selected, down, row)
    local column = (selected - 1) % 3 + 1
    if selected == Landing.jump then
        column = 0
    elseif selected == Landing.viewAll then
        column = 4
    else
        row = (selected - 1) // 3
    end
    row = row or 0
    local function at(col, r)
        if col == 4 then return Landing.viewAll end
        local slot = col == 0 and Landing.jump or col + r * 3
        if tiles[slot] then return slot end
    end

    if down.BUTTON_RIGHT or down.BUTTON_LEFT then
        local step = down.BUTTON_RIGHT and 1 or -1
        for col = column + step, step == 1 and 4 or 0, step do
            local slot = at(col, row)
            if slot then
                if (column == 0 or column == 4) and (col == 0 or col == 4) then
                    for otherCol = column + step, col - step, step do
                        local otherSlot = at(otherCol, 1 - row)
                        if otherSlot then return otherSlot, 1 - row end
                    end
                end
                return slot, row
            end
        end
    elseif column > 0 and column < 4 and ((down.BUTTON_DOWN and row == 0) or (down.BUTTON_UP and row == 1)) then
        local targetRow = 1 - row
        for distance = 0, 2 do
            local slot = (column + distance <= 3 and at(column + distance, targetRow))
                or (column - distance >= 1 and at(column - distance, targetRow))
            if slot then return slot, targetRow end
        end
    end
    return selected, row
end

local function rect(x, y, w, h, color)
    Gfx.drawRectangle(x, y, w, h, color)
end

function Landing.layout(width, height, margin)
    local gap, top, heading = 12, 4, 36
    local panelHeight = height - 56
    local coverSpace = panelHeight - heading - gap
    local leftWidth = (width - 2 * margin - gap) * 3 // 10
    local rightX = leftWidth + margin + gap
    local rightWidth = width - rightX - margin
    local heroUnit = math.min((leftWidth - 2 * gap) // 2, coverSpace // 3)
    local coverWidthBudget = rightWidth - 72 - 5 * gap
    local tileUnit = math.min(coverWidthBudget // 6, (coverSpace - gap) // 6)
    local tileW = tileUnit * 2
    local tileY = top + heading + (coverSpace - tileUnit * 6 - gap) // 2
    local gridHeight = tileUnit * 6 + gap

    local contentLeft = rightX + panelBorder
    local space = rightWidth - 2 * panelBorder - 3 * tileW - viewBoxSize
    local function afterGaps(count)
        -- Round cumulative spacing so the five gaps differ by at most one pixel.
        return (count * space + 2) // 5
    end
    local tileXs = {}
    for column = 1, 3 do
        tileXs[column] = contentLeft + (column - 1) * tileW + afterGaps(column)
    end
    return {
        leftX = margin, leftWidth = leftWidth, rightX = rightX, rightWidth = rightWidth,
        top = top, panelHeight = panelHeight,
        heroX = margin + (leftWidth - heroUnit * 2) // 2,
        heroY = top + heading + (coverSpace - heroUnit * 3) // 2,
        heroW = heroUnit * 2, heroH = heroUnit * 3,
        tileXs = tileXs,
        tileY = tileY,
        tileW = tileW, tileH = tileUnit * 3, gap = gap,
        viewCenterX = contentLeft + 3 * tileW + afterGaps(4) + viewBoxSize // 2,
        viewCenterY = tileY + gridHeight // 2 - 4,
    }
end

local function drawViewAll(p, font, focused, accent)
    local cx, cy = p.viewCenterX, p.viewCenterY
    if focused then
        local border, size = 7, viewBoxSize
        local x, y = cx - size // 2, cy - size // 2
        rect(x, y, size, border, accent)
        rect(x, y + size - border, size, border, accent)
        rect(x, y + border, border, size - 2 * border, accent)
        rect(x + size - border, y + border, border, size - 2 * border, accent)
    end

    for row = -1, 1 do
        for col = -1, 1 do
            rect(cx + col * 8 - 3, cy + row * 8 - 3, 6, 6, accent)
        end
    end
    local label = "View all"
    Gfx.print(font, cx - Gfx.getTextWidth(font, label) // 2, cy + 43, label)
end

function Landing.draw(p, font, smallFont, tiles, favorites, selected, onFocus, scanning)
    local panel = Gfx.RGBA8(0x04, 0x24, 0x30, 0xe8)
    local edge = Gfx.RGBA8(0x1a, 0x80, 0x8c, 0xff)
    local tile = Gfx.RGBA8(0x26, 0x43, 0x54, 0xff)
    local accent = Gfx.RGBA8(0x25, 0xcb, 0xf9, 0xff)
    local purple = Gfx.RGBA8(0x78, 0x51, 0xa9, 0xff)

    local function panelAt(x, w, text, textX)
        rect(x, p.top, w, p.panelHeight, edge)
        rect(x + panelBorder, p.top + panelBorder, w - 2 * panelBorder, p.panelHeight - 2 * panelBorder, panel)
        Gfx.print(font, textX, p.top + 18, text)
    end
    local function drawTile(slot, x, y, w, h)
        local index = tiles[slot]
        if onFocus and slot == selected then
            local isFavorite = favorites and favorites[index]
            local border = isFavorite and highlightWidth or 3
            rect(x - border, y - border, w + 2 * border, h + 2 * border, isFavorite and purple or accent)
        end
        if index then
            rect(x, y, w, h, tile)
            GamesView.drawGameCover(x, y, index, w, h)
        else
            rect(x, y, w, h, panel)
            if slot == Landing.jump then
                local label = scanning and "Scanning games..." or "No titles present"
                Gfx.print(smallFont, x + (w - Gfx.getTextWidth(smallFont, label)) // 2, y + h // 2, label)
            end
        end
    end

    local oldAlignment = Gfx.getFontVerticalAlignment(font)
    local oldSmallAlignment = Gfx.getFontVerticalAlignment(smallFont)
    Gfx.setFontVerticalAlignment(font, Gfx.CENTER_ALIGN)
    Gfx.setFontVerticalAlignment(smallFont, Gfx.CENTER_ALIGN)
    panelAt(p.leftX, p.leftWidth, "Jump back in!", p.leftX + 12)
    panelAt(p.rightX, p.rightWidth, "Your favorites", p.tileXs[1])
    drawTile(Landing.jump, p.heroX, p.heroY, p.heroW, p.heroH)
    for slot = 1, Landing.maxFavorites do
        drawTile(slot, p.tileXs[(slot - 1) % 3 + 1],
            p.tileY + (slot - 1) // 3 * (p.tileH + p.gap), p.tileW, p.tileH)
    end
    drawViewAll(p, smallFont, onFocus and selected == Landing.viewAll, accent)
    Gfx.setFontVerticalAlignment(font, oldAlignment)
    Gfx.setFontVerticalAlignment(smallFont, oldSmallAlignment)
end

return Landing
