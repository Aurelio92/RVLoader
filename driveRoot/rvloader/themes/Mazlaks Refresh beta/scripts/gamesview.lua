require 'scripts/enum'
require 'scripts/class'
require 'scripts/menuSystem'
require 'scripts/gc2wiimote'
require 'scripts/gc+map'
require 'scripts/topbarcmd'
local Landing = require 'scripts/gameslanding'

menuSystem = MenuSystem()
cheatsMenuSystem = MenuSystem()

local favoriteEntry = "Add game to favorites"
local favoriteConfigKey = GamesView.favoriteConfigKey
local favorites
local gameIds
local favoriteCount = 0
local favoriteLocked = false
local configGameIndex
local gameOrder = {}
local favoritesOrderDirty = false
local gameConfigSaveFailed = false
local showingLanding = false
local landingTiles = {}
local landingDirty = true
local selectedTile
local selectedTileRow = 0
local pageEntryPending = false

local function gameIndex(position)
    return gameOrder[position] or position
end

local function updateGameCount(count)
    gamesCount = count
    if gamesCount <= gamesPerRow then
        columnsCount = gamesCount
    elseif gamesCount <= gamesPerPage then
        columnsCount = gamesPerRow
    else
        columnsCount = gamesPerRow + (gamesCount - gamesPerPage + 1) // 2
    end
end

local function loadFavoritesOrder()
    updateGameCount(GamesView.getGamesCount())
    favorites, gameIds = GamesView.getFavorites()
    local counted = {}
    favoriteCount = 0
    for i = 0, gamesCount - 1 do
        local id = gameIds and gameIds[i] or i
        if favorites[i] and not counted[id] then
            counted[id] = true
            favoriteCount = favoriteCount + 1
        end
    end
    gameOrder = {}
    local nextPosition = 0
    -- Keep database order within both groups without reordering the database itself.
    for _, favorite in ipairs({true, false}) do
        for i = 0, gamesCount - 1 do
            if (favorites[i] == true) == favorite then
                gameOrder[nextPosition] = i
                nextPosition = nextPosition + 1
            end
        end
    end
    selectedGame = 0
    columnScroll = 0
    favoritesOrderDirty = false
end

local function loadLanding()
    if landingDirty and favorites then
        landingTiles = Landing.build(gamesCount, gameIds, favorites, GamesView.getLastPlayed())
        landingDirty = false
    end
    selectedTile = landingTiles[Landing.jump] and Landing.jump or Landing.viewAll
    selectedTileRow = 0
end

function onGamesPageLoaded()
    if not favoriteConfigKey then return end
    if showingGameConfig or showingGameCheats or showingGC2Wiimote or showingGCPMapping then
        pageEntryPending = true
        return
    end
    pageEntryPending = false
    if (not favorites or favoritesOrderDirty) and GamesView.hasFinishedScanningGames() then
        loadFavoritesOrder()
    end
    if Theme.getGameLandingPages and GamesView.getLastPlayed then
        local gcEnabled, wiiEnabled = Theme.getGameLandingPages()
        if GamesView.getGamesType() == GamesView.gameType.GC_GAME then
            showingLanding = gcEnabled
        else
            showingLanding = wiiEnabled
        end
    end
    if showingLanding then loadLanding() end
end

function init()
    showingGameConfig = false
    showingGameCheats = false
    showingGC2Wiimote = false
    showingGCPMapping = false

    screensize = Gui.getScreenSize()
    if screensize.x == 640 then
        gamesPerRow = 4
    else
        gamesPerRow = 5
    end
    gamesPerPage = 2 * gamesPerRow
    coverWidth = 121
    coverHeight = 170
    selectorBorder = 3
    gridGapX = (screensize.x - gamesPerRow * coverWidth) // (gamesPerRow + 1)
    gridGapY = 10
    selectedGame = 0
    columnScroll = 0
    GamesView.setCoverSize(coverWidth, coverHeight)

    updateGameCount(GamesView.getGamesCount())

    button_a_icon = Gfx.loadImage("/rvloader/themes/main/assets/button_a.png")
    button_b_icon = Gfx.loadImage("/rvloader/themes/main/assets/button_b.png")
    button_x_icon = Gfx.loadImage("/rvloader/themes/main/assets/button_x.png")
    button_y_icon = Gfx.loadImage("/rvloader/themes/main/assets/button_y.png")
    button_s_icon = Gfx.loadImage("/rvloader/themes/main/assets/button_s.png")

    SETTING_FONT_SIZE = 20
    SETTING_EL_HEIGHT = 32
    SETTINGS_WIN_WIDTH = 400
    SETTINGS_WIN_HEIGHT = 300
    SETTINGS_SIDE_MARGIN = 16

    if favoriteConfigKey then
        menuSystem:addYesNoEntry(favoriteEntry, false, GamesView.config.YES, GamesView.config.NO)
    end

    if GamesView.getGamesType() == GamesView.gameType.GC_GAME then
        menuSystem:addYesNoEntry("Force progressive", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Force widescreen", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Force RVL-DD stretching", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Native SI", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Video mode", false)
        menuSystem:addEntryOption("Auto", GamesView.nintendont.VIDEO_AUTO)
        menuSystem:addEntryOption("NTSC", GamesView.nintendont.VIDEO_NTSC)
        menuSystem:addEntryOption("PAL50", GamesView.nintendont.VIDEO_PAL50)
        menuSystem:addEntryOption("PAL60", GamesView.nintendont.VIDEO_PAL60)
        menuSystem:addEntryOption("MPAL", GamesView.nintendont.VIDEO_MPAL)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Language", false)
        menuSystem:addEntryOption("Auto", GamesView.nintendont.LANG_AUTO)
        menuSystem:addEntryOption("English", GamesView.nintendont.LANG_ENGLISH)
        menuSystem:addEntryOption("German", GamesView.nintendont.LANG_GERMAN)
        menuSystem:addEntryOption("French", GamesView.nintendont.LANG_FRENCH)
        menuSystem:addEntryOption("Spanish", GamesView.nintendont.LANG_SPANISH)
        menuSystem:addEntryOption("Italian", GamesView.nintendont.LANG_ITALIAN)
        menuSystem:addEntryOption("Dutch", GamesView.nintendont.LANG_DUTCH)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Cheats", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Memory Card Emulation", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Max Pads", false)
        menuSystem:addRangeToOptions(1, 4, 1)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Video Width", false)
        menuSystem:addEntryOption("Auto", 0)
        menuSystem:addRangeToOptions(640, 720, 1)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        if Gcp.isV2() then
            menuSystem:addEntry("Configure GC+2.0 map", false)
            menuSystem:setEntrySelectAction(activateGCPMapping)
        end
    elseif GamesView.getGamesType() == GamesView.gameType.WII_GAME then
        menuSystem:addEntry("Enable WiFi", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.WIFI_AUTO)
        menuSystem:addEntryOption("Yes", GamesView.hiidra.WIFI_ON)
        menuSystem:addEntryOption("No", GamesView.hiidra.WIFI_OFF)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Bluetooth", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Enable USB saves", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Enable GC2Wiimote", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Configure GC2Wiimote", false)
        menuSystem:setEntrySelectAction(activateGC2WMapping)
        menuSystem:addYesNoEntry("Patch MX chip", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("PADRead Mode", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.PADREAD_AUTO)
        menuSystem:addEntryOption("Bypass", GamesView.hiidra.PADREAD_BYPASS)
        menuSystem:addEntryOption("Redirect", GamesView.hiidra.PADREAD_REDIRECT)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Deflicker Mode", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.DEFLICKER_AUTO)
        menuSystem:addEntryOption("OFF (Safe)", GamesView.hiidra.DEFLICKER_OFF)
        menuSystem:addEntryOption("OFF (Extended)", GamesView.hiidra.DEFLICKER_OFF_EXTENDED)
        menuSystem:addEntryOption("ON (Low)", GamesView.hiidra.DEFLICKER_ON_LOW)
        menuSystem:addEntryOption("ON (Medium)", GamesView.hiidra.DEFLICKER_ON_MEDIUM)
        menuSystem:addEntryOption("ON (High)", GamesView.hiidra.DEFLICKER_ON_HIGH)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Cheats", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Cheats Hooktype", false)
        menuSystem:addEntryOption("VBI", GamesView.hiidra.HOOKTYPE_VBI)
        menuSystem:addEntryOption("KPADRead", GamesView.hiidra.HOOKTYPE_KPADRead)
        menuSystem:addEntryOption("Joypad", GamesView.hiidra.HOOKTYPE_Joypad)
        menuSystem:addEntryOption("GXDraw", GamesView.hiidra.HOOKTYPE_GXDraw)
        menuSystem:addEntryOption("GXFlush", GamesView.hiidra.HOOKTYPE_GXFlush)
        menuSystem:addEntryOption("OSSleepThread", GamesView.hiidra.HOOKTYPE_OSSleepThread)
        menuSystem:addEntryOption("AXNextFrame", GamesView.hiidra.HOOKTYPE_AXNextFrame)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Configure cheats", false)
        menuSystem:setEntrySelectAction(activateCheatsConfig)
    elseif GamesView.getGamesType() == GamesView.gameType.WII_CHANNEL then
        menuSystem:addEntry("Enable WiFi", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.WIFI_AUTO)
        menuSystem:addEntryOption("Yes", GamesView.hiidra.WIFI_ON)
        menuSystem:addEntryOption("No", GamesView.hiidra.WIFI_OFF)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Bluetooth", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Enable GC2Wiimote", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Configure GC2Wiimote", false)
        menuSystem:setEntrySelectAction(activateGC2WMapping)
        menuSystem:addYesNoEntry("Patch MX chip", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("PADRead Mode", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.PADREAD_AUTO)
        menuSystem:addEntryOption("Bypass", GamesView.hiidra.PADREAD_BYPASS)
        menuSystem:addEntryOption("Redirect", GamesView.hiidra.PADREAD_REDIRECT)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Deflicker Mode", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.DEFLICKER_AUTO)
        menuSystem:addEntryOption("OFF (Safe)", GamesView.hiidra.DEFLICKER_OFF)
        menuSystem:addEntryOption("OFF (Extended)", GamesView.hiidra.DEFLICKER_OFF_EXTENDED)
        menuSystem:addEntryOption("ON (Low)", GamesView.hiidra.DEFLICKER_ON_LOW)
        menuSystem:addEntryOption("ON (Medium)", GamesView.hiidra.DEFLICKER_ON_MEDIUM)
        menuSystem:addEntryOption("ON (High)", GamesView.hiidra.DEFLICKER_ON_HIGH)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Cheats", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Cheats Hooktype", false)
        menuSystem:addEntryOption("VBI", GamesView.hiidra.HOOKTYPE_VBI)
        menuSystem:addEntryOption("KPADRead", GamesView.hiidra.HOOKTYPE_KPADRead)
        menuSystem:addEntryOption("Joypad", GamesView.hiidra.HOOKTYPE_Joypad)
        menuSystem:addEntryOption("GXDraw", GamesView.hiidra.HOOKTYPE_GXDraw)
        menuSystem:addEntryOption("GXFlush", GamesView.hiidra.HOOKTYPE_GXFlush)
        menuSystem:addEntryOption("OSSleepThread", GamesView.hiidra.HOOKTYPE_OSSleepThread)
        menuSystem:addEntryOption("AXNextFrame", GamesView.hiidra.HOOKTYPE_AXNextFrame)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Configure cheats", false)
        menuSystem:setEntrySelectAction(activateCheatsConfig)
    elseif GamesView.getGamesType() == GamesView.gameType.WII_VC then
        menuSystem:addEntry("Enable WiFi", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.WIFI_AUTO)
        menuSystem:addEntryOption("Yes", GamesView.hiidra.WIFI_ON)
        menuSystem:addEntryOption("No", GamesView.hiidra.WIFI_OFF)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Bluetooth", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addYesNoEntry("Enable GC2Wiimote", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Configure GC2Wiimote", false)
        menuSystem:setEntrySelectAction(activateGC2WMapping)
        menuSystem:addYesNoEntry("Patch MX chip", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("PADRead Mode", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.PADREAD_AUTO)
        menuSystem:addEntryOption("Bypass", GamesView.hiidra.PADREAD_BYPASS)
        menuSystem:addEntryOption("Redirect", GamesView.hiidra.PADREAD_REDIRECT)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Deflicker Mode", false)
        menuSystem:addEntryOption("Auto", GamesView.hiidra.DEFLICKER_AUTO)
        menuSystem:addEntryOption("OFF (Safe)", GamesView.hiidra.DEFLICKER_OFF)
        menuSystem:addEntryOption("OFF (Extended)", GamesView.hiidra.DEFLICKER_OFF_EXTENDED)
        menuSystem:addEntryOption("ON (Low)", GamesView.hiidra.DEFLICKER_ON_LOW)
        menuSystem:addEntryOption("ON (Medium)", GamesView.hiidra.DEFLICKER_ON_MEDIUM)
        menuSystem:addEntryOption("ON (High)", GamesView.hiidra.DEFLICKER_ON_HIGH)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addYesNoEntry("Enable Cheats", false, GamesView.config.YES, GamesView.config.NO)
        menuSystem:addEntry("Cheats Hooktype", false)
        menuSystem:addEntryOption("VBI", GamesView.hiidra.HOOKTYPE_VBI)
        menuSystem:addEntryOption("KPADRead", GamesView.hiidra.HOOKTYPE_KPADRead)
        menuSystem:addEntryOption("Joypad", GamesView.hiidra.HOOKTYPE_Joypad)
        menuSystem:addEntryOption("GXDraw", GamesView.hiidra.HOOKTYPE_GXDraw)
        menuSystem:addEntryOption("GXFlush", GamesView.hiidra.HOOKTYPE_GXFlush)
        menuSystem:addEntryOption("OSSleepThread", GamesView.hiidra.HOOKTYPE_OSSleepThread)
        menuSystem:addEntryOption("AXNextFrame", GamesView.hiidra.HOOKTYPE_AXNextFrame)
        menuSystem:setEntryIncreaseAction(menuSystem.increaseEntryValue)
        menuSystem:setEntryDecreaseAction(menuSystem.decreaseEntryValue)
        menuSystem:addEntry("Configure cheats", false)
        menuSystem:setEntrySelectAction(activateCheatsConfig)
    end

    fonts = {}
    fonts[16] = Gfx.loadFont("/rvloader/themes/main/assets/NotoSansJP-Regular.otf", 16)
    fonts[20] = Gfx.loadFont("/rvloader/themes/main/assets/NotoSansJP-Regular.otf", 20)

    menuSystem.font = fonts[SETTING_FONT_SIZE]
    menuSystem.lineHeight = SETTING_EL_HEIGHT
    menuSystem.columnWidth = SETTINGS_WIN_WIDTH
    menuSystem.sideMargin = SETTINGS_SIDE_MARGIN

    cheatsMenuSystem.font = fonts[SETTING_FONT_SIZE]
    cheatsMenuSystem.lineHeight = SETTING_EL_HEIGHT
    cheatsMenuSystem.columnWidth = SETTINGS_WIN_WIDTH
    cheatsMenuSystem.sideMargin = SETTINGS_SIDE_MARGIN
    cheatsMenuSystem.lineWidth = 280

    initGC2WiimoteConf()
    initGCPMapConf()
end

function activateGCPMapping(index)
    GamesView.openGCPMapGameConfig()
    showingGCPMapping = true
end

function activateGC2WMapping(index)
    resetGC2WiimoteConf()
    GamesView.openGC2WiimoteGameConfig(configGameIndex)
    showingGC2Wiimote = true
end

function activateCheatsConfig(index)
    gameCheats = GamesView.readGameCheats(configGameIndex)
    cheatsMenuSystem:clearEntries()
    cheatsMenuSystem:reset()
    for i = 1, #gameCheats do
        cheatsMenuSystem:addYesNoEntry(gameCheats[i], false, GamesView.config.YES, GamesView.config.NO)
        cheatsMenuSystem:setEntryValue(gameCheats[i], GamesView.getGameConfigValue("Cheat_" .. GamesView.getCheatNameHash(gameCheats[i])))
    end
    showingGameCheats = true
end

local function drawAllGames(onFocus)
    Gfx.pushMatrix()
    local rowWidth = gamesPerRow * coverWidth + (gamesPerRow - 1) * gridGapX + 2 * selectorBorder
    local colHeight = 2 * coverHeight + gridGapY + 2 * selectorBorder
    Gfx.translate((getDimensions()[1] - rowWidth) / 2, 0)
    if onFocus then
        local oldAlignment = Gfx.getFontVerticalAlignment(fonts[20])
        Gfx.setFontVerticalAlignment(fonts[20], Gfx.TOP_ALIGN)
        local title = GamesView.getGameName(gameIndex(selectedGame))
        if favoriteConfigKey and not favorites then
            title = "Scanning games..."
        elseif gameConfigSaveFailed then
            title = "Could not save game settings"
        elseif favoriteConfigKey and gamesCount == 0 then
            title = "No titles present"
        end
        Gfx.print(fonts[20], 0, 0, title)
        Gfx.setFontVerticalAlignment(fonts[20], oldAlignment)
    end
    Gfx.translate(0, 28)
    Gfx.pushScissorBox(rowWidth, colHeight)
    Gfx.translate(selectorBorder, selectorBorder)
    Gfx.translate(-columnScroll * (coverWidth + gridGapX), 0)
    for i = 0, (gamesCount - 1) do
        local x = 0
        local y = 0
        if i < gamesPerPage then
            x = (i % gamesPerRow) * (coverWidth + gridGapX)
            y = (i // gamesPerRow) * (coverHeight + gridGapY)
        else
            x = (gamesPerRow + (i - gamesPerPage) // 2) * (coverWidth + gridGapX)
            y = ((i - gamesPerPage) % 2) * (coverHeight + gridGapY)
        end

        local index = gameIndex(i)
        if i == selectedGame and onFocus then
            local color = Gfx.RGBA8(0x25, 0xcb, 0xf9, 0xff)
            if favorites and favorites[index] then
                color = Gfx.RGBA8(0x78, 0x51, 0xa9, 0xff)
            end
            Gfx.drawRectangle(x - selectorBorder, y - selectorBorder, coverWidth + 2 * selectorBorder, coverHeight + 2 * selectorBorder, color)
        end

        GamesView.drawGameCover(x, y, index)
    end
    Gfx.popScissorBox()
    Gfx.popMatrix()
end

local function drawGameControls(onFocus, landingMargin)
    local dims = getDimensions()
    local margin = landingMargin or SETTINGS_SIDE_MARGIN
    local right = dims[1] - margin - (landingMargin or 0)
    Gfx.pushMatrix()
    Gfx.translate(margin, dims[2] - 32 - SETTINGS_SIDE_MARGIN)
    Gfx.pushScissorBox(right, 32)
    local oldAlignment = Gfx.getFontVerticalAlignment(fonts[SETTING_FONT_SIZE])
    Gfx.setFontVerticalAlignment(fonts[SETTING_FONT_SIZE], Gfx.CENTER_ALIGN)
    local tempX = 0
    Gfx.drawImage(button_a_icon, tempX, 0)
    tempX = tempX + 40
    local viewAll = showingLanding and selectedTile == Landing.viewAll
    tempX = tempX + Gfx.print(fonts[SETTING_FONT_SIZE], tempX, SETTING_EL_HEIGHT / 2, viewAll and "View all" or "Boot game")
    tempX = tempX + 16

    if not viewAll then
        Gfx.drawImage(button_b_icon, tempX, 0)
        tempX = tempX + 40
        tempX = tempX + Gfx.print(fonts[SETTING_FONT_SIZE], tempX, SETTING_EL_HEIGHT / 2, "Configure game")
        tempX = tempX + 16
    end

    if GamesView.getGamesType() == GamesView.gameType.WII_CHANNEL or GamesView.getGamesType() == GamesView.gameType.WII_VC then
        Gfx.drawImage(button_y_icon, tempX, 0)
        tempX = tempX + 40
        tempX = tempX + Gfx.print(fonts[SETTING_FONT_SIZE], tempX, SETTING_EL_HEIGHT / 2, "Reinstall & boot")
        tempX = tempX + 16
    end

    if showingLanding and onFocus then
        local index = landingTiles[selectedTile]
        local label = gameConfigSaveFailed and "Could not save game settings"
            or (index and GamesView.getGameName(index))
        if label and tempX < right then
            Gfx.translate(tempX, 0)
            Gfx.pushScissorBox(right - tempX, 32)
            local font = fonts[SETTING_FONT_SIZE]
            local x = math.max(0, right - tempX - Gfx.getTextWidth(font, label))
            Gfx.print(font, x, SETTING_EL_HEIGHT / 2, label)
            Gfx.popScissorBox()
        end
    end

    Gfx.setFontVerticalAlignment(fonts[SETTING_FONT_SIZE], oldAlignment)
    Gfx.popScissorBox()
    Gfx.popMatrix()
end

function draw(onFocus)
    if showingGC2Wiimote then
        topBarSetText("GC2Wiimote: " .. GamesView.getGameName(configGameIndex))
        drawGC2WiimoteConf()
        return
    end

    if showingGCPMapping then
        topBarSetText("GC+2.0 map: " .. GamesView.getGameName(configGameIndex))
        drawGCPMapConf()
        return
    end

    if onFocus then
        if GamesView.getGamesType() == GamesView.gameType.GC_GAME then
            topBarSetText("GC games")
        elseif GamesView.getGamesType() == GamesView.gameType.WII_GAME then
            topBarSetText("Wii games")
        elseif GamesView.getGamesType() == GamesView.gameType.WII_VC then
            topBarSetText("Wii VC")
        elseif GamesView.getGamesType() == GamesView.gameType.WII_CHANNEL then
            topBarSetText("Wii channels")
        end
    end

    local landingMargin
    if showingLanding then
        local dims = getDimensions()
        landingMargin = 12 + math.ceil(Gfx.getTextWidth(fonts[20], "B"))
        Landing.draw(Landing.layout(dims[1], dims[2], landingMargin), fonts[20], fonts[16], landingTiles, favorites, selectedTile,
            onFocus, not favorites)
    else
        drawAllGames(onFocus)
    end
    if not showingLanding or favorites then drawGameControls(onFocus, landingMargin) end

    if showingGameCheats then
        drawGameCheats(onFocus)
    elseif showingGameConfig then
        drawGameConfig(onFocus)
    end
end

local function handleGameActions(index, down)
    if down.BUTTON_A then
        landingDirty = true
        GamesView.bootGame(index)
    end

    if down.BUTTON_Y and (GamesView.getGamesType() == GamesView.gameType.WII_CHANNEL or GamesView.getGamesType() == GamesView.gameType.WII_VC) then
        GamesView.bootGame(index, true)
    end

    if down.BUTTON_B and (not favoriteConfigKey or favorites) then
        gameConfigSaveFailed = false
        configGameIndex = index
        GamesView.openGameConfig(index)
        local configOptions = menuSystem:getEntriesWithOptions()
        for i = 1, #configOptions do
            local entry = configOptions[i]
            if entry == favoriteEntry then
                favoriteLocked = not favorites[index] and favoriteCount >= Landing.maxFavorites
                menuSystem:setEntryDisabled(entry, favoriteLocked, "Max " .. Landing.maxFavorites .. " favorites.")
                menuSystem:setEntryValue(entry, favorites[index] and GamesView.config.YES or GamesView.config.NO)
            else
                menuSystem:setEntryValue(entry, GamesView.getGameConfigValue(entry))
            end
        end
        menuSystem:reset()
        showingGameConfig = true
    end
end

function handleInputs(onFocus)
    if not favorites and GamesView.hasFinishedScanningGames() then
        if favoriteConfigKey then
            loadFavoritesOrder()
            if showingLanding then loadLanding() end
        else
            updateGameCount(GamesView.getGamesCount())
        end
    end

    if onFocus then
        if showingGC2Wiimote then
            topBarDisableWheel()
            handleGC2WiimoteConf()
            return
        else
            topBarEnableWheel()
        end

        if showingGCPMapping then
            handleGCPMapConf()
            return
        end

        if showingGameCheats then
            handleGameCheats()
            return
        elseif showingGameConfig then
            handleGameConfig()
            return
        end

        if pageEntryPending then onGamesPageLoaded() end
        local down = Pad.gendown(0)
        if showingLanding then
            if not favorites then return end
            selectedTile, selectedTileRow = Landing.move(landingTiles, selectedTile, down, selectedTileRow)
            if selectedTile == Landing.viewAll then
                if down.BUTTON_A then
                    if favoritesOrderDirty then loadFavoritesOrder() end
                    selectedGame = 0
                    columnScroll = 0
                    showingLanding = false
                    gameConfigSaveFailed = false
                end
            else
                handleGameActions(landingTiles[selectedTile], down)
            end
            return
        end
        local curColumn = 0
        local curRow = 0

        if selectedGame < gamesPerPage then
            curColumn = selectedGame % gamesPerRow
            curRow = selectedGame // gamesPerRow
        else
            curColumn = gamesPerRow + (selectedGame - gamesPerPage) // 2
            curRow = (selectedGame - gamesPerPage) % 2
        end

        if down.BUTTON_RIGHT then
            if (curColumn == columnScroll + gamesPerRow - 1) and (columnScroll + gamesPerRow < columnsCount) then
                columnScroll = columnScroll + 1
            end
            local nextSelGame = 0
            if selectedGame < gamesPerRow - 1 then
                nextSelGame = selectedGame + 1
            elseif selectedGame == gamesPerRow - 1 then
                nextSelGame = selectedGame + gamesPerRow + 1
            elseif selectedGame < gamesPerPage - 1 then
                nextSelGame = selectedGame + 1
            else
                nextSelGame = selectedGame + 2
            end
            if nextSelGame < gamesCount then
                selectedGame = nextSelGame
            end
        end

        if down.BUTTON_LEFT then
            if (curColumn == columnScroll) and (columnScroll > 0) then
                columnScroll = columnScroll - 1
            end
            if selectedGame > gamesPerPage then
                selectedGame =  selectedGame - 2
            elseif selectedGame == gamesPerPage then
                selectedGame = selectedGame - gamesPerRow - 1
            elseif selectedGame > gamesPerRow then
                selectedGame = selectedGame - 1
            elseif selectedGame == gamesPerRow then
                selectedGame = selectedGame
            elseif selectedGame > 0 then
                selectedGame = selectedGame - 1
            end
        end

        if down.BUTTON_DOWN and curRow == 0 then
            --We don't need to check every range because we know curRow value
            local nextSelGame = 0
            if selectedGame < gamesPerRow then
                nextSelGame = selectedGame + gamesPerRow
            else
                nextSelGame = selectedGame + 1
            end
            if nextSelGame < gamesCount then
                selectedGame = nextSelGame
            end
        end

        if down.BUTTON_UP and curRow == 1 then
            --We don't need to check every range because we know curRow value
            if selectedGame > gamesPerPage then
                selectedGame = selectedGame - 1
            else
                selectedGame = selectedGame - gamesPerRow
            end
        end

        if gamesCount > 0 then
            handleGameActions(gameIndex(selectedGame), down)
        end
    end
end

function getDimensions()
    local w = Gui.getScreenSize().x
    local h = Gui.getScreenSize().y - 40
    return {w, h}
end

function drawGameConfig(onFocus)
    Gfx.pushMatrix()
    Gfx.identity()
    Gfx.pushIdentityScissorBox()
    Gfx.drawRectangle(0, 0, Gui.getScreenSize().x, Gui.getScreenSize().y, Gfx.RGBA8(0x00, 0x00, 0x00, 0xA0))
    Gfx.translate((Gui.getScreenSize().x - SETTINGS_WIN_WIDTH) / 2, (Gui.getScreenSize().y - SETTINGS_WIN_HEIGHT) / 2)
    Gfx.pushScissorBox(SETTINGS_WIN_WIDTH, SETTINGS_WIN_HEIGHT)
    Gfx.drawRectangle(0, 0, SETTINGS_WIN_WIDTH, SETTINGS_WIN_HEIGHT, Gfx.RGBA8(0x2D, 0x2D, 0x2D, 0xB0))

    menuSystem:printMenu(onFocus)
    Gfx.popScissorBox()
    Gfx.popScissorBox()
    Gfx.popMatrix()
end

function handleGameConfig()
    local down = Pad.gendown(0)

    if down.BUTTON_B then
        local favoriteChanged = false
        local index = configGameIndex
        local configOptions = menuSystem:getEntriesWithOptions()
        for i = 1, #configOptions do
            local entry = configOptions[i]
            local value = menuSystem:getEntryValue(entry)
            if entry == favoriteEntry then
                favoriteChanged = not favoriteLocked and (value == GamesView.config.YES) ~= (favorites[index] == true)
                if favoriteChanged then
                    GamesView.setGameConfigValue(favoriteConfigKey, value)
                end
            else
                GamesView.setGameConfigValue(entry, value)
            end
        end
        gameConfigSaveFailed = not GamesView.saveGameConfig()
        if not gameConfigSaveFailed and favoriteChanged then
            local isFavorite = menuSystem:getEntryValue(favoriteEntry) == GamesView.config.YES
            favoriteCount = favoriteCount + (isFavorite and 1 or -1)
            favorites[index] = isFavorite
            if gameIds then
                for i = 0, gamesCount - 1 do
                    if gameIds[i] == gameIds[index] then favorites[i] = isFavorite end
                end
            end
            favoritesOrderDirty = true
            landingDirty = true
        end
        showingGameConfig = false
        return
    end

    menuSystem:handleInputs()
end

function drawGameCheats(onFocus)
    Gfx.pushMatrix()
    Gfx.identity()
    Gfx.pushIdentityScissorBox()
    Gfx.drawRectangle(0, 0, Gui.getScreenSize().x, Gui.getScreenSize().y, Gfx.RGBA8(0x00, 0x00, 0x00, 0xA0))
    Gfx.translate((Gui.getScreenSize().x - SETTINGS_WIN_WIDTH) / 2, (Gui.getScreenSize().y - SETTINGS_WIN_HEIGHT) / 2)
    Gfx.pushScissorBox(SETTINGS_WIN_WIDTH, SETTINGS_WIN_HEIGHT)
    Gfx.drawRectangle(0, 0, SETTINGS_WIN_WIDTH, SETTINGS_WIN_HEIGHT, Gfx.RGBA8(0x2D, 0x2D, 0x2D, 0xB0))

    cheatsMenuSystem:printMenu(onFocus)

    Gfx.popScissorBox()
    Gfx.popScissorBox()
    Gfx.popMatrix()
end

function handleGameCheats()
    local down = Pad.gendown(0)

    if down.BUTTON_B then
        for i = 1, #gameCheats do
            GamesView.setGameConfigValue("Cheat_" .. GamesView.getCheatNameHash(gameCheats[i]), cheatsMenuSystem:getEntryValue(gameCheats[i]))
        end
        showingGameCheats = false
        return
    end

    cheatsMenuSystem:handleInputs()
end
