-- Eigene Sperrliste und Notizen. Beides bleibt auf dem eigenen Rechner und wird nie verschickt.
local _, ns = ...
local Block = {}
ns.Block = Block
function Block.Is(name)
	local key = ns.Key(name)
	return key and ns.db.block[key] ~= nil or false
end
function Block.Set(name, reason)
	ns.db.block[ns.Key(name)] = reason and { name = name, reason = reason, at = time() } or nil
	if reason then ns.Directory.Drop(name) end
	ns.Fire("BLOCK")
end
function Block.Note(name, text)
	if text ~= nil then ns.db.notes[ns.Key(name)] = text ~= "" and text or nil end
	return ns.db.notes[ns.Key(name)]
end
