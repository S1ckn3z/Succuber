-- DIE REIHENFOLGE DER FAHRER. Hier steht alles, was sie bestimmt, und sonst nirgends.
--
--  1. Deine eigenen Favoriten (die legst nur du selbst fest, sie liegen nur auf deinem Rechner)
--  2. Wer genau am Ziel steht, vor denen in derselben Zone.
--     Bei Portalen, Essen und Schlössern: wer höchstens fünf Minuten Fußweg entfernt ist, vor allen anderen
--  3. Freie Fahrer vor belegten, belegte vor pausierten
--  4. Der niedrigere Preis
--  5. Die kürzere Warteschlange
--  6. Das Los: jede Sitzung neu gemischt, damit niemand dauerhaft oben steht
--
-- Es gibt keine Namenslisten, keine Abzeichen und keine Codes, die einen Fahrer nach oben bringen.
local _, ns = ...
local Rank = {}
ns.Rank = Rank

Rank.salt = math.random(1, 1e6)
function Rank.Lot(key)
	local h = Rank.salt
	-- Das Quadrat mischt richtig durch. Nur malnehmen und addieren ließe ähnliche Namen immer in derselben Folge.
	for i = 1, #key do h = (h * h + h * 33 + key:byte(i) * 7919 + Rank.salt) % 2147483 end
	return h
end
local STATE = { open = 0, busy = 1, paused = 2 }
function Rank.Before(a, b, isFavourite)
	local fa, fb = isFavourite(a.key) and 0 or 1, isFavourite(b.key) and 0 or 1
	if fa ~= fb then return fa < fb end
	if (a.fit or 0) ~= (b.fit or 0) then return (a.fit or 0) < (b.fit or 0) end
	local sa, sb = STATE[a.state] or 3, STATE[b.state] or 3
	if sa ~= sb then return sa < sb end
	if a.price ~= b.price then return a.price < b.price end
	if (a.queue or 0) ~= (b.queue or 0) then return (a.queue or 0) < (b.queue or 0) end
	local la, lb = Rank.Lot(a.key), Rank.Lot(b.key)
	if la ~= lb then return la < lb end
	return a.key < b.key
end
