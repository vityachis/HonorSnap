local _, ns = ...
local L = ns.L

-- The version whose changes L.NEWS describes. Bump it together with L.NEWS for a
-- release worth announcing; releases that leave it alone don't show the window again.
ns.NEWS_VERSION = "1.2.0"

local SHOW_DELAY = 3   -- seconds after logging in, so the window doesn't appear during loading
local WIDTH = 460
local TEXT_WIDTH = WIDTH - 64
local LINE_GAP = 8

local frame, heading, listTop, showCheck, showLabel, okButton
local lines = {}       -- { bullet, text } font string pairs, created as needed

local function GetLine(i)
	local line = lines[i]
	if not line then
		line = {
			bullet = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal"),
			text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight"),
		}
		line.bullet:SetText("•")
		line.text:SetWidth(TEXT_WIDTH)
		line.text:SetJustifyH("LEFT")
		line.text:SetPoint("TOPLEFT", line.bullet, "TOPRIGHT", 6, 0)
		lines[i] = line
	end
	return line
end

-- Lines wrap differently in each language, so the list and the window height are
-- recalculated every time the text changes.
local function Layout()
	local listHeight = 0
	for i, entry in ipairs(L.NEWS) do
		local line = GetLine(i)
		line.text:SetText(entry)
		line.bullet:ClearAllPoints()
		line.bullet:SetPoint("TOPLEFT", listTop, "BOTTOMLEFT", 4, -(12 + listHeight))
		line.bullet:Show()
		line.text:Show()
		listHeight = listHeight + line.text:GetStringHeight() + LINE_GAP
	end
	for i = #L.NEWS + 1, #lines do
		lines[i].bullet:Hide()
		lines[i].text:Hide()
	end

	showCheck:ClearAllPoints()
	showCheck:SetPoint("TOPLEFT", listTop, "BOTTOMLEFT", 0, -(12 + listHeight + 4))
	-- Title bar + icon row + list + checkbox + button + margins.
	frame:SetHeight(32 + 40 + 12 + listHeight + 12 + 26 + 8 + 22 + 14)
end

local function Refresh()
	if not frame then return end
	heading:SetText(L.NEWS_TITLE:format(ns.NEWS_VERSION))
	showLabel:SetText(L.NEWS_HIDE)
	showCheck:SetHitRectInsets(0, -showLabel:GetStringWidth() - 8, 0, 0)
	-- "Don't show again" is the opposite of the showNews setting.
	showCheck:SetChecked(not ns.db.showNews)
	okButton:SetText(OKAY)
	Layout()
end
ns.RefreshNews = Refresh

local function Build()
	frame = CreateFrame("Frame", "HonorSnapNewsFrame", UIParent, "BasicFrameTemplateWithInset")
	frame:SetWidth(WIDTH)
	frame:SetPoint("CENTER", 0, 80)
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	-- Closes with Escape.
	tinsert(UISpecialFrames, frame:GetName())

	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	title:SetPoint("TOP", frame, "TOP", 0, -5)
	title:SetText("|cffffd100Honor|r|cffff4040Snap|r")

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(40, 40)
	icon:SetPoint("TOPLEFT", 18, -32)
	icon:SetTexture("Interface\\AddOns\\HonorSnap\\Media\\icon")

	heading = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	heading:SetPoint("LEFT", icon, "RIGHT", 10, 0)

	-- The list starts under the icon.
	listTop = CreateFrame("Frame", nil, frame)
	listTop:SetSize(1, 1)
	listTop:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, 0)

	showCheck = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	showCheck:SetSize(26, 26)
	showLabel = showCheck:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	showLabel:SetPoint("LEFT", showCheck, "RIGHT", 4, 1)
	showCheck:SetScript("OnClick", function(self)
		ns.db.showNews = not self:GetChecked()
		ns.RefreshOptions()
	end)

	okButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	okButton:SetSize(100, 22)
	okButton:SetPoint("BOTTOMRIGHT", -14, 12)
	okButton:SetScript("OnClick", function() frame:Hide() end)
end

function ns.ShowNews()
	if not frame then Build() end
	Refresh()
	frame:Show()
end

-- The changes count as seen only once the window has actually appeared, so logging
-- out during the delay or a fight doesn't lose them. After that, /reload and
-- logging in again don't show it.
local function ShowUnseen()
	ns.db.newsSeen = ns.NEWS_VERSION
	ns.ShowNews()
end

local waiter = CreateFrame("Frame")
waiter:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	ShowUnseen()
end)

-- Called once per session after login.
function ns.CheckNews()
	local db = ns.db
	if db.newsSeen == ns.NEWS_VERSION then return end
	-- "Don't show again": never shown automatically. The changes still count as seen,
	-- so turning the window back on later doesn't bring up old news.
	if not db.showNews then
		db.newsSeen = ns.NEWS_VERSION
		return
	end
	C_Timer.After(SHOW_DELAY, function()
		-- Not in the middle of a fight: wait until combat ends.
		if InCombatLockdown() then
			waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
		else
			ShowUnseen()
		end
	end)
end
