-- Short message at the top of the screen like on a phone, with a button if wanted.
local _, ns = ...
local T = ns.Theme
local f, waiting = nil, {}

local function build()
	f = CreateFrame("Frame", "SuccuberToast", UIParent)
	f:SetSize(430, 58)
	f:SetFrameStrata("DIALOG")
	T.Round(f, "yellow", 18)
	local cap = T.Icon(f, "cap", 34, "red")
	cap:SetPoint("LEFT", 14, 0)
	f.text = T.Text(f, 18, "ink")
	f.text:SetPoint("LEFT", 58, 0)
	f.text:SetWordWrap(true)
	f.text:SetHeight(42)
	f.button = T.Button(f, 112, 30, "", "dark", function() local fn = f.run f:Hide() if fn then fn() end end)
	f.button:SetPoint("RIGHT", -34, 0)
	f.close = T.Button(f, 22, 22, "×", "mark", function() f:Hide() end)
	f.close:SetPoint("RIGHT", -8, 0)
	f:SetScript("OnUpdate", function(self, dt)
		self.age = self.age + dt
		local k = ns.Get("motion") and math.min(1, self.age / .25) or 1
		self:SetPoint("TOP", UIParent, "TOP", 0, -90 + (1 - k) * (1 - k) * 40)
		self:SetAlpha(math.min(k, math.max(0, (self.life - self.age) / .4), 1))
		if self.age > self.life then self:Hide() end
	end)
	f:SetScript("OnHide", function()
		local n = table.remove(waiting, 1)
		if n then ns.After(0.2, function() ns.Toast(unpack(n, 1, 3)) end) end
	end)
	f:Hide()
end
function ns.Toast(text, button, run)
	if not f then build() end
	if f:IsShown() then
		if #waiting < 4 and f.text:GetText() ~= text then waiting[#waiting + 1] = { text, button, run } end
		return
	end
	f.age, f.life, f.run = 0, button and 20 or 6, run
	f.text:SetText(text)
	f.text:SetWidth(button and 218 or 334)
	f.button:SetShown(button ~= nil)
	f.button:Text(button or "")
	f:Show()
end
