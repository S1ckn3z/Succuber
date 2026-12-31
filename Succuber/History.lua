-- Verlauf: die letzten 200 Fahrten. Das Spiel speichert erst beim Abmelden, deshalb zählen wir Ungesichertes mit.
local _, ns = ...
local History = { unsaved = 0 }
ns.History = History
function History.Add(e)
	e.at = time()
	table.insert(ns.db.history, 1, e)
	ns.db.history[201] = nil
	History.unsaved = History.unsaved + 1
	ns.Fire("HISTORY")
	if History.unsaved % 15 == 0 then ns.Toast(ns.T("TOAST_UNSAVED", History.unsaved), ns.L.BTN_RELOAD, ReloadUI) end
end
-- Beginn des Tages, zu dem ein Zeitpunkt gehört
function History.Midnight(t)
	local d = date("*t", t)
	return t - d.hour * 3600 - d.min * 60 - d.sec
end
function History.Today(role) return History.Sum(role, History.Midnight(time())) end
-- Der Verlauf mit einer Kopfzeile je Tag: { day, earned, driven, spent, taken }
function History.Days()
	local out, head = {}, nil
	for _, e in ipairs(ns.db.history) do
		local day = History.Midnight(e.at)
		if not head or head.day ~= day then
			head = { day = day, earned = 0, driven = 0, spent = 0, taken = 0 }
			out[#out + 1] = head
		end
		if e.result == "done" then
			if e.role == "driver" then head.earned, head.driven = head.earned + e.price, head.driven + 1
			else head.spent, head.taken = head.spent + e.price, head.taken + 1 end
		end
		out[#out + 1] = e
	end
	return out
end
function History.Sum(role, since)
	local gold, rides = 0, 0
	for _, e in ipairs(ns.db.history) do
		if e.role == role and e.result == "done" and e.at >= (since or 0) then gold, rides = gold + e.price, rides + 1 end
	end
	return gold, rides
end
