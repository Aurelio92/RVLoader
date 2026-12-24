-- Run from the repository root with Lua 5.4.
package.path = "driveRoot/rvloader/themes/Mazlaks Refresh beta/?.lua;" .. package.path
local Landing = require 'scripts/gameslanding'

local function checkTiles(actual, expected)
    for slot = Landing.jump, Landing.viewAll do
        assert(actual[slot] == expected[slot], "unexpected game in slot " .. slot)
    end
end

local ids = {[0] = "A", "B", "C", "D", "E", "F", "G", "A"}

-- A favorite in Jump back in takes no additional slot. A duplicated ID
-- in the library cannot appear twice, even if it has another database index.
checkTiles(Landing.build(8, ids, {[0] = true, [2] = true, [7] = true}, "A"),
    {[0] = 0, [1] = 2, [2] = 6, [3] = 5, [4] = 4, [5] = 3, [6] = 1})

-- Available titles fill from the bottom right and never repeat to fill gaps.
checkTiles(Landing.build(3, ids, {[1] = true}, "removed"), {[0] = 0, [1] = 1, [6] = 2})
checkTiles(Landing.build(1, ids, {[0] = true}, nil), {[0] = 0})
checkTiles(Landing.build(0, {}, {}, "removed"), {})

-- An older config with too many favorites still fills the six available
-- slots, in order, without repeating the recent title.
checkTiles(Landing.build(8, ids, {[0] = true, true, true, true, true, true, true, true}, "D"),
    {[0] = 3, 0, 1, 2, 4, 5, 6})

local sparse = Landing.build(2, ids, {}, "A")
assert(Landing.move(sparse, Landing.jump, {BUTTON_RIGHT = true}) == 6)
assert(Landing.move(sparse, 6, {BUTTON_RIGHT = true}) == Landing.viewAll)
assert(Landing.move(sparse, 6, {BUTTON_UP = true}) == 6)
assert(Landing.move(sparse, 6, {BUTTON_LEFT = true}) == Landing.jump)
assert(Landing.move(sparse, Landing.viewAll, {BUTTON_LEFT = true}) == 6)

local full = Landing.build(8, ids, {}, "A")
for _, slot in ipairs({3, 6}) do
    local nextSlot, row = Landing.move(full, slot, {BUTTON_RIGHT = true})
    assert(nextSlot == Landing.viewAll)
    assert(Landing.move(full, nextSlot, {BUTTON_LEFT = true}, row) == slot)
end
assert(Landing.move(full, 3, {BUTTON_DOWN = true}) == 6)
assert(Landing.move({}, Landing.viewAll, {BUTTON_LEFT = true}) == Landing.viewAll)

for _, size in ipairs({{640, 90}, {704, 104}, {800, 108}, {854, 108}}) do
    local width, oldTileW = table.unpack(size)
    local margin = 26
    local p = Landing.layout(width, 440, margin)
    assert(p.leftX == margin and p.rightX + p.rightWidth == width - margin)
    assert(p.heroW * 3 == p.heroH * 2 and p.tileW * 3 == p.tileH * 2)
    assert(p.heroW > p.tileW and p.heroX + p.heroW < p.rightX)
    assert(p.tileW == oldTileW)
    local first, second, third = table.unpack(p.tileXs)
    local gaps = {
        first - (p.rightX + 3),
        second - (first + p.tileW),
        third - (second + p.tileW),
        (p.viewCenterX - 26) - (third + p.tileW),
        (p.rightX + p.rightWidth - 3) - (p.viewCenterX + 26),
    }
    assert(math.min(table.unpack(gaps)) >= p.gap)
    assert(math.max(table.unpack(gaps)) - math.min(table.unpack(gaps)) <= 1)
    assert(p.tileY + 2 * p.tileH + p.gap <= p.top + p.panelHeight)
end

print("Games landing tests passed")
