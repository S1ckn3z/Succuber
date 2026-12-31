-- Nachrichtenformat: ART~1~feld~feld… Höchstens 250 Zeichen, "~", "|" und Steuerzeichen kommen in Feldern nicht vor.
local _, ns = ...
local Wire = {}
ns.Wire = Wire

-- "own" ist das eigene Netz. "open" ist das ältere, von mehreren Addons gemeinsam genutzte Netz für Beschwörungen.
Wire.NETS = {
	own = { id = "own", prefix = "SUCCUBER" },
	open = { id = "open", prefix = "WUBER" },
}
Wire.BY_PREFIX = { SUCCUBER = Wire.NETS.own, WUBER = Wire.NETS.open }
Wire.MAX = 250

function Wire.Field(v)
	if v == nil then return "" end
	if type(v) == "number" then v = ("%d"):format(math.floor(v + 0.5)) end
	return (tostring(v):gsub("[~|%c]", ""))
end
function Wire.Encode(kind, ...)
	local out = { kind, "1" }
	for i = 1, select("#", ...) do out[#out + 1] = Wire.Field((select(i, ...))) end
	while #out > 2 and out[#out] == "" do out[#out] = nil end
	local text = table.concat(out, "~")
	return #text <= Wire.MAX and text or nil
end
function Wire.Decode(text)
	if type(text) ~= "string" or #text > 255 then return nil end
	local parts = {}
	for part in (text .. "~"):gmatch("(.-)~") do parts[#parts + 1] = part end
	if parts[2] ~= "1" or not parts[1]:match("^%u%u?$") then return nil end
	local f = {}
	for i = 3, #parts do f[i - 2] = parts[i] end
	return parts[1], setmetatable(f, { __index = function() return "" end })
end
function Wire.Int(s, lo, hi)
	local n = tonumber(s)
	if not n or n ~= n or n % 1 ~= 0 or n < lo or n > hi then return nil end
	return n
end
local ABC = "abcdefghijklmnopqrstuvwxyz"
function Wire.Id()
	local s = ""
	for _ = 1, 6 do local i = math.random(1, 26) s = s .. ABC:sub(i, i) end
	return s
end
