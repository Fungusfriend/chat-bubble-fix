-- Copyright (C) 2026 Fungusfriend
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Checks the Workshop thumbnail, preview.png at the repo root, against what the game's uploader accepts
-- (SteamWorkshopItem.validatePreviewImage, build 26486631): a PNG, square, exactly 256x256 or 512x512, at most
-- 1,024,000 bytes. It's made from art/preview.html by art/render-preview.ps1. Run tests/run-tests.ps1.
local repo = (arg[0]:gsub("\\", "/"):match("^(.*)/tests/[^/]+$")) or "."
local path = repo .. "/preview.png"

local count, fails = 0, 0
local function check(name, ok)
    count = count + 1
    if ok then print("ok   " .. name) else fails = fails + 1; print("FAIL " .. name) end
end

-- Width and height from a PNG's header (IHDR is always the first chunk), or nil if it isn't a PNG.
local function pngSize(data)
    if #data < 24 or data:sub(1, 8) ~= "\137PNG\r\n\26\n" or data:sub(13, 16) ~= "IHDR" then return nil end
    local function u32(i)
        local a, b, c, d = data:byte(i, i + 3)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    return u32(17), u32(21)
end

-- The parser itself.
local function header(w, h)
    local function be(n)
        return string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
    end
    return "\137PNG\r\n\26\n" .. be(13) .. "IHDR" .. be(w) .. be(h)
end
local w, h = pngSize(header(512, 512))
check("parser: 512x512", w == 512 and h == 512)
w, h = pngSize(header(70000, 3))
check("parser: large numbers", w == 70000 and h == 3)
check("parser: not a PNG", pngSize("GIF89a" .. string.rep("\0", 30)) == nil)
check("parser: too short", pngSize("\137PNG") == nil)

-- The repo's preview.png.
local f = io.open(path, "rb")
check("preview.png found: " .. path, f ~= nil)
if f then
    local data = f:read("*a")
    f:close()
    w, h = pngSize(data)
    check("preview.png is a PNG", w ~= nil)
    check(string.format("preview.png is 256x256 or 512x512 (%sx%s)", tostring(w), tostring(h)),
        w ~= nil and w == h and (w == 256 or w == 512))
    check(string.format("preview.png is at most 1,024,000 bytes (%d)", #data), #data <= 1024000)
end

print(string.format("%d/%d passed", count - fails, count))
os.exit(fails == 0 and 0 or 1)
