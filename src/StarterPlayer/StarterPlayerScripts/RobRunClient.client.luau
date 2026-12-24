--!strict
-- RobRunClient.client.luau (v3 — Authentic ROB RUN: Looty Bay)
-- Dark-tactical glass HUD, District & Safe Zone Banner, $1M Debt Tracker,
-- Live Top-Right 2D Tactical Radar, Vehicle Speedometer HUD,
-- Live FPS Counter + 3-Tier Graphics Preset ([P]: HIGH / MEDIUM / POTATO),
-- Inventory & Duffel Bag Modal ([Tab]/[I]), Lenny's Casino Roulette Modal,
-- Black Market Modal ([B]), 3D Held Weapon Sync + Tactical Crosshair + Recoil,
-- Zero-Clutter Crime Alerts + [G] GPS Toggle, and Procedural UI/Action Audio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")

local function getRemote(name: string): RemoteEvent
	return RemotesFolder:WaitForChild(name) :: RemoteEvent
end

local Remotes = {
	-- Client -> Server
	ToggleMask = getRemote(GameConfig.Remotes.ToggleMask),
	ToggleSurrender = getRemote(GameConfig.Remotes.ToggleSurrender),
	BuyItem = getRemote(GameConfig.Remotes.BuyItem),
	SellLoot = getRemote(GameConfig.Remotes.SellLoot),
	BankDeposit = getRemote(GameConfig.Remotes.BankDeposit),
	SwitchRole = getRemote(GameConfig.Remotes.SwitchRole),
	EquipWeapon = getRemote(GameConfig.Remotes.EquipWeapon),
	FireWeapon = getRemote(GameConfig.Remotes.FireWeapon),
	ArrestTarget = getRemote(GameConfig.Remotes.ArrestTarget),
	SendBribe = getRemote(GameConfig.Remotes.SendBribe),
	RespondBribe = getRemote(GameConfig.Remotes.RespondBribe),
	ToggleSiren = getRemote(GameConfig.Remotes.ToggleSiren),
	SpawnVehicle = getRemote(GameConfig.Remotes.SpawnVehicle),
	BuyHideout = getRemote(GameConfig.Remotes.BuyHideout),
	PlayRoulette = getRemote(GameConfig.Remotes.PlayRoulette),
	PayDebt = getRemote(GameConfig.Remotes.PayDebt),
	RequestSync = getRemote(GameConfig.Remotes.RequestSync),

	-- Server -> Client
	StateSync = getRemote(GameConfig.Remotes.StateSync),
	Notify = getRemote(GameConfig.Remotes.Notify),
	CrimeAlert = getRemote(GameConfig.Remotes.CrimeAlert),
	WeaponFX = getRemote(GameConfig.Remotes.WeaponFX),
	BribeOffer = getRemote(GameConfig.Remotes.BribeOffer),
	PromptBribe = getRemote(GameConfig.Remotes.PromptBribe),
	RouletteResult = getRemote(GameConfig.Remotes.RouletteResult),
	OpenRoulette = getRemote(GameConfig.Remotes.OpenRoulette),
}

-- ============================================================================
-- THEME & HELPERS
-- ============================================================================

local THEME = {
	GlassBg = Color3.fromRGB(11, 14, 21),
	CardBg = Color3.fromRGB(20, 25, 36),
	CardHover = Color3.fromRGB(28, 35, 50),
	Stroke = Color3.fromRGB(62, 76, 102),
	TextPrimary = Color3.fromRGB(242, 246, 255),
	TextMuted = Color3.fromRGB(148, 162, 188),
	Emerald = Color3.fromRGB(46, 213, 115),
	Amber = Color3.fromRGB(255, 184, 46),
	Gold = Color3.fromRGB(255, 214, 74),
	Crimson = Color3.fromRGB(235, 64, 78),
	RoyalBlue = Color3.fromRGB(56, 132, 255),
	Slate = Color3.fromRGB(108, 122, 146),
	Cyan = Color3.fromRGB(56, 210, 240),
	StarInactive = Color3.fromRGB(50, 58, 74),
	CasinoBlack = Color3.fromRGB(26, 30, 40),
}

local function formatCash(amount: number?): string
	local n = math.floor(tonumber(amount) or 0)
	local sign = ""
	if n < 0 then
		sign = "-"
		n = -n
	end
	local formatted = tostring(n)
	while true do
		local updated, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = updated
		if count == 0 then
			break
		end
	end
	return sign .. "$" .. formatted
end

local function addCorner(parent: GuiObject, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function addStroke(parent: GuiObject, color: Color3?, thickness: number?, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or THEME.Stroke
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0.45
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addPadding(parent: GuiObject, top: number, right: number, bottom: number, left: number): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, top)
	p.PaddingRight = UDim.new(0, right)
	p.PaddingBottom = UDim.new(0, bottom)
	p.PaddingLeft = UDim.new(0, left)
	p.Parent = parent
	return p
end

local function makeLabel(props: {
	Name: string?,
	Parent: Instance,
	Text: string?,
	Font: Enum.Font?,
	TextSize: number?,
	TextColor3: Color3?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	TextXAlignment: Enum.TextXAlignment?,
	TextYAlignment: Enum.TextYAlignment?,
	TextWrapped: boolean?,
	BackgroundTransparency: number?,
	BackgroundColor3: Color3?,
	LayoutOrder: number?,
	ZIndex: number?,
}): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = props.Name or "Label"
	lbl.Text = props.Text or ""
	lbl.Font = props.Font or Enum.Font.GothamMedium
	lbl.TextSize = props.TextSize or 14
	lbl.TextColor3 = props.TextColor3 or THEME.TextPrimary
	lbl.Size = props.Size or UDim2.new(1, 0, 0, 20)
	lbl.Position = props.Position or UDim2.new(0, 0, 0, 0)
	lbl.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	lbl.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	lbl.TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Center
	lbl.TextWrapped = props.TextWrapped or false
	lbl.BackgroundTransparency = props.BackgroundTransparency ~= nil and props.BackgroundTransparency or 1
	if props.BackgroundColor3 then
		lbl.BackgroundColor3 = props.BackgroundColor3
	end
	lbl.BorderSizePixel = 0
	if props.LayoutOrder then
		lbl.LayoutOrder = props.LayoutOrder
	end
	if props.ZIndex then
		lbl.ZIndex = props.ZIndex
	end
	lbl.Parent = props.Parent
	return lbl
end

local function makeButton(props: {
	Name: string?,
	Parent: Instance,
	Text: string?,
	Font: Enum.Font?,
	TextSize: number?,
	TextColor3: Color3?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	BackgroundColor3: Color3?,
	BackgroundTransparency: number?,
	LayoutOrder: number?,
	CornerRadius: number?,
	StrokeColor: Color3?,
	ZIndex: number?,
}): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = props.Name or "Button"
	btn.Text = props.Text or ""
	btn.Font = props.Font or Enum.Font.GothamBold
	btn.TextSize = props.TextSize or 13
	btn.TextColor3 = props.TextColor3 or THEME.TextPrimary
	btn.Size = props.Size or UDim2.fromOffset(100, 32)
	btn.Position = props.Position or UDim2.new(0, 0, 0, 0)
	btn.AnchorPoint = props.AnchorPoint or Vector2.new(0, 0)
	btn.BackgroundColor3 = props.BackgroundColor3 or THEME.CardBg
	btn.BackgroundTransparency = props.BackgroundTransparency ~= nil and props.BackgroundTransparency or 0.1
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	if props.LayoutOrder then
		btn.LayoutOrder = props.LayoutOrder
	end
	if props.ZIndex then
		btn.ZIndex = props.ZIndex
	end
	addCorner(btn, props.CornerRadius or 8)
	addStroke(btn, props.StrokeColor or THEME.Stroke, 1, 0.45)
	btn.Parent = props.Parent
	return btn
end

-- ============================================================================
-- PROCEDURAL UI & ACTION AUDIO FEEDBACK (SAFE SILENT FALLBACK)
-- ============================================================================

local SOUNDS = {
	WeaponFire = "rbxassetid://131070686",     -- Crisp gunshot pop
	TaserZap = "rbxassetid://12222200",        -- Electric snap
	CashChime = "rbxassetid://131072992",      -- Cash register / loot sold chime
	Purchase = "rbxassetid://12221967",        -- Clean UI confirmation click/chime
	RouletteSpin = "rbxassetid://12221976",    -- Mechanical wheel tick
	RouletteWin = "rbxassetid://12222253",     -- Victory jackpot chime
	RouletteBust = "rbxassetid://12222046",    -- Low bust thud
	CrimePing = "rbxassetid://138081500",      -- Tactical dispatch alert ping
}

local function playLocalSound(soundId: string, volume: number?, pitch: number?)
	pcall(function()
		local snd = Instance.new("Sound")
		snd.Name = "RobRunSFX"
		snd.SoundId = soundId
		snd.Volume = math.clamp(volume or 0.45, 0, 1.5)
		snd.PlaybackSpeed = math.clamp(pitch or 1.0, 0.4, 2.5)
		snd.PlayOnRemove = false
		snd.Parent = SoundService
		snd:Play()
		Debris:AddItem(snd, 2.5)
	end)
end

-- ============================================================================
-- CLIENT STATE
-- ============================================================================

local playerState: { [string]: any } = {
	BankCash = GameConfig.StartingData.BankCash,
	PocketCash = GameConfig.StartingData.PocketCash,
	Debt = GameConfig.StartingData.Debt,
	BagValue = GameConfig.StartingData.BagValue,
	BagItems = {},
	BagCapacity = GameConfig.StartingData.BagCapacity,
	BagTier = GameConfig.StartingData.BagTier,
	WantedLevel = GameConfig.StartingData.WantedLevel,
	Role = GameConfig.StartingData.Role,
	MaskOn = GameConfig.StartingData.MaskOn,
	Surrendered = GameConfig.StartingData.Surrendered,
	EquippedWeapon = "",
	OwnedItems = {
		StarterBag = true,
		RentalCar = true,
	},
	OwnedHideout = "",
}

local stamina = 100
local maxStamina = 100
local isSprinting = false
local isCrouching = false
local perfTierIndex = 1 -- 1 = HIGH, 2 = MEDIUM, 3 = POTATO
local gpsEnabled = false

-- Modal states
local shopOpen = false
local inventoryOpen = false
local rouletteOpen = false
local selectedShopCategory = "All"

-- Roulette state
local selectedRouletteBet = 250
local rouletteSpinning = false
local rouletteSpinToken = 0

-- Bribe modal state
local activePromptCopId: number? = nil
local activePromptMaxCash: number = 0
local activeOfferCriminalId: number? = nil

-- Weapon state
type WeaponDef = {
	Id: string,
	Name: string,
	Damage: number,
	FireRate: number,
	MagSize: number,
	Range: number,
	Auto: boolean?,
	Recoil: number?,
}

local equippedSlot: number = 0 -- 0 = Unarmed, 1 = Slot 1, 2 = Slot 2
local weaponSlots: { [number]: WeaponDef? } = { [1] = nil, [2] = nil }
local ammoByWeapon: { [string]: number } = {}
local isReloading = false
local reloadEndTime = 0
local lastFireTime = 0
local mouseButtonDown = false
local lastSyncedWeaponId: string? = nil

-- ============================================================================
-- ROOT SCREEN GUI
-- ============================================================================

local existingGui = PlayerGui:FindFirstChild("RobRunHUD")
if existingGui then
	existingGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RobRunHUD"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

-- ============================================================================
-- 1. TOP-CENTER DISTRICT & SAFE ZONE BANNER
-- ============================================================================

local districtBanner = Instance.new("Frame")
districtBanner.Name = "DistrictBanner"
districtBanner.Size = UDim2.fromOffset(386, 34)
districtBanner.Position = UDim2.new(0.5, 0, 0, 10)
districtBanner.AnchorPoint = Vector2.new(0.5, 0)
districtBanner.BackgroundColor3 = THEME.GlassBg
districtBanner.BackgroundTransparency = 0.14
districtBanner.BorderSizePixel = 0
districtBanner.Parent = ScreenGui
addCorner(districtBanner, 10)
local districtStroke = addStroke(districtBanner, THEME.Stroke, 1.2, 0.3)
addPadding(districtBanner, 4, 12, 4, 12)

local districtLayout = Instance.new("UIListLayout")
districtLayout.FillDirection = Enum.FillDirection.Horizontal
districtLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
districtLayout.VerticalAlignment = Enum.VerticalAlignment.Center
districtLayout.Padding = UDim.new(0, 8)
districtLayout.Parent = districtBanner

local districtDot = Instance.new("Frame")
districtDot.Name = "ZoneDot"
districtDot.Size = UDim2.fromOffset(8, 8)
districtDot.BackgroundColor3 = THEME.Cyan
districtDot.BorderSizePixel = 0
districtDot.LayoutOrder = 1
districtDot.Parent = districtBanner
addCorner(districtDot, 4)

local districtLabel = makeLabel({
	Name = "DistrictText",
	Parent = districtBanner,
	Text = "LOOTY BAY // DOWNTOWN",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(0, 210, 1, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 2,
})
districtLabel.AutomaticSize = Enum.AutomaticSize.X

local safeZoneBadge = makeLabel({
	Name = "SafeZoneBadge",
	Parent = districtBanner,
	Text = "SAFE ZONE",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = Color3.fromRGB(10, 24, 16),
	BackgroundColor3 = THEME.Emerald,
	BackgroundTransparency = 0,
	Size = UDim2.fromOffset(78, 20),
	TextXAlignment = Enum.TextXAlignment.Center,
	LayoutOrder = 3,
})
safeZoneBadge.Visible = false
addCorner(safeZoneBadge, 5)

local lastDistrictText = ""
local lastSafeZoneState: boolean? = nil

local function updateDistrictBanner(pos: Vector3)
	local name, isSafe = GameConfig.GetDistrictName(pos)
	if name == lastDistrictText and isSafe == lastSafeZoneState then
		return
	end
	lastDistrictText = name
	lastSafeZoneState = isSafe

	if isSafe then
		districtLabel.Text = name .. "  •"
		districtLabel.TextColor3 = THEME.Emerald
		districtDot.BackgroundColor3 = THEME.Emerald
		districtStroke.Color = THEME.Emerald
		safeZoneBadge.Visible = true
	else
		districtLabel.Text = name
		districtLabel.TextColor3 = THEME.TextPrimary
		districtDot.BackgroundColor3 = THEME.Cyan
		districtStroke.Color = THEME.Stroke
		safeZoneBadge.Visible = false
	end
end

-- ============================================================================
-- 2. TOP-LEFT STATUS PANEL (WITH $1M DEBT TRACKER)
-- ============================================================================

local statusPanel = Instance.new("Frame")
statusPanel.Name = "StatusPanel"
statusPanel.Size = UDim2.fromOffset(296, 206)
statusPanel.Position = UDim2.fromOffset(16, 16)
statusPanel.BackgroundColor3 = THEME.GlassBg
statusPanel.BackgroundTransparency = 0.14
statusPanel.BorderSizePixel = 0
statusPanel.Parent = ScreenGui
addCorner(statusPanel, 12)
addStroke(statusPanel, THEME.Stroke, 1.2, 0.35)
addPadding(statusPanel, 10, 12, 10, 12)

-- Accent stripe on left
local accentStripe = Instance.new("Frame")
accentStripe.Name = "AccentStripe"
accentStripe.Size = UDim2.new(0, 3, 1, -4)
accentStripe.Position = UDim2.new(0, -12, 0, 2)
accentStripe.BackgroundColor3 = THEME.Cyan
accentStripe.BorderSizePixel = 0
accentStripe.Parent = statusPanel
addCorner(accentStripe, 2)

-- Header row: Badge + FPS Mode indicator
local headerRow = Instance.new("Frame")
headerRow.Name = "HeaderRow"
headerRow.Size = UDim2.new(1, 0, 0, 20)
headerRow.BackgroundTransparency = 1
headerRow.Parent = statusPanel

makeLabel({
	Name = "GameBadge",
	Parent = headerRow,
	Text = "ROB RUN // LOOTY BAY",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Cyan,
	Size = UDim2.new(0.66, 0, 1, 0),
})

local fpsBadge = makeLabel({
	Name = "FpsBadge",
	Parent = headerRow,
	Text = "FPS MODE: ON",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = Color3.fromRGB(14, 24, 18),
	BackgroundColor3 = THEME.Emerald,
	BackgroundTransparency = 0,
	Size = UDim2.fromOffset(86, 18),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	TextXAlignment = Enum.TextXAlignment.Center,
})
fpsBadge.Visible = false
addCorner(fpsBadge, 5)

-- Role Pill + Wanted Stars row
local roleWantedRow = Instance.new("Frame")
roleWantedRow.Name = "RoleWantedRow"
roleWantedRow.Size = UDim2.new(1, 0, 0, 26)
roleWantedRow.Position = UDim2.fromOffset(0, 24)
roleWantedRow.BackgroundTransparency = 1
roleWantedRow.Parent = statusPanel

local rolePill = makeLabel({
	Name = "RolePill",
	Parent = roleWantedRow,
	Text = "CITIZEN",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.TextPrimary,
	BackgroundColor3 = THEME.Slate,
	BackgroundTransparency = 0.15,
	Size = UDim2.fromOffset(146, 24),
	Position = UDim2.new(0, 0, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5),
	TextXAlignment = Enum.TextXAlignment.Center,
})
addCorner(rolePill, 6)
local rolePillStroke = addStroke(rolePill, THEME.Slate, 1, 0.2)

local starsFrame = Instance.new("Frame")
starsFrame.Name = "WantedStars"
starsFrame.Size = UDim2.fromOffset(112, 24)
starsFrame.Position = UDim2.new(1, 0, 0.5, 0)
starsFrame.AnchorPoint = Vector2.new(1, 0.5)
starsFrame.BackgroundTransparency = 1
starsFrame.Parent = roleWantedRow

local starsLayout = Instance.new("UIListLayout")
starsLayout.FillDirection = Enum.FillDirection.Horizontal
starsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
starsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
starsLayout.Padding = UDim.new(0, 2)
starsLayout.Parent = starsFrame

local starLabels: { TextLabel } = {}
for i = 1, 5 do
	local star = makeLabel({
		Name = "Star" .. tostring(i),
		Parent = starsFrame,
		Text = "★",
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextColor3 = THEME.StarInactive,
		Size = UDim2.fromOffset(20, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		LayoutOrder = i,
	})
	starLabels[i] = star
end

-- Bank & Pocket Cash Row
local cashRow = Instance.new("Frame")
cashRow.Name = "CashRow"
cashRow.Size = UDim2.new(1, 0, 0, 44)
cashRow.Position = UDim2.fromOffset(0, 56)
cashRow.BackgroundTransparency = 1
cashRow.Parent = statusPanel

local function createCashCard(name: string, titleText: string, accent: Color3, xScale: number, xOffset: number): TextLabel
	local card = Instance.new("Frame")
	card.Name = name
	card.Size = UDim2.new(0.485, 0, 1, 0)
	card.Position = UDim2.new(xScale, xOffset, 0, 0)
	card.BackgroundColor3 = THEME.CardBg
	card.BackgroundTransparency = 0.15
	card.BorderSizePixel = 0
	card.Parent = cashRow
	addCorner(card, 8)
	addStroke(card, accent, 1, 0.65)
	addPadding(card, 4, 8, 4, 8)

	makeLabel({
		Name = "Title",
		Parent = card,
		Text = titleText,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = THEME.TextMuted,
		Size = UDim2.new(1, 0, 0, 14),
	})

	local val = makeLabel({
		Name = "Value",
		Parent = card,
		Text = "$0",
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = accent,
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 15),
	})
	return val
end

local bankValueLabel = createCashCard("BankCard", "BANK", THEME.Emerald, 0, 0)
local pocketValueLabel = createCashCard("PocketCard", "POCKET", THEME.Amber, 0.515, 0)

-- Duffel Bag Capacity Bar
local bagContainer = Instance.new("Frame")
bagContainer.Name = "BagContainer"
bagContainer.Size = UDim2.new(1, 0, 0, 38)
bagContainer.Position = UDim2.fromOffset(0, 106)
bagContainer.BackgroundTransparency = 1
bagContainer.Parent = statusPanel

local bagTextLabel = makeLabel({
	Name = "BagLabel",
	Parent = bagContainer,
	Text = "DUFFEL BAG: $0 / $2,500",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(1, 0, 0, 16),
})

local bagBarBg = Instance.new("Frame")
bagBarBg.Name = "BagBarBg"
bagBarBg.Size = UDim2.new(1, 0, 0, 12)
bagBarBg.Position = UDim2.fromOffset(0, 20)
bagBarBg.BackgroundColor3 = THEME.CardBg
bagBarBg.BorderSizePixel = 0
bagBarBg.ClipsDescendants = true
bagBarBg.Parent = bagContainer
addCorner(bagBarBg, 6)
addStroke(bagBarBg, THEME.Stroke, 1, 0.5)

local bagBarFill = Instance.new("Frame")
bagBarFill.Name = "Fill"
bagBarFill.Size = UDim2.new(0, 0, 1, 0)
bagBarFill.BackgroundColor3 = THEME.Cyan
bagBarFill.BorderSizePixel = 0
bagBarFill.Parent = bagBarBg
addCorner(bagBarFill, 6)

-- Lenny's $1M Debt Tracker Line
local debtFrame = Instance.new("Frame")
debtFrame.Name = "DebtRow"
debtFrame.Size = UDim2.new(1, 0, 0, 26)
debtFrame.Position = UDim2.fromOffset(0, 154)
debtFrame.BackgroundColor3 = THEME.CardBg
debtFrame.BackgroundTransparency = 0.2
debtFrame.BorderSizePixel = 0
debtFrame.Parent = statusPanel
addCorner(debtFrame, 7)
local debtStroke = addStroke(debtFrame, THEME.Crimson, 1, 0.5)
addPadding(debtFrame, 0, 8, 0, 8)

makeLabel({
	Name = "DebtTag",
	Parent = debtFrame,
	Text = "LENNY'S DEBT",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(0.42, 0, 1, 0),
})

local debtValueLabel = makeLabel({
	Name = "DebtValue",
	Parent = debtFrame,
	Text = "DEBT: $1,000,000",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Crimson,
	Size = UDim2.new(0.58, 0, 1, 0),
	Position = UDim2.new(0.42, 0, 0, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
})

-- ============================================================================
-- 2B. TOP-RIGHT 2D TACTICAL MINIMAP / RADAR (170x170) & LIVE FPS PILL
-- ============================================================================

local RADAR_MIN_X = -410
local RADAR_MAX_X = 195
local RADAR_MIN_Z = -175
local RADAR_MAX_Z = 175
local RADAR_SPAN_X = RADAR_MAX_X - RADAR_MIN_X
local RADAR_SPAN_Z = RADAR_MAX_Z - RADAR_MIN_Z

local function worldToRadar(x: number, z: number): (number, number)
	local u = math.clamp((x - RADAR_MIN_X) / RADAR_SPAN_X, 0, 1)
	local v = math.clamp((z - RADAR_MIN_Z) / RADAR_SPAN_Z, 0, 1)
	return u, v
end

local radarFrame = Instance.new("Frame")
radarFrame.Name = "TacticalRadar"
radarFrame.Size = UDim2.fromOffset(170, 170)
radarFrame.Position = UDim2.new(1, -16, 0, 16)
radarFrame.AnchorPoint = Vector2.new(1, 0)
radarFrame.BackgroundColor3 = THEME.GlassBg
radarFrame.BackgroundTransparency = 0.08
radarFrame.BorderSizePixel = 0
radarFrame.ClipsDescendants = true
radarFrame.Parent = ScreenGui
addCorner(radarFrame, 10)
addStroke(radarFrame, THEME.Stroke, 1.3, 0.3)

local radarHeader = Instance.new("Frame")
radarHeader.Name = "Header"
radarHeader.Size = UDim2.new(1, 0, 0, 20)
radarHeader.BackgroundColor3 = Color3.fromRGB(13, 19, 30)
radarHeader.BackgroundTransparency = 0.05
radarHeader.BorderSizePixel = 0
radarHeader.ZIndex = 5
radarHeader.Parent = radarFrame

makeLabel({
	Name = "RadarTitle",
	Parent = radarHeader,
	Text = "LOOTY BAY RADAR",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.Cyan,
	Size = UDim2.new(1, -24, 1, 0),
	Position = UDim2.fromOffset(8, 0),
	ZIndex = 6,
})

makeLabel({
	Name = "NorthTag",
	Parent = radarHeader,
	Text = "N",
	Font = Enum.Font.GothamBold,
	TextSize = 9,
	TextColor3 = THEME.Gold,
	Size = UDim2.fromOffset(14, 14),
	Position = UDim2.new(1, -6, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 6,
})

local radarCanvas = Instance.new("Frame")
radarCanvas.Name = "RadarCanvas"
radarCanvas.Size = UDim2.new(1, 0, 1, -20)
radarCanvas.Position = UDim2.fromOffset(0, 20)
radarCanvas.BackgroundColor3 = Color3.fromRGB(9, 18, 32)
radarCanvas.BackgroundTransparency = 0
radarCanvas.BorderSizePixel = 0
radarCanvas.ClipsDescendants = true
radarCanvas.ZIndex = 1
radarCanvas.Parent = radarFrame

local function addRadarRect(
	name: string,
	x1: number,
	z1: number,
	x2: number,
	z2: number,
	color: Color3,
	transparency: number,
	zIndex: number,
	cornerRadius: number?,
	strokeColor: Color3?
): Frame
	local u1, v1 = worldToRadar(x1, z1)
	local u2, v2 = worldToRadar(x2, z2)
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromScale(u1, v1)
	f.Size = UDim2.fromScale(math.max(0.008, u2 - u1), math.max(0.008, v2 - v1))
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.ZIndex = zIndex
	f.Parent = radarCanvas
	if cornerRadius and cornerRadius > 0 then
		addCorner(f, cornerRadius)
	end
	if strokeColor then
		addStroke(f, strokeColor, 1, 0.55)
	end
	return f
end

-- Static Map Shapes: Sandy Desert Hub, Highway Bridge, Looty Bay Island
addRadarRect(
	"DesertHub",
	-395, -115, -215, 115,
	Color3.fromRGB(162, 130, 84), 0.30, 2, 4, Color3.fromRGB(205, 170, 118)
)
addRadarRect(
	"HighwayBridge",
	-215, -10, -175, 10,
	Color3.fromRGB(110, 122, 140), 0.12, 3, 1, nil
)
addRadarRect(
	"LootyBayIsland",
	-175, -165, 175, 165,
	Color3.fromRGB(30, 42, 62), 0.12, 2, 6, Color3.fromRGB(72, 98, 134)
)

-- Main Avenue Lines (Z=0, Z=-85, Z=82, X=0, X=-95, X=90)
local function addRadarRoadH(name: string, x1: number, x2: number, z: number, thicknessPx: number)
	local u1, v = worldToRadar(x1, z)
	local u2, _ = worldToRadar(x2, z)
	local line = Instance.new("Frame")
	line.Name = name
	line.Position = UDim2.fromScale(u1, v)
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.Size = UDim2.new(math.max(0.01, u2 - u1), 0, 0, thicknessPx)
	line.BackgroundColor3 = Color3.fromRGB(92, 108, 134)
	line.BackgroundTransparency = 0.25
	line.BorderSizePixel = 0
	line.ZIndex = 4
	line.Parent = radarCanvas
end

local function addRadarRoadV(name: string, x: number, z1: number, z2: number, thicknessPx: number)
	local u, v1 = worldToRadar(x, z1)
	local _, v2 = worldToRadar(x, z2)
	local line = Instance.new("Frame")
	line.Name = name
	line.Position = UDim2.fromScale(u, v1)
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Size = UDim2.new(0, thicknessPx, math.max(0.01, v2 - v1), 0)
	line.BackgroundColor3 = Color3.fromRGB(92, 108, 134)
	line.BackgroundTransparency = 0.25
	line.BorderSizePixel = 0
	line.ZIndex = 4
	line.Parent = radarCanvas
end

addRadarRoadH("MainBlvd_Z0", -395, 175, 0, 2)
addRadarRoadH("NorthAve_Zn85", -175, 175, -85, 1)
addRadarRoadH("SouthAve_Z82", -175, 175, 82, 1)
addRadarRoadV("CenterAve_X0", 0, -165, 165, 2)
addRadarRoadV("WestAve_Xn95", -95, -165, 165, 1)
addRadarRoadV("EastAve_X90", 90, -165, 165, 1)

-- Color-Coded Landmark Dots + 2-Letter Tags
local radarLandmarks: { { Tag: string, X: number, Z: number, Color: Color3 } } = {
	{ Tag = "LM", X = -320, Z = -55, Color = Color3.fromRGB(244, 114, 182) }, -- Lenny's Motel (rose)
	{ Tag = "BK", X = 0, Z = -126, Color = THEME.Gold },                      -- Central Bank (gold)
	{ Tag = "PD", X = 134, Z = -28, Color = THEME.RoyalBlue },                -- LBPD (blue)
	{ Tag = "DK", X = 134, Z = 136, Color = THEME.Emerald },                  -- Docks Fence (green)
	{ Tag = "JW", X = 46, Z = -36, Color = THEME.Cyan },                      -- Jewelry (cyan)
	{ Tag = "GH", X = -42, Z = 118, Color = Color3.fromRGB(254, 243, 199) },  -- Grand Hotel (cream)
	{ Tag = "AG", X = 132, Z = -108, Color = Color3.fromRGB(244, 63, 94) },   -- Art Gallery (pink)
}

for _, lm in ipairs(radarLandmarks) do
	local u, v = worldToRadar(lm.X, lm.Z)
	local dot = Instance.new("Frame")
	dot.Name = "LM_" .. lm.Tag
	dot.Size = UDim2.fromOffset(6, 6)
	dot.Position = UDim2.fromScale(u, v)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = lm.Color
	dot.BorderSizePixel = 0
	dot.ZIndex = 7
	dot.Parent = radarCanvas
	addCorner(dot, 3)

	local tag = makeLabel({
		Name = "Tag_" .. lm.Tag,
		Parent = radarCanvas,
		Text = lm.Tag,
		Font = Enum.Font.GothamBold,
		TextSize = 8,
		TextColor3 = lm.Color,
		Size = UDim2.fromOffset(18, 10),
		Position = UDim2.new(u, 0, v, -8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 8,
	})
	tag.TextStrokeTransparency = 0.25
	tag.TextStrokeColor3 = Color3.fromRGB(6, 10, 18)
end

-- Live Player Arrow (▲ rotates to match facing direction)
local playerRadarArrow = makeLabel({
	Name = "PlayerArrow",
	Parent = radarCanvas,
	Text = "▲",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Size = UDim2.fromOffset(16, 16),
	Position = UDim2.fromScale(0.5, 0.5),
	AnchorPoint = Vector2.new(0.5, 0.5),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 12,
})
playerRadarArrow.TextStrokeTransparency = 0.15
playerRadarArrow.TextStrokeColor3 = THEME.Cyan

-- Live Pulsing Red Crime Blips on Radar
type RadarCrimeBlip = {
	Core: Frame,
	Halo: Frame,
	ExpiresAt: number,
}
local radarCrimeBlips: { RadarCrimeBlip } = {}

local function addRadarCrimeBlip(pos: Vector3, duration: number)
	local u, v = worldToRadar(pos.X, pos.Z)
	local halo = Instance.new("Frame")
	halo.Name = "CrimeHalo"
	halo.Size = UDim2.fromOffset(14, 14)
	halo.Position = UDim2.fromScale(u, v)
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.BackgroundColor3 = THEME.Crimson
	halo.BackgroundTransparency = 0.45
	halo.BorderSizePixel = 0
	halo.ZIndex = 9
	halo.Parent = radarCanvas
	addCorner(halo, 7)

	local core = Instance.new("Frame")
	core.Name = "CrimeDot"
	core.Size = UDim2.fromOffset(6, 6)
	core.Position = UDim2.fromScale(u, v)
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.BackgroundColor3 = Color3.fromRGB(255, 80, 92)
	core.BorderSizePixel = 0
	core.ZIndex = 10
	core.Parent = radarCanvas
	addCorner(core, 3)

	table.insert(radarCrimeBlips, {
		Core = core,
		Halo = halo,
		ExpiresAt = os.clock() + math.max(2, duration),
	})
end

-- Compact Live FPS Counter + Graphics Preset Pill (directly under Minimap)
local fpsCounterBtn = makeButton({
	Name = "FpsCounterPill",
	Parent = ScreenGui,
	Text = "",
	Size = UDim2.fromOffset(170, 26),
	Position = UDim2.new(1, -16, 0, 192),
	AnchorPoint = Vector2.new(1, 0),
	BackgroundColor3 = THEME.GlassBg,
	BackgroundTransparency = 0.12,
	CornerRadius = 8,
	StrokeColor = THEME.Stroke,
})
addPadding(fpsCounterBtn, 0, 8, 0, 8)

local fpsCounterLabel = makeLabel({
	Name = "FpsText",
	Parent = fpsCounterBtn,
	Text = "FPS: 60",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.Emerald,
	Size = UDim2.new(0.52, 0, 1, 0),
	TextXAlignment = Enum.TextXAlignment.Left,
})

local gfxTierLabel = makeLabel({
	Name = "TierText",
	Parent = fpsCounterBtn,
	Text = "[P] HIGH",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.Cyan,
	Size = UDim2.new(0.48, 0, 1, 0),
	Position = UDim2.new(0.52, 0, 0, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
})

-- ============================================================================
-- 3. BOTTOM-LEFT MOVEMENT & ACTION BAR
-- ============================================================================

local bottomLeftContainer = Instance.new("Frame")
bottomLeftContainer.Name = "BottomLeftControls"
bottomLeftContainer.Size = UDim2.fromOffset(820, 74)
bottomLeftContainer.Position = UDim2.new(0, 16, 1, -16)
bottomLeftContainer.AnchorPoint = Vector2.new(0, 1)
bottomLeftContainer.BackgroundTransparency = 1
bottomLeftContainer.Parent = ScreenGui

-- Stamina Bar
local staminaWrapper = Instance.new("Frame")
staminaWrapper.Name = "StaminaWrapper"
staminaWrapper.Size = UDim2.fromOffset(250, 26)
staminaWrapper.Position = UDim2.fromOffset(0, 0)
staminaWrapper.BackgroundColor3 = THEME.GlassBg
staminaWrapper.BackgroundTransparency = 0.16
staminaWrapper.BorderSizePixel = 0
staminaWrapper.Parent = bottomLeftContainer
addCorner(staminaWrapper, 8)
addStroke(staminaWrapper, THEME.Stroke, 1, 0.45)
addPadding(staminaWrapper, 4, 8, 4, 8)

makeLabel({
	Name = "StaminaText",
	Parent = staminaWrapper,
	Text = "STAMINA  [SHIFT]",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.fromOffset(96, 18),
})

local staminaBarBg = Instance.new("Frame")
staminaBarBg.Name = "StaminaBarBg"
staminaBarBg.Size = UDim2.new(1, -102, 0, 8)
staminaBarBg.Position = UDim2.new(0, 102, 0.5, 0)
staminaBarBg.AnchorPoint = Vector2.new(0, 0.5)
staminaBarBg.BackgroundColor3 = THEME.CardBg
staminaBarBg.BorderSizePixel = 0
staminaBarBg.ClipsDescendants = true
staminaBarBg.Parent = staminaWrapper
addCorner(staminaBarBg, 4)

local staminaBarFill = Instance.new("Frame")
staminaBarFill.Name = "Fill"
staminaBarFill.Size = UDim2.new(1, 0, 1, 0)
staminaBarFill.BackgroundColor3 = THEME.Cyan
staminaBarFill.BorderSizePixel = 0
staminaBarFill.Parent = staminaBarBg
addCorner(staminaBarFill, 4)

-- Keybind Pill Bar
local keybindBar = Instance.new("Frame")
keybindBar.Name = "KeybindBar"
keybindBar.Size = UDim2.new(1, 0, 0, 36)
keybindBar.Position = UDim2.fromOffset(0, 34)
keybindBar.BackgroundTransparency = 1
keybindBar.Parent = bottomLeftContainer

local keybindLayout = Instance.new("UIListLayout")
keybindLayout.FillDirection = Enum.FillDirection.Horizontal
keybindLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
keybindLayout.VerticalAlignment = Enum.VerticalAlignment.Center
keybindLayout.Padding = UDim.new(0, 5)
keybindLayout.Parent = keybindBar

local function createKeybindPill(name: string, text: string, width: number, order: number): TextButton
	return makeButton({
		Name = name,
		Parent = keybindBar,
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = THEME.TextPrimary,
		Size = UDim2.fromOffset(width, 32),
		BackgroundColor3 = THEME.GlassBg,
		BackgroundTransparency = 0.14,
		LayoutOrder = order,
		CornerRadius = 8,
		StrokeColor = THEME.Stroke,
	})
end

local inventoryPill = createKeybindPill("InventoryPill", "[Tab] Bag", 76, 1)
local shopPill = createKeybindPill("ShopPill", "[B] Market", 82, 2)
local gpsPill = createKeybindPill("GpsPill", "[G] GPS: OFF", 88, 3)
local maskPill = createKeybindPill("MaskPill", "[M] Mask: OFF", 96, 4)
local crouchPill = createKeybindPill("CrouchPill", "[C] Crouch", 76, 5)
local surrenderPill = createKeybindPill("SurrenderPill", "[X] Surrender", 90, 6)
local weaponPill = createKeybindPill("WeaponPill", "[1/2/Q] Gun", 86, 7)
local sirenPill = createKeybindPill("SirenPill", "[H] Siren", 70, 8)
sirenPill.Visible = false
local fpsPill = createKeybindPill("FpsPill", "[P] HIGH", 78, 9)

-- ============================================================================
-- 4. TOP-CENTER NOTIFICATION & TOAST FEED (BELOW DISTRICT BANNER)
-- ============================================================================

local toastContainer = Instance.new("Frame")
toastContainer.Name = "ToastFeed"
toastContainer.Size = UDim2.fromOffset(390, 280)
toastContainer.Position = UDim2.new(0.5, 0, 0, 52)
toastContainer.AnchorPoint = Vector2.new(0.5, 0)
toastContainer.BackgroundTransparency = 1
toastContainer.Parent = ScreenGui

local toastLayout = Instance.new("UIListLayout")
toastLayout.FillDirection = Enum.FillDirection.Vertical
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
toastLayout.Padding = UDim.new(0, 8)
toastLayout.Parent = toastContainer

local activeToasts: { Frame } = {}

local function getToastColor(kind: string?): Color3
	local k = string.lower(kind or "info")
	if k == "success" then
		return THEME.Emerald
	elseif k == "warning" then
		return THEME.Amber
	elseif k == "danger" or k == "error" or k == "crime" then
		return THEME.Crimson
	end
	return THEME.Cyan
end

local function showToast(title: string, message: string, kind: string?, duration: number?)
	if #activeToasts >= 4 then
		local oldest = table.remove(activeToasts, 1)
		if oldest and oldest.Parent then
			oldest:Destroy()
		end
	end

	local accent = getToastColor(kind)
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.Size = UDim2.new(1, 0, 0, 56)
	toast.BackgroundColor3 = THEME.GlassBg
	toast.BackgroundTransparency = 0.08
	toast.BorderSizePixel = 0
	toast.ClipsDescendants = true
	toast.Parent = toastContainer
	addCorner(toast, 10)
	addStroke(toast, accent, 1.2, 0.3)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 4, 1, 0)
	bar.BackgroundColor3 = accent
	bar.BorderSizePixel = 0
	bar.Parent = toast

	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -18, 1, -8)
	content.Position = UDim2.fromOffset(12, 4)
	content.BackgroundTransparency = 1
	content.Parent = toast

	makeLabel({
		Name = "Title",
		Parent = content,
		Text = string.upper(title ~= "" and title or "NOTICE"),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = accent,
		Size = UDim2.new(1, 0, 0, 16),
	})

	local msgLabel = makeLabel({
		Name = "Message",
		Parent = content,
		Text = message,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = THEME.TextPrimary,
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 16),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})

	if #message > 58 then
		toast.Size = UDim2.new(1, 0, 0, 72)
		msgLabel.Size = UDim2.new(1, 0, 0, 46)
	end

	table.insert(activeToasts, toast)

	toast.BackgroundTransparency = 1
	TweenService:Create(toast, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0.08,
	}):Play()

	local life = duration or 4.5
	task.delay(life, function()
		if not toast.Parent then
			return
		end
		local idx = table.find(activeToasts, toast)
		if idx then
			table.remove(activeToasts, idx)
		end
		local fadeOut = TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
		})
		fadeOut:Play()
		fadeOut.Completed:Connect(function()
			if toast.Parent then
				toast:Destroy()
			end
		end)
	end)
end

-- ============================================================================
-- 5. ZERO-CLUTTER 3D WAYPOINTS (ACTIVE CRIME ALERTS + OPTIONAL [G] GPS PINS)
-- ============================================================================

local function getWaypointsFolder(): Folder
	local cam = Workspace.CurrentCamera
	local parent: Instance = cam or Workspace
	local folder = parent:FindFirstChild("RobRunWaypoints")
	if folder and folder:IsA("Folder") then
		return folder
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "RobRunWaypoints"
	newFolder.Parent = parent
	return newFolder
end

type WaypointEntry = {
	Part: Part,
	DistanceLabel: TextLabel,
	PulseDot: Frame?,
	Billboard: BillboardGui,
	IsLandmark: boolean,
	ExpiresAt: number?,
}

local activeWaypoints: { WaypointEntry } = {}

local function createWaypointMarker(
	title: string,
	position: Vector3,
	accentColor: Color3,
	isLandmark: boolean,
	duration: number?
): WaypointEntry
	local folder = getWaypointsFolder()
	local anchor = Instance.new("Part")
	anchor.Name = (isLandmark and "Landmark_" or "Crime_") .. title
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = position + Vector3.new(0, isLandmark and 16 or 7, 0)
	anchor.Parent = folder

	local bb = Instance.new("BillboardGui")
	bb.Name = "WaypointGui"
	bb.Adornee = anchor
	bb.AlwaysOnTop = true
	bb.MaxDistance = isLandmark and 1800 or 2500
	bb.Size = isLandmark and UDim2.fromOffset(146, 36) or UDim2.fromOffset(224, 54)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	bb.Enabled = (not isLandmark) or gpsEnabled
	bb.Parent = anchor

	local container = Instance.new("Frame")
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = THEME.GlassBg
	container.BackgroundTransparency = isLandmark and 0.22 or 0.10
	container.BorderSizePixel = 0
	container.Parent = bb
	addCorner(container, isLandmark and 8 or 10)
	addStroke(container, accentColor, isLandmark and 1 or 1.6, isLandmark and 0.4 or 0.15)
	addPadding(container, 4, 8, 4, 8)

	local pulseDot: Frame? = nil
	local textLeftOffset = 0

	if not isLandmark then
		local dot = Instance.new("Frame")
		dot.Name = "SirenDot"
		dot.Size = UDim2.fromOffset(12, 12)
		dot.Position = UDim2.new(0, 2, 0.5, 0)
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.BackgroundColor3 = THEME.Crimson
		dot.BorderSizePixel = 0
		dot.Parent = container
		addCorner(dot, 6)
		pulseDot = dot
		textLeftOffset = 20
	end

	makeLabel({
		Name = "Title",
		Parent = container,
		Text = string.upper(title),
		Font = Enum.Font.GothamBold,
		TextSize = isLandmark and 10 or 12,
		TextColor3 = isLandmark and accentColor or THEME.TextPrimary,
		Size = UDim2.new(1, -textLeftOffset, 0, isLandmark and 14 or 22),
		Position = UDim2.fromOffset(textLeftOffset, 0),
		TextXAlignment = isLandmark and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		TextWrapped = true,
	})

	local distLabel = makeLabel({
		Name = "Distance",
		Parent = container,
		Text = "0m",
		Font = Enum.Font.GothamMedium,
		TextSize = isLandmark and 10 or 11,
		TextColor3 = isLandmark and THEME.TextMuted or THEME.Amber,
		Size = UDim2.new(1, -textLeftOffset, 0, 14),
		Position = UDim2.fromOffset(textLeftOffset, isLandmark and 14 or 26),
		TextXAlignment = isLandmark and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
	})

	local entry: WaypointEntry = {
		Part = anchor,
		DistanceLabel = distLabel,
		PulseDot = pulseDot,
		Billboard = bb,
		IsLandmark = isLandmark,
		ExpiresAt = duration and (os.clock() + duration) or nil,
	}
	table.insert(activeWaypoints, entry)
	return entry
end

type LandmarkSpec = {
	Label: string,
	Keywords: { string },
	Color: Color3,
	FallbackPos: Vector3,
	Entry: WaypointEntry?,
}

local landmarkSpecs: { LandmarkSpec } = {
	{
		Label = "LENNY'S MOTEL",
		Keywords = { "lenny", "motel" },
		Color = THEME.Emerald,
		FallbackPos = Vector3.new(-305, 12, 0),
		Entry = nil,
	},
	{
		Label = "CENTRAL BANK",
		Keywords = { "centralbank", "central bank", "bank" },
		Color = THEME.Gold,
		FallbackPos = Vector3.new(0, 18, -110),
		Entry = nil,
	},
	{
		Label = "LBPD",
		Keywords = { "lbpd", "police", "precinct" },
		Color = THEME.RoyalBlue,
		FallbackPos = Vector3.new(135, 14, 40),
		Entry = nil,
	},
	{
		Label = "DOCKS FENCE",
		Keywords = { "fence", "dock", "warehouse" },
		Color = THEME.Amber,
		FallbackPos = Vector3.new(120, 10, 130),
		Entry = nil,
	},
}

local function findLandmarkPosition(keywords: { string }): Vector3?
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("Model") or desc:IsA("BasePart") then
			local lowerName = string.lower(desc.Name)
			for _, kw in ipairs(keywords) do
				if string.find(lowerName, kw, 1, true) then
					if desc:IsA("Model") then
						local cf, _ = desc:GetBoundingBox()
						return cf.Position
					elseif desc:IsA("BasePart") then
						return desc.Position
					end
				end
			end
		end
	end
	return nil
end

local function refreshLandmarkPositions()
	for _, spec in ipairs(landmarkSpecs) do
		local foundPos = findLandmarkPosition(spec.Keywords)
		local targetPos = foundPos or spec.FallbackPos
		if spec.Entry and spec.Entry.Part.Parent then
			if foundPos then
				spec.Entry.Part.Position = foundPos + Vector3.new(0, 18, 0)
			end
		else
			spec.Entry = createWaypointMarker(spec.Label, targetPos, spec.Color, true, nil)
		end
	end
end

local function toggleGps()
	gpsEnabled = not gpsEnabled
	gpsPill.Text = gpsEnabled and "[G] GPS: ON" or "[G] GPS: OFF"
	gpsPill.BackgroundColor3 = gpsEnabled and THEME.Cyan or THEME.GlassBg
	gpsPill.TextColor3 = gpsEnabled and Color3.fromRGB(10, 16, 22) or THEME.TextPrimary

	if gpsEnabled then
		refreshLandmarkPositions()
	end
	for _, wp in ipairs(activeWaypoints) do
		if wp.IsLandmark then
			wp.Billboard.Enabled = gpsEnabled
		end
	end
end

-- Forward declarations for modal toggles so they can mutually close each other
local setShopOpen: (boolean) -> ()
local setInventoryOpen: (boolean) -> ()
local setRouletteOpen: (boolean) -> ()
local equipSlot: (number) -> ()
local holsterWeapon: () -> ()

-- ============================================================================
-- 6. FULL ROB RUN INVENTORY & DUFFEL BAG MODAL ([Tab] or [I])
-- ============================================================================

local invBackdrop = Instance.new("Frame")
invBackdrop.Name = "InventoryBackdrop"
invBackdrop.Size = UDim2.fromScale(1, 1)
invBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
invBackdrop.BackgroundTransparency = 0.48
invBackdrop.BorderSizePixel = 0
invBackdrop.Visible = false
invBackdrop.ZIndex = 20
invBackdrop.Parent = ScreenGui

local invModal = Instance.new("Frame")
invModal.Name = "InventoryModal"
invModal.Size = UDim2.fromOffset(690, 456)
invModal.Position = UDim2.fromScale(0.5, 0.5)
invModal.AnchorPoint = Vector2.new(0.5, 0.5)
invModal.BackgroundColor3 = THEME.GlassBg
invModal.BackgroundTransparency = 0.05
invModal.BorderSizePixel = 0
invModal.ZIndex = 21
invModal.Parent = invBackdrop
addCorner(invModal, 14)
addStroke(invModal, THEME.Cyan, 1.4, 0.35)
addPadding(invModal, 14, 16, 14, 16)

-- Inventory Header
local invHeader = Instance.new("Frame")
invHeader.Size = UDim2.new(1, 0, 0, 34)
invHeader.BackgroundTransparency = 1
invHeader.ZIndex = 22
invHeader.Parent = invModal

makeLabel({
	Name = "InvTitle",
	Parent = invHeader,
	Text = "LOADOUT & DUFFEL BAG INVENTORY",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(0.75, 0, 1, 0),
	ZIndex = 22,
})

local invCloseBtn = makeButton({
	Name = "CloseBtn",
	Parent = invHeader,
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Size = UDim2.fromOffset(30, 30),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	BackgroundColor3 = THEME.Crimson,
	BackgroundTransparency = 0.2,
	CornerRadius = 8,
	StrokeColor = THEME.Crimson,
	ZIndex = 22,
})

-- Two-Column Body
local invBody = Instance.new("Frame")
invBody.Name = "Body"
invBody.Size = UDim2.new(1, 0, 1, -44)
invBody.Position = UDim2.fromOffset(0, 44)
invBody.BackgroundTransparency = 1
invBody.ZIndex = 22
invBody.Parent = invModal

-- LEFT COLUMN: Equipped Loadout
local loadoutCol = Instance.new("Frame")
loadoutCol.Name = "LoadoutColumn"
loadoutCol.Size = UDim2.new(0.47, 0, 1, 0)
loadoutCol.BackgroundColor3 = THEME.CardBg
loadoutCol.BackgroundTransparency = 0.16
loadoutCol.BorderSizePixel = 0
loadoutCol.ZIndex = 22
loadoutCol.Parent = invBody
addCorner(loadoutCol, 10)
addStroke(loadoutCol, THEME.Stroke, 1, 0.45)
addPadding(loadoutCol, 10, 12, 10, 12)

makeLabel({
	Name = "ColHeader",
	Parent = loadoutCol,
	Text = "EQUIPPED LOADOUT",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Cyan,
	Size = UDim2.new(1, 0, 0, 18),
	ZIndex = 23,
})

local function makeLoadoutStatRow(parent: Instance, yOffset: number, labelText: string): TextLabel
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Position = UDim2.fromOffset(0, yOffset)
	row.BackgroundColor3 = THEME.GlassBg
	row.BackgroundTransparency = 0.2
	row.BorderSizePixel = 0
	row.ZIndex = 23
	row.Parent = parent
	addCorner(row, 7)
	addStroke(row, THEME.Stroke, 1, 0.6)
	addPadding(row, 0, 8, 0, 8)

	makeLabel({
		Name = "Key",
		Parent = row,
		Text = labelText,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = THEME.TextMuted,
		Size = UDim2.new(0.36, 0, 1, 0),
		ZIndex = 24,
	})

	return makeLabel({
		Name = "Val",
		Parent = row,
		Text = "-",
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = THEME.TextPrimary,
		Size = UDim2.new(0.64, 0, 1, 0),
		Position = UDim2.new(0.36, 0, 0, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 24,
	})
end

local invMaskVal = makeLoadoutStatRow(loadoutCol, 26, "MASK")
local invBagVal = makeLoadoutStatRow(loadoutCol, 62, "BAG TIER")
local invArmorVal = makeLoadoutStatRow(loadoutCol, 98, "ARMOR")
local invLockpickVal = makeLoadoutStatRow(loadoutCol, 134, "LOCKPICK")
local invDrillVal = makeLoadoutStatRow(loadoutCol, 170, "VAULT DRILL")

makeLabel({
	Name = "WeaponsSubHeader",
	Parent = loadoutCol,
	Text = "WEAPON SLOTS (CLICK TO EQUIP)",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.Amber,
	Size = UDim2.new(1, 0, 0, 18),
	Position = UDim2.fromOffset(0, 212),
	ZIndex = 23,
})

local invSlot1Btn = makeButton({
	Name = "InvSlot1Btn",
	Parent = loadoutCol,
	Text = "[1] Empty",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	Size = UDim2.new(1, 0, 0, 36),
	Position = UDim2.fromOffset(0, 236),
	BackgroundColor3 = THEME.GlassBg,
	ZIndex = 23,
})

local invSlot2Btn = makeButton({
	Name = "InvSlot2Btn",
	Parent = loadoutCol,
	Text = "[2] Empty",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	Size = UDim2.new(1, 0, 0, 36),
	Position = UDim2.fromOffset(0, 278),
	BackgroundColor3 = THEME.GlassBg,
	ZIndex = 23,
})

local invHolsterBtn = makeButton({
	Name = "InvHolsterBtn",
	Parent = loadoutCol,
	Text = "[Q] HOLSTER WEAPON",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(1, 0, 0, 32),
	Position = UDim2.fromOffset(0, 322),
	BackgroundColor3 = THEME.GlassBg,
	StrokeColor = THEME.Stroke,
	ZIndex = 23,
})

-- RIGHT COLUMN: Stolen Loot in Duffel Bag
local lootCol = Instance.new("Frame")
lootCol.Name = "LootColumn"
lootCol.Size = UDim2.new(0.50, 0, 1, 0)
lootCol.Position = UDim2.new(0.50, 0, 0, 0)
lootCol.BackgroundColor3 = THEME.CardBg
lootCol.BackgroundTransparency = 0.16
lootCol.BorderSizePixel = 0
lootCol.ZIndex = 22
lootCol.Parent = invBody
addCorner(lootCol, 10)
addStroke(lootCol, THEME.Amber, 1, 0.55)
addPadding(lootCol, 10, 12, 10, 12)

makeLabel({
	Name = "LootHeader",
	Parent = lootCol,
	Text = "STOLEN LOOT IN DUFFEL BAG",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Gold,
	Size = UDim2.new(1, 0, 0, 18),
	ZIndex = 23,
})

local lootScroll = Instance.new("ScrollingFrame")
lootScroll.Name = "LootScroll"
lootScroll.Size = UDim2.new(1, 0, 1, -86)
lootScroll.Position = UDim2.fromOffset(0, 26)
lootScroll.BackgroundTransparency = 1
lootScroll.BorderSizePixel = 0
lootScroll.ScrollBarThickness = 4
lootScroll.ScrollBarImageColor3 = THEME.Gold
lootScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
lootScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
lootScroll.ZIndex = 23
lootScroll.Parent = lootCol

local lootListLayout = Instance.new("UIListLayout")
lootListLayout.FillDirection = Enum.FillDirection.Vertical
lootListLayout.Padding = UDim.new(0, 6)
lootListLayout.SortOrder = Enum.SortOrder.LayoutOrder
lootListLayout.Parent = lootScroll

local lootFooter = Instance.new("Frame")
lootFooter.Name = "LootFooter"
lootFooter.Size = UDim2.new(1, 0, 0, 52)
lootFooter.Position = UDim2.new(0, 0, 1, -52)
lootFooter.BackgroundColor3 = THEME.GlassBg
lootFooter.BackgroundTransparency = 0.15
lootFooter.BorderSizePixel = 0
lootFooter.ZIndex = 23
lootFooter.Parent = lootCol
addCorner(lootFooter, 8)
addStroke(lootFooter, THEME.Gold, 1, 0.55)
addPadding(lootFooter, 6, 10, 6, 10)

local invTotalBagLabel = makeLabel({
	Name = "TotalBagVal",
	Parent = lootFooter,
	Text = "TOTAL BAG VALUE: $0 / $2,500",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Gold,
	Size = UDim2.new(1, 0, 0, 18),
	ZIndex = 24,
})

makeLabel({
	Name = "SellTip",
	Parent = lootFooter,
	Text = "Tip: Sell at Lenny's Laptop or Docks Fence (+15%)",
	Font = Enum.Font.GothamMedium,
	TextSize = 10,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(1, 0, 0, 16),
	Position = UDim2.fromOffset(0, 20),
	ZIndex = 24,
})

local function rebuildInventoryModal()
	local owned = playerState.OwnedItems or {}
	local maskOn = playerState.MaskOn == true
	local bagVal = tonumber(playerState.BagValue) or 0
	local bagCap = math.max(1, tonumber(playerState.BagCapacity) or 2500)

	-- Mask
	invMaskVal.Text = maskOn and "EQUIPPED (MASK ON)" or "OFF (CIVILIAN)"
	invMaskVal.TextColor3 = maskOn and THEME.Crimson or THEME.TextMuted

	-- Bag Tier
	local bagTierName = "Starter Bag"
	if owned.HeavyHauler or playerState.BagTier == "HeavyHauler" then
		bagTierName = "Heavy Hauler"
	elseif owned.ProDuffel or playerState.BagTier == "ProDuffel" then
		bagTierName = "Pro Duffel"
	end
	invBagVal.Text = string.format("%s (%s)", bagTierName, formatCash(bagCap))
	invBagVal.TextColor3 = THEME.Cyan

	-- Armor
	local hasArmor = owned.KevlarVest == true
	invArmorVal.Text = hasArmor and "160 HP (Kevlar Vest)" or "100 HP (Standard)"
	invArmorVal.TextColor3 = hasArmor and THEME.Emerald or THEME.TextMuted

	-- Tools
	local hasLockpick = owned.Lockpick == true
	invLockpickVal.Text = hasLockpick and "OWNED (Pro Lockpick)" or "Not Owned"
	invLockpickVal.TextColor3 = hasLockpick and THEME.Emerald or THEME.TextMuted

	local hasDrill = owned.BankDrill == true
	invDrillVal.Text = hasDrill and "OWNED (Thermal Drill)" or "Not Owned"
	invDrillVal.TextColor3 = hasDrill and THEME.Gold or THEME.TextMuted

	-- Weapon Slots
	local w1 = weaponSlots[1]
	local w2 = weaponSlots[2]

	invSlot1Btn.Text = w1 and ("[1] " .. w1.Name .. (equippedSlot == 1 and "  [EQUIPPED]" or "")) or "[1] Empty (Buy in [B] Market)"
	invSlot1Btn.BackgroundColor3 = (equippedSlot == 1 and w1) and THEME.Cyan or THEME.GlassBg
	invSlot1Btn.TextColor3 = (equippedSlot == 1 and w1) and Color3.fromRGB(10, 16, 22) or (w1 and THEME.TextPrimary or THEME.TextMuted)

	invSlot2Btn.Text = w2 and ("[2] " .. w2.Name .. (equippedSlot == 2 and "  [EQUIPPED]" or "")) or "[2] Empty (Buy in [B] Market)"
	invSlot2Btn.BackgroundColor3 = (equippedSlot == 2 and w2) and THEME.Cyan or THEME.GlassBg
	invSlot2Btn.TextColor3 = (equippedSlot == 2 and w2) and Color3.fromRGB(10, 16, 22) or (w2 and THEME.TextPrimary or THEME.TextMuted)

	invHolsterBtn.TextColor3 = equippedSlot == 0 and THEME.Emerald or THEME.TextMuted

	-- Right Column: Itemized Duffel Bag Loot
	for _, child in ipairs(lootScroll:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	local bagItems = playerState.BagItems
	local hasItems = type(bagItems) == "table" and #bagItems > 0
	if hasItems then
		for idx, entry in ipairs(bagItems) do
			local itemName = "Stolen Loot"
			local itemValue: number? = nil

			if type(entry) == "table" then
				itemName = tostring(entry.Name or entry.name or "Stolen Loot")
				itemValue = tonumber(entry.Value or entry.value)
			elseif type(entry) == "string" then
				itemName = entry
			end

			local row = Instance.new("Frame")
			row.Name = "LootItem_" .. tostring(idx)
			row.Size = UDim2.new(1, -4, 0, 30)
			row.BackgroundColor3 = THEME.GlassBg
			row.BackgroundTransparency = 0.18
			row.BorderSizePixel = 0
			row.LayoutOrder = idx
			row.ZIndex = 24
			row.Parent = lootScroll
			addCorner(row, 6)
			addStroke(row, THEME.Gold, 1, 0.72)
			addPadding(row, 0, 10, 0, 10)

			makeLabel({
				Name = "ItemName",
				Parent = row,
				Text = "• " .. itemName,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextColor3 = THEME.TextPrimary,
				Size = UDim2.new(0.68, 0, 1, 0),
				ZIndex = 25,
			})

			if itemValue then
				makeLabel({
					Name = "ItemVal",
					Parent = row,
					Text = formatCash(itemValue),
					Font = Enum.Font.GothamBold,
					TextSize = 12,
					TextColor3 = THEME.Emerald,
					Size = UDim2.new(0.32, 0, 1, 0),
					Position = UDim2.new(0.68, 0, 0, 0),
					TextXAlignment = Enum.TextXAlignment.Right,
					ZIndex = 25,
				})
			end
		end
	else
		makeLabel({
			Name = "EmptyMsg",
			Parent = lootScroll,
			Text = "Your duffel bag is empty.\nPut on your mask [M] and hit ATMs, stores, or Central Bank!",
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextColor3 = THEME.TextMuted,
			Size = UDim2.new(1, -8, 0, 64),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 24,
		})
	end

	invTotalBagLabel.Text = string.format("TOTAL BAG VALUE: %s / %s", formatCash(bagVal), formatCash(bagCap))
end

invCloseBtn.MouseButton1Click:Connect(function()
	setInventoryOpen(false)
end)

invSlot1Btn.MouseButton1Click:Connect(function()
	equipSlot(1)
	rebuildInventoryModal()
end)

invSlot2Btn.MouseButton1Click:Connect(function()
	equipSlot(2)
	rebuildInventoryModal()
end)

invHolsterBtn.MouseButton1Click:Connect(function()
	holsterWeapon()
	rebuildInventoryModal()
end)

-- ============================================================================
-- 7. LENNY'S CASINO ROULETTE MODAL (OpenRoulette / RouletteResult)
-- ============================================================================

local rouletteBackdrop = Instance.new("Frame")
rouletteBackdrop.Name = "RouletteBackdrop"
rouletteBackdrop.Size = UDim2.fromScale(1, 1)
rouletteBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
rouletteBackdrop.BackgroundTransparency = 0.48
rouletteBackdrop.BorderSizePixel = 0
rouletteBackdrop.Visible = false
rouletteBackdrop.ZIndex = 25
rouletteBackdrop.Parent = ScreenGui

local rouletteModal = Instance.new("Frame")
rouletteModal.Name = "RouletteModal"
rouletteModal.Size = UDim2.fromOffset(490, 326)
rouletteModal.Position = UDim2.fromScale(0.5, 0.5)
rouletteModal.AnchorPoint = Vector2.new(0.5, 0.5)
rouletteModal.BackgroundColor3 = THEME.GlassBg
rouletteModal.BackgroundTransparency = 0.04
rouletteModal.BorderSizePixel = 0
rouletteModal.ZIndex = 26
rouletteModal.Parent = rouletteBackdrop
addCorner(rouletteModal, 14)
addStroke(rouletteModal, THEME.Gold, 1.5, 0.25)
addPadding(rouletteModal, 14, 16, 14, 16)

local rHeader = Instance.new("Frame")
rHeader.Size = UDim2.new(1, 0, 0, 32)
rHeader.BackgroundTransparency = 1
rHeader.ZIndex = 27
rHeader.Parent = rouletteModal

makeLabel({
	Name = "Title",
	Parent = rHeader,
	Text = "LENNY'S CASINO // ROULETTE",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = THEME.Gold,
	Size = UDim2.new(0.7, 0, 1, 0),
	ZIndex = 27,
})

local rouletteCashLabel = makeLabel({
	Name = "Cash",
	Parent = rHeader,
	Text = "POCKET: $200",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Emerald,
	Size = UDim2.new(0.24, 0, 1, 0),
	Position = UDim2.new(0.66, 0, 0, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 27,
})

local rouletteCloseBtn = makeButton({
	Name = "CloseBtn",
	Parent = rHeader,
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Size = UDim2.fromOffset(28, 28),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	BackgroundColor3 = THEME.Crimson,
	BackgroundTransparency = 0.2,
	CornerRadius = 7,
	StrokeColor = THEME.Crimson,
	ZIndex = 27,
})

-- Animated Spin / Result Banner
local rouletteBanner = Instance.new("Frame")
rouletteBanner.Name = "ResultBanner"
rouletteBanner.Size = UDim2.new(1, 0, 0, 68)
rouletteBanner.Position = UDim2.fromOffset(0, 42)
rouletteBanner.BackgroundColor3 = THEME.CardBg
rouletteBanner.BackgroundTransparency = 0.08
rouletteBanner.BorderSizePixel = 0
rouletteBanner.ZIndex = 27
rouletteBanner.Parent = rouletteModal
addCorner(rouletteBanner, 10)
local rouletteBannerStroke = addStroke(rouletteBanner, THEME.Stroke, 1.3, 0.3)

local rouletteResultLabel = makeLabel({
	Name = "ResultText",
	Parent = rouletteBanner,
	Text = "SELECT A BET AMOUNT & PICK RED, BLACK, OR GREEN 0",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(1, -16, 1, 0),
	Position = UDim2.fromOffset(8, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextWrapped = true,
	ZIndex = 28,
})

-- Bet Amount Selector
makeLabel({
	Name = "BetAmtHeader",
	Parent = rouletteModal,
	Text = "WAGER AMOUNT",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(1, 0, 0, 16),
	Position = UDim2.fromOffset(0, 122),
	ZIndex = 27,
})

local betAmtRow = Instance.new("Frame")
betAmtRow.Size = UDim2.new(1, 0, 0, 36)
betAmtRow.Position = UDim2.fromOffset(0, 142)
betAmtRow.BackgroundTransparency = 1
betAmtRow.ZIndex = 27
betAmtRow.Parent = rouletteModal

local betAmtLayout = Instance.new("UIListLayout")
betAmtLayout.FillDirection = Enum.FillDirection.Horizontal
betAmtLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
betAmtLayout.Padding = UDim.new(0, 8)
betAmtLayout.Parent = betAmtRow

local rouletteBetAmounts = { 100, 250, 500, 1000, 2500 }
local betAmtButtons: { [number]: TextButton } = {}

local function updateRouletteBetHighlights()
	for amt, btn in pairs(betAmtButtons) do
		local selected = (amt == selectedRouletteBet)
		btn.BackgroundColor3 = selected and THEME.Gold or THEME.CardBg
		btn.TextColor3 = selected and Color3.fromRGB(16, 14, 8) or THEME.TextPrimary
	end
end

for idx, amt in ipairs(rouletteBetAmounts) do
	local btn = makeButton({
		Name = "Bet_" .. tostring(amt),
		Parent = betAmtRow,
		Text = formatCash(amt),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		Size = UDim2.fromOffset(84, 34),
		BackgroundColor3 = THEME.CardBg,
		LayoutOrder = idx,
		CornerRadius = 8,
		StrokeColor = THEME.Gold,
		ZIndex = 27,
	})
	betAmtButtons[amt] = btn
	btn.MouseButton1Click:Connect(function()
		selectedRouletteBet = amt
		updateRouletteBetHighlights()
	end)
end
updateRouletteBetHighlights()

-- 3 Crisp Bet Color Buttons
makeLabel({
	Name = "BetColorHeader",
	Parent = rouletteModal,
	Text = "PLACE YOUR BET",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(1, 0, 0, 16),
	Position = UDim2.fromOffset(0, 192),
	ZIndex = 27,
})

local betColorRow = Instance.new("Frame")
betColorRow.Size = UDim2.new(1, 0, 0, 56)
betColorRow.Position = UDim2.fromOffset(0, 212)
betColorRow.BackgroundTransparency = 1
betColorRow.ZIndex = 27
betColorRow.Parent = rouletteModal

local betColorLayout = Instance.new("UIListLayout")
betColorLayout.FillDirection = Enum.FillDirection.Horizontal
betColorLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
betColorLayout.Padding = UDim.new(0, 10)
betColorLayout.Parent = betColorRow

local function startRouletteBet(betColor: string)
	if rouletteSpinning then
		return
	end
	rouletteSpinning = true
	rouletteSpinToken += 1
	local myToken = rouletteSpinToken

	rouletteBannerStroke.Color = THEME.Gold
	rouletteResultLabel.TextColor3 = THEME.Gold
	playLocalSound(SOUNDS.RouletteSpin, 0.4, 1.05)

	-- Spin animation loop while awaiting server result
	task.spawn(function()
		local spinColors = { "RED", "BLACK", "RED", "BLACK", "GREEN" }
		local ticks = 0
		while rouletteSpinning and rouletteSpinToken == myToken and ticks < 24 do
			ticks += 1
			local fakeNum = math.random(0, 36)
			local fakeCol = fakeNum == 0 and "GREEN" or spinColors[(ticks % 2) + 1]
			rouletteResultLabel.Text = string.format("SPINNING...  [ %d %s ]", fakeNum, fakeCol)
			task.wait(0.08)
		end
		-- Safety unlock if server did not reply (e.g. insufficient funds toast)
		if rouletteSpinning and rouletteSpinToken == myToken then
			rouletteSpinning = false
			rouletteResultLabel.Text = "PLACE YOUR NEXT BET"
			rouletteResultLabel.TextColor3 = THEME.TextMuted
			rouletteBannerStroke.Color = THEME.Stroke
		end
	end)

	Remotes.PlayRoulette:FireServer(betColor, selectedRouletteBet)
end

local redBetBtn = makeButton({
	Name = "RedBetBtn",
	Parent = betColorRow,
	Text = "RED (2x)",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Size = UDim2.fromOffset(144, 52),
	BackgroundColor3 = THEME.Crimson,
	BackgroundTransparency = 0.08,
	StrokeColor = THEME.Crimson,
	LayoutOrder = 1,
	CornerRadius = 10,
	ZIndex = 27,
})
redBetBtn.MouseButton1Click:Connect(function()
	startRouletteBet("Red")
end)

local blackBetBtn = makeButton({
	Name = "BlackBetBtn",
	Parent = betColorRow,
	Text = "BLACK (2x)",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Size = UDim2.fromOffset(144, 52),
	BackgroundColor3 = THEME.CasinoBlack,
	BackgroundTransparency = 0.05,
	StrokeColor = THEME.Stroke,
	LayoutOrder = 2,
	CornerRadius = 10,
	ZIndex = 27,
})
blackBetBtn.MouseButton1Click:Connect(function()
	startRouletteBet("Black")
end)

local greenBetBtn = makeButton({
	Name = "GreenBetBtn",
	Parent = betColorRow,
	Text = "GREEN 0 (14x)",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(10, 24, 16),
	Size = UDim2.fromOffset(144, 52),
	BackgroundColor3 = THEME.Emerald,
	BackgroundTransparency = 0.08,
	StrokeColor = THEME.Emerald,
	LayoutOrder = 3,
	CornerRadius = 10,
	ZIndex = 27,
})
greenBetBtn.MouseButton1Click:Connect(function()
	startRouletteBet("Green")
end)

makeLabel({
	Name = "RouletteFooter",
	Parent = rouletteModal,
	Text = "Lenny's Motel Safe Zone  •  Winnings paid straight to your Pocket Cash",
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(1, 0, 0, 18),
	Position = UDim2.new(0, 0, 1, -18),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 27,
})

rouletteCloseBtn.MouseButton1Click:Connect(function()
	setRouletteOpen(false)
end)

-- ============================================================================
-- 8. BLACK MARKET & EQUIPMENT SHOP MODAL ([B])
-- ============================================================================

local shopBackdrop = Instance.new("Frame")
shopBackdrop.Name = "ShopBackdrop"
shopBackdrop.Size = UDim2.fromScale(1, 1)
shopBackdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
shopBackdrop.BackgroundTransparency = 0.48
shopBackdrop.BorderSizePixel = 0
shopBackdrop.Visible = false
shopBackdrop.ZIndex = 20
shopBackdrop.Parent = ScreenGui

local shopModal = Instance.new("Frame")
shopModal.Name = "ShopModal"
shopModal.Size = UDim2.fromOffset(690, 496)
shopModal.Position = UDim2.fromScale(0.5, 0.5)
shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
shopModal.BackgroundColor3 = THEME.GlassBg
shopModal.BackgroundTransparency = 0.05
shopModal.BorderSizePixel = 0
shopModal.ZIndex = 21
shopModal.Parent = shopBackdrop
addCorner(shopModal, 14)
addStroke(shopModal, THEME.Stroke, 1.5, 0.25)
addPadding(shopModal, 14, 16, 14, 16)

-- Shop Header
local shopHeader = Instance.new("Frame")
shopHeader.Size = UDim2.new(1, 0, 0, 34)
shopHeader.BackgroundTransparency = 1
shopHeader.ZIndex = 22
shopHeader.Parent = shopModal

makeLabel({
	Name = "ShopTitle",
	Parent = shopHeader,
	Text = "BLACK MARKET // EQUIPMENT & SERVICES",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(0.58, 0, 1, 0),
	ZIndex = 22,
})

local shopCashSummary = makeLabel({
	Name = "ShopCashSummary",
	Parent = shopHeader,
	Text = "BANK: $600  |  POCKET: $200",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Emerald,
	Size = UDim2.new(0.35, 0, 1, 0),
	Position = UDim2.new(0.58, 0, 0, 0),
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 22,
})

local shopCloseBtn = makeButton({
	Name = "CloseBtn",
	Parent = shopHeader,
	Text = "X",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	Size = UDim2.fromOffset(30, 30),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	BackgroundColor3 = THEME.Crimson,
	BackgroundTransparency = 0.2,
	CornerRadius = 8,
	StrokeColor = THEME.Crimson,
	ZIndex = 22,
})

-- Quick Actions Row (SELL LOOT, DEPOSIT CASH, SPAWN CAR, PAY DEBT)
local quickActionsRow = Instance.new("Frame")
quickActionsRow.Name = "QuickActions"
quickActionsRow.Size = UDim2.new(1, 0, 0, 38)
quickActionsRow.Position = UDim2.fromOffset(0, 42)
quickActionsRow.BackgroundTransparency = 1
quickActionsRow.ZIndex = 22
quickActionsRow.Parent = shopModal

local qaLayout = Instance.new("UIListLayout")
qaLayout.FillDirection = Enum.FillDirection.Horizontal
qaLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
qaLayout.VerticalAlignment = Enum.VerticalAlignment.Center
qaLayout.Padding = UDim.new(0, 8)
qaLayout.Parent = quickActionsRow

local sellLootBtn = makeButton({
	Name = "SellLootBtn",
	Parent = quickActionsRow,
	Text = "SELL LOOT",
	TextSize = 12,
	Size = UDim2.new(0.24, -6, 1, 0),
	BackgroundColor3 = THEME.Amber,
	BackgroundTransparency = 0.14,
	TextColor3 = Color3.fromRGB(20, 16, 8),
	StrokeColor = THEME.Amber,
	LayoutOrder = 1,
	ZIndex = 22,
})

local depositCashBtn = makeButton({
	Name = "DepositCashBtn",
	Parent = quickActionsRow,
	Text = "DEPOSIT CASH",
	TextSize = 12,
	Size = UDim2.new(0.24, -6, 1, 0),
	BackgroundColor3 = THEME.Emerald,
	BackgroundTransparency = 0.14,
	TextColor3 = Color3.fromRGB(10, 24, 16),
	StrokeColor = THEME.Emerald,
	LayoutOrder = 2,
	ZIndex = 22,
})

local spawnVehicleBtn = makeButton({
	Name = "SpawnVehicleBtn",
	Parent = quickActionsRow,
	Text = "SPAWN CAR",
	TextSize = 12,
	Size = UDim2.new(0.24, -6, 1, 0),
	BackgroundColor3 = THEME.RoyalBlue,
	BackgroundTransparency = 0.14,
	TextColor3 = THEME.TextPrimary,
	StrokeColor = THEME.RoyalBlue,
	LayoutOrder = 3,
	ZIndex = 22,
})

local payDebtBtn = makeButton({
	Name = "PayDebtBtn",
	Parent = quickActionsRow,
	Text = "PAY DEBT ($1,000)",
	TextSize = 12,
	Size = UDim2.new(0.28, -6, 1, 0),
	BackgroundColor3 = THEME.Crimson,
	BackgroundTransparency = 0.14,
	TextColor3 = THEME.TextPrimary,
	StrokeColor = THEME.Gold,
	LayoutOrder = 4,
	ZIndex = 22,
})

-- Category Tabs
local categories = { "All", "Weapons", "Bags", "Tools", "Gear", "Vehicles" }
local tabRow = Instance.new("Frame")
tabRow.Name = "TabRow"
tabRow.Size = UDim2.new(1, 0, 0, 30)
tabRow.Position = UDim2.fromOffset(0, 88)
tabRow.BackgroundTransparency = 1
tabRow.ZIndex = 22
tabRow.Parent = shopModal

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.Parent = tabRow

local tabButtons: { [string]: TextButton } = {}

-- Items Scroll Grid
local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Name = "ShopItemsScroll"
shopScroll.Size = UDim2.new(1, 0, 1, -128)
shopScroll.Position = UDim2.fromOffset(0, 126)
shopScroll.BackgroundTransparency = 1
shopScroll.BorderSizePixel = 0
shopScroll.ScrollBarThickness = 5
shopScroll.ScrollBarImageColor3 = THEME.Cyan
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
shopScroll.ZIndex = 22
shopScroll.Parent = shopModal

local shopGrid = Instance.new("UIGridLayout")
shopGrid.CellSize = UDim2.fromOffset(316, 108)
shopGrid.CellPadding = UDim2.fromOffset(12, 10)
shopGrid.SortOrder = Enum.SortOrder.LayoutOrder
shopGrid.Parent = shopScroll

local function rebuildShopItems()
	for _, child in ipairs(shopScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	for cat, btn in pairs(tabButtons) do
		local active = (cat == selectedShopCategory)
		btn.BackgroundColor3 = active and THEME.Cyan or THEME.CardBg
		btn.TextColor3 = active and Color3.fromRGB(10, 16, 22) or THEME.TextMuted
	end

	local owned = playerState.OwnedItems or {}
	local order = 0

	for _, item in ipairs(GameConfig.ShopItems) do
		if selectedShopCategory == "All" or item.Category == selectedShopCategory then
			order += 1
			local isOwned = owned[item.Id] == true

			local card = Instance.new("Frame")
			card.Name = "Item_" .. item.Id
			card.BackgroundColor3 = THEME.CardBg
			card.BackgroundTransparency = 0.08
			card.BorderSizePixel = 0
			card.LayoutOrder = order
			card.ZIndex = 23
			card.Parent = shopScroll
			addCorner(card, 10)
			addStroke(card, isOwned and THEME.Emerald or THEME.Stroke, 1, isOwned and 0.35 or 0.5)
			addPadding(card, 8, 10, 8, 10)

			local badge = makeLabel({
				Name = "IconBadge",
				Parent = card,
				Text = item.Icon or "IT",
				Font = Enum.Font.GothamBold,
				TextSize = 13,
				TextColor3 = THEME.Cyan,
				BackgroundColor3 = THEME.GlassBg,
				BackgroundTransparency = 0,
				Size = UDim2.fromOffset(40, 40),
				TextXAlignment = Enum.TextXAlignment.Center,
				ZIndex = 24,
			})
			addCorner(badge, 8)
			addStroke(badge, THEME.Cyan, 1, 0.55)

			makeLabel({
				Name = "ItemName",
				Parent = card,
				Text = item.Name,
				Font = Enum.Font.GothamBold,
				TextSize = 14,
				TextColor3 = THEME.TextPrimary,
				Size = UDim2.new(1, -50, 0, 20),
				Position = UDim2.fromOffset(48, 0),
				ZIndex = 24,
			})

			makeLabel({
				Name = "Category",
				Parent = card,
				Text = string.upper(item.Category),
				Font = Enum.Font.GothamBold,
				TextSize = 10,
				TextColor3 = THEME.Amber,
				Size = UDim2.new(1, -50, 0, 14),
				Position = UDim2.fromOffset(48, 20),
				ZIndex = 24,
			})

			makeLabel({
				Name = "Desc",
				Parent = card,
				Text = item.Description or "",
				Font = Enum.Font.GothamMedium,
				TextSize = 11,
				TextColor3 = THEME.TextMuted,
				Size = UDim2.new(1, -96, 0, 34),
				Position = UDim2.fromOffset(0, 48),
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				ZIndex = 24,
			})

			local buyBtn = makeButton({
				Name = "BuyBtn",
				Parent = card,
				Text = isOwned and "OWNED" or ("BUY " .. formatCash(item.Price)),
				Font = Enum.Font.GothamBold,
				TextSize = 11,
				TextColor3 = isOwned and THEME.Emerald or Color3.fromRGB(12, 20, 16),
				BackgroundColor3 = isOwned and THEME.GlassBg or THEME.Emerald,
				BackgroundTransparency = isOwned and 0.1 or 0.08,
				Size = UDim2.fromOffset(88, 30),
				Position = UDim2.new(1, 0, 1, 0),
				AnchorPoint = Vector2.new(1, 1),
				CornerRadius = 7,
				StrokeColor = THEME.Emerald,
				ZIndex = 24,
			})

			if not isOwned then
				buyBtn.MouseButton1Click:Connect(function()
					playLocalSound(SOUNDS.Purchase, 0.45, 1.1)
					Remotes.BuyItem:FireServer(item.Id)
				end)
			else
				buyBtn.AutoButtonColor = false
			end
		end
	end
end

for idx, cat in ipairs(categories) do
	local tBtn = makeButton({
		Name = "Tab_" .. cat,
		Parent = tabRow,
		Text = string.upper(cat),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		Size = UDim2.fromOffset(82, 28),
		BackgroundColor3 = THEME.CardBg,
		LayoutOrder = idx,
		CornerRadius = 6,
		ZIndex = 22,
	})
	tabButtons[cat] = tBtn
	tBtn.MouseButton1Click:Connect(function()
		selectedShopCategory = cat
		rebuildShopItems()
	end)
end

-- Implement mutually exclusive modal openers
setShopOpen = function(open: boolean)
	if open then
		inventoryOpen = false
		invBackdrop.Visible = false
		rouletteOpen = false
		rouletteBackdrop.Visible = false
	end
	shopOpen = open
	shopBackdrop.Visible = open
	if open then
		rebuildShopItems()
	end
end

setInventoryOpen = function(open: boolean)
	if open then
		shopOpen = false
		shopBackdrop.Visible = false
		rouletteOpen = false
		rouletteBackdrop.Visible = false
	end
	inventoryOpen = open
	invBackdrop.Visible = open
	if open then
		rebuildInventoryModal()
	end
end

setRouletteOpen = function(open: boolean)
	if open then
		shopOpen = false
		shopBackdrop.Visible = false
		inventoryOpen = false
		invBackdrop.Visible = false
	end
	rouletteOpen = open
	rouletteBackdrop.Visible = open
	if open then
		rouletteCashLabel.Text = "POCKET: " .. formatCash(playerState.PocketCash)
	end
end

shopCloseBtn.MouseButton1Click:Connect(function()
	setShopOpen(false)
end)

sellLootBtn.MouseButton1Click:Connect(function()
	Remotes.SellLoot:FireServer()
end)

depositCashBtn.MouseButton1Click:Connect(function()
	Remotes.BankDeposit:FireServer()
end)

spawnVehicleBtn.MouseButton1Click:Connect(function()
	local vehicleId = "RentalCar"
	if playerState.Role == GameConfig.Roles.Police then
		vehicleId = "PoliceCruiser"
	elseif playerState.OwnedItems and playerState.OwnedItems.GetawayCar then
		vehicleId = "GetawayCar"
	end
	Remotes.SpawnVehicle:FireServer(vehicleId)
	setShopOpen(false)
end)

payDebtBtn.MouseButton1Click:Connect(function()
	Remotes.PayDebt:FireServer(1000)
end)

-- ============================================================================
-- 9. BRIBE SYSTEM MODALS (PromptBribe & BribeOffer)
-- ============================================================================

local promptBribeModal = Instance.new("Frame")
promptBribeModal.Name = "PromptBribeModal"
promptBribeModal.Size = UDim2.fromOffset(390, 210)
promptBribeModal.Position = UDim2.fromScale(0.5, 0.5)
promptBribeModal.AnchorPoint = Vector2.new(0.5, 0.5)
promptBribeModal.BackgroundColor3 = THEME.GlassBg
promptBribeModal.BackgroundTransparency = 0.05
promptBribeModal.BorderSizePixel = 0
promptBribeModal.Visible = false
promptBribeModal.ZIndex = 30
promptBribeModal.Parent = ScreenGui
addCorner(promptBribeModal, 14)
addStroke(promptBribeModal, THEME.Amber, 1.5, 0.2)
addPadding(promptBribeModal, 14, 16, 14, 16)

makeLabel({
	Name = "Header",
	Parent = promptBribeModal,
	Text = "CUFFED // OFFER A BRIBE?",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = THEME.Amber,
	Size = UDim2.new(1, 0, 0, 22),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 31,
})

local promptBribeDesc = makeLabel({
	Name = "Desc",
	Parent = promptBribeModal,
	Text = "Officer has you cuffed. Offer cash to walk free?",
	Font = Enum.Font.GothamMedium,
	TextSize = 13,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(1, 0, 0, 40),
	Position = UDim2.fromOffset(0, 28),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextWrapped = true,
	ZIndex = 31,
})

local bribeBtnsRow = Instance.new("Frame")
bribeBtnsRow.Size = UDim2.new(1, 0, 0, 38)
bribeBtnsRow.Position = UDim2.fromOffset(0, 82)
bribeBtnsRow.BackgroundTransparency = 1
bribeBtnsRow.ZIndex = 31
bribeBtnsRow.Parent = promptBribeModal

local bribeBtnsLayout = Instance.new("UIListLayout")
bribeBtnsLayout.FillDirection = Enum.FillDirection.Horizontal
bribeBtnsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
bribeBtnsLayout.Padding = UDim.new(0, 8)
bribeBtnsLayout.Parent = bribeBtnsRow

local bribeAmountButtons: { { Amount: number, Button: TextButton } } = {}
for idx, amt in ipairs({ 200, 500, 1000 }) do
	local bBtn = makeButton({
		Name = "Bribe_" .. tostring(amt),
		Parent = bribeBtnsRow,
		Text = formatCash(amt),
		Size = UDim2.fromOffset(108, 36),
		BackgroundColor3 = THEME.Amber,
		BackgroundTransparency = 0.12,
		TextColor3 = Color3.fromRGB(20, 15, 6),
		StrokeColor = THEME.Amber,
		LayoutOrder = idx,
		ZIndex = 31,
	})
	table.insert(bribeAmountButtons, { Amount = amt, Button = bBtn })
	bBtn.MouseButton1Click:Connect(function()
		if activePromptMaxCash < amt then
			return
		end
		if activePromptCopId then
			Remotes.SendBribe:FireServer(activePromptCopId, amt)
		end
		activePromptCopId = nil
		promptBribeModal.Visible = false
	end)
end

local noBribeBtn = makeButton({
	Name = "NoBribeBtn",
	Parent = promptBribeModal,
	Text = "NO BRIBE (ACCEPT ARREST)",
	Size = UDim2.new(1, 0, 0, 36),
	Position = UDim2.fromOffset(0, 134),
	BackgroundColor3 = THEME.CardBg,
	TextColor3 = THEME.TextMuted,
	StrokeColor = THEME.Stroke,
	ZIndex = 31,
})
noBribeBtn.MouseButton1Click:Connect(function()
	if activePromptCopId then
		Remotes.SendBribe:FireServer(activePromptCopId, 0)
	end
	activePromptCopId = nil
	promptBribeModal.Visible = false
end)

-- Police BribeOffer Modal
local bribeOfferModal = Instance.new("Frame")
bribeOfferModal.Name = "BribeOfferModal"
bribeOfferModal.Size = UDim2.fromOffset(390, 180)
bribeOfferModal.Position = UDim2.fromScale(0.5, 0.5)
bribeOfferModal.AnchorPoint = Vector2.new(0.5, 0.5)
bribeOfferModal.BackgroundColor3 = THEME.GlassBg
bribeOfferModal.BackgroundTransparency = 0.05
bribeOfferModal.BorderSizePixel = 0
bribeOfferModal.Visible = false
bribeOfferModal.ZIndex = 30
bribeOfferModal.Parent = ScreenGui
addCorner(bribeOfferModal, 14)
addStroke(bribeOfferModal, THEME.RoyalBlue, 1.5, 0.2)
addPadding(bribeOfferModal, 14, 16, 14, 16)

makeLabel({
	Name = "Header",
	Parent = bribeOfferModal,
	Text = "LBPD // INCOMING BRIBE OFFER",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = THEME.RoyalBlue,
	Size = UDim2.new(1, 0, 0, 22),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 31,
})

local bribeOfferDesc = makeLabel({
	Name = "Desc",
	Parent = bribeOfferModal,
	Text = "Suspect offers $500 BRIBE",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = THEME.Amber,
	Size = UDim2.new(1, 0, 0, 44),
	Position = UDim2.fromOffset(0, 32),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextWrapped = true,
	ZIndex = 31,
})

local offerActionsRow = Instance.new("Frame")
offerActionsRow.Size = UDim2.new(1, 0, 0, 40)
offerActionsRow.Position = UDim2.fromOffset(0, 102)
offerActionsRow.BackgroundTransparency = 1
offerActionsRow.ZIndex = 31
offerActionsRow.Parent = bribeOfferModal

local acceptBribeBtn = makeButton({
	Name = "AcceptBribeBtn",
	Parent = offerActionsRow,
	Text = "ACCEPT BRIBE",
	Size = UDim2.new(0.48, 0, 1, 0),
	BackgroundColor3 = THEME.Emerald,
	BackgroundTransparency = 0.12,
	TextColor3 = Color3.fromRGB(10, 24, 16),
	StrokeColor = THEME.Emerald,
	ZIndex = 31,
})

local rejectBribeBtn = makeButton({
	Name = "RejectBribeBtn",
	Parent = offerActionsRow,
	Text = "REJECT & JAIL",
	Size = UDim2.new(0.48, 0, 1, 0),
	Position = UDim2.new(0.52, 0, 0, 0),
	BackgroundColor3 = THEME.Crimson,
	BackgroundTransparency = 0.12,
	TextColor3 = THEME.TextPrimary,
	StrokeColor = THEME.Crimson,
	ZIndex = 31,
})

acceptBribeBtn.MouseButton1Click:Connect(function()
	if activeOfferCriminalId then
		Remotes.RespondBribe:FireServer(activeOfferCriminalId, true)
	end
	activeOfferCriminalId = nil
	bribeOfferModal.Visible = false
end)

rejectBribeBtn.MouseButton1Click:Connect(function()
	if activeOfferCriminalId then
		Remotes.RespondBribe:FireServer(activeOfferCriminalId, false)
	end
	activeOfferCriminalId = nil
	bribeOfferModal.Visible = false
end)

-- ============================================================================
-- 10A. BOTTOM-RIGHT VEHICLE SPEEDOMETER HUD (ABOVE WEAPON HUD)
-- ============================================================================

local speedoCard = Instance.new("Frame")
speedoCard.Name = "VehicleSpeedometerHUD"
speedoCard.Size = UDim2.fromOffset(276, 82)
speedoCard.Position = UDim2.new(1, -16, 1, -110)
speedoCard.AnchorPoint = Vector2.new(1, 1)
speedoCard.BackgroundColor3 = THEME.GlassBg
speedoCard.BackgroundTransparency = 0.14
speedoCard.BorderSizePixel = 0
speedoCard.Visible = false
speedoCard.Parent = ScreenGui
addCorner(speedoCard, 12)
local speedoStroke = addStroke(speedoCard, THEME.Cyan, 1.2, 0.35)
addPadding(speedoCard, 8, 12, 8, 12)

local speedoHeader = Instance.new("Frame")
speedoHeader.Name = "Header"
speedoHeader.Size = UDim2.new(1, 0, 0, 18)
speedoHeader.BackgroundTransparency = 1
speedoHeader.Parent = speedoCard

local speedoVehName = makeLabel({
	Name = "VehicleName",
	Parent = speedoHeader,
	Text = "RENTAL SEDAN",
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(0.66, 0, 1, 0),
})

local speedoSirenBadge = makeLabel({
	Name = "SirenBadge",
	Parent = speedoHeader,
	Text = "[H] SIREN",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.TextPrimary,
	BackgroundColor3 = THEME.RoyalBlue,
	BackgroundTransparency = 0.15,
	Size = UDim2.fromOffset(72, 18),
	Position = UDim2.new(1, 0, 0.5, 0),
	AnchorPoint = Vector2.new(1, 0.5),
	TextXAlignment = Enum.TextXAlignment.Center,
})
speedoSirenBadge.Visible = false
addCorner(speedoSirenBadge, 5)
addStroke(speedoSirenBadge, THEME.RoyalBlue, 1, 0.25)

local speedoValueRow = Instance.new("Frame")
speedoValueRow.Name = "SpeedRow"
speedoValueRow.Size = UDim2.new(1, 0, 0, 28)
speedoValueRow.Position = UDim2.fromOffset(0, 20)
speedoValueRow.BackgroundTransparency = 1
speedoValueRow.Parent = speedoCard

local speedoDigits = makeLabel({
	Name = "SpeedDigits",
	Parent = speedoValueRow,
	Text = "0",
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(0.55, 0, 1, 0),
	TextXAlignment = Enum.TextXAlignment.Left,
})

makeLabel({
	Name = "SpeedUnit",
	Parent = speedoValueRow,
	Text = "KM/H",
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = THEME.Cyan,
	Size = UDim2.new(0.45, 0, 1, 0),
	Position = UDim2.new(0.55, 0, 0, 4),
	TextXAlignment = Enum.TextXAlignment.Right,
})

local speedoBarBg = Instance.new("Frame")
speedoBarBg.Name = "SpeedBarBg"
speedoBarBg.Size = UDim2.new(1, 0, 0, 9)
speedoBarBg.Position = UDim2.fromOffset(0, 54)
speedoBarBg.BackgroundColor3 = THEME.CardBg
speedoBarBg.BorderSizePixel = 0
speedoBarBg.ClipsDescendants = true
speedoBarBg.Parent = speedoCard
addCorner(speedoBarBg, 5)
addStroke(speedoBarBg, THEME.Stroke, 1, 0.5)

local speedoBarFill = Instance.new("Frame")
speedoBarFill.Name = "Fill"
speedoBarFill.Size = UDim2.new(0, 0, 1, 0)
speedoBarFill.BackgroundColor3 = THEME.Cyan
speedoBarFill.BorderSizePixel = 0
speedoBarFill.Parent = speedoBarBg
addCorner(speedoBarFill, 5)

local speedoVisibleState = false
local speedoDisplayedRatio = 0

local function setSpeedoVisible(show: boolean)
	if show == speedoVisibleState then
		return
	end
	speedoVisibleState = show
	if show then
		speedoCard.Visible = true
		speedoCard.Position = UDim2.new(1, -16, 1, -98)
		speedoCard.BackgroundTransparency = 0.75
		TweenService:Create(speedoCard, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(1, -16, 1, -110),
			BackgroundTransparency = 0.14,
		}):Play()
	else
		speedoDisplayedRatio = 0
		speedoBarFill.Size = UDim2.new(0, 0, 1, 0)
		speedoCard.Visible = false
	end
end

local function getVehicleHudInfo(seat: VehicleSeat): (string, number, boolean, boolean)
	local model = seat:FindFirstAncestorOfClass("Model")
	local vehType = model and model:GetAttribute("VehicleType")
	local lowerName = model and string.lower(model.Name) or ""
	local isPolice = false
	local sirenOn = false

	if model then
		sirenOn = model:GetAttribute("SirenOn") == true
		if vehType == "PoliceCruiser" or model:GetAttribute("IsPoliceVehicle") == true or string.find(lowerName, "police", 1, true) or string.find(lowerName, "cruiser", 1, true) then
			isPolice = true
		end
	end

	if vehType == "GetawayCar" or string.find(lowerName, "getaway", 1, true) then
		return "TURBO GETAWAY COUPE", 145, false, false
	elseif isPolice then
		return "LBPD CRUISER", 132, true, sirenOn
	else
		return "RENTAL SEDAN", 95, false, false
	end
end

-- ============================================================================
-- 10. BOTTOM-RIGHT WEAPON HUD + TACTICAL CROSSHAIR & HITMARKER
-- ============================================================================

local weaponHud = Instance.new("Frame")
weaponHud.Name = "WeaponHUD"
weaponHud.Size = UDim2.fromOffset(276, 86)
weaponHud.Position = UDim2.new(1, -16, 1, -16)
weaponHud.AnchorPoint = Vector2.new(1, 1)
weaponHud.BackgroundColor3 = THEME.GlassBg
weaponHud.BackgroundTransparency = 0.14
weaponHud.BorderSizePixel = 0
weaponHud.Parent = ScreenGui
addCorner(weaponHud, 12)
addStroke(weaponHud, THEME.Stroke, 1.2, 0.35)
addPadding(weaponHud, 8, 12, 8, 12)

local weaponNameLabel = makeLabel({
	Name = "WeaponName",
	Parent = weaponHud,
	Text = "UNARMED",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = THEME.TextPrimary,
	Size = UDim2.new(1, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
})

local ammoStatusLabel = makeLabel({
	Name = "AmmoStatus",
	Parent = weaponHud,
	Text = "Buy weapons in [B] Black Market",
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = THEME.TextMuted,
	Size = UDim2.new(1, 0, 0, 22),
	Position = UDim2.fromOffset(0, 22),
	TextXAlignment = Enum.TextXAlignment.Right,
})

local slotRow = Instance.new("Frame")
slotRow.Name = "SlotRow"
slotRow.Size = UDim2.new(1, 0, 0, 22)
slotRow.Position = UDim2.fromOffset(0, 48)
slotRow.BackgroundTransparency = 1
slotRow.Parent = weaponHud

local slot1Label = makeLabel({
	Name = "Slot1",
	Parent = slotRow,
	Text = "[1] Empty",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.TextMuted,
	BackgroundColor3 = THEME.CardBg,
	BackgroundTransparency = 0.2,
	Size = UDim2.new(0.48, 0, 1, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
})
addCorner(slot1Label, 5)

local slot2Label = makeLabel({
	Name = "Slot2",
	Parent = slotRow,
	Text = "[2] Empty",
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextColor3 = THEME.TextMuted,
	BackgroundColor3 = THEME.CardBg,
	BackgroundTransparency = 0.2,
	Size = UDim2.new(0.48, 0, 1, 0),
	Position = UDim2.new(0.52, 0, 0, 0),
	TextXAlignment = Enum.TextXAlignment.Center,
})
addCorner(slot2Label, 5)

-- Minimal Tactical Center Crosshair (4 crisp thin white ticks, visible ONLY while armed)
local crosshairFrame = Instance.new("Frame")
crosshairFrame.Name = "TacticalCrosshair"
crosshairFrame.Size = UDim2.fromOffset(32, 32)
crosshairFrame.Position = UDim2.fromScale(0.5, 0.5)
crosshairFrame.AnchorPoint = Vector2.new(0.5, 0.5)
crosshairFrame.BackgroundTransparency = 1
crosshairFrame.Visible = false
crosshairFrame.ZIndex = 38
crosshairFrame.Parent = ScreenGui

local crosshairTicks: { Frame } = {}
local function makeCrosshairTick(name: string, size: UDim2, pos: UDim2): Frame
	local tick = Instance.new("Frame")
	tick.Name = name
	tick.Size = size
	tick.Position = pos
	tick.AnchorPoint = Vector2.new(0.5, 0.5)
	tick.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	tick.BackgroundTransparency = 0.08
	tick.BorderSizePixel = 0
	tick.ZIndex = 38
	tick.Parent = crosshairFrame
	addStroke(tick, Color3.fromRGB(0, 0, 0), 1, 0.55)
	table.insert(crosshairTicks, tick)
	return tick
end

local tickTop = makeCrosshairTick("Top", UDim2.fromOffset(2, 8), UDim2.new(0.5, 0, 0.5, -10))
local tickBottom = makeCrosshairTick("Bottom", UDim2.fromOffset(2, 8), UDim2.new(0.5, 0, 0.5, 10))
local tickLeft = makeCrosshairTick("Left", UDim2.fromOffset(8, 2), UDim2.new(0.5, -10, 0.5, 0))
local tickRight = makeCrosshairTick("Right", UDim2.fromOffset(8, 2), UDim2.new(0.5, 10, 0.5, 0))

-- Hitmarker X at cursor/center
local hitmarkerFrame = Instance.new("Frame")
hitmarkerFrame.Name = "Hitmarker"
hitmarkerFrame.Size = UDim2.fromOffset(22, 22)
hitmarkerFrame.Position = UDim2.fromScale(0.5, 0.5)
hitmarkerFrame.AnchorPoint = Vector2.new(0.5, 0.5)
hitmarkerFrame.BackgroundTransparency = 1
hitmarkerFrame.Visible = false
hitmarkerFrame.ZIndex = 40
hitmarkerFrame.Parent = ScreenGui

local function makeHitLine(rot: number)
	local line = Instance.new("Frame")
	line.Size = UDim2.fromOffset(18, 2)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Rotation = rot
	line.BackgroundColor3 = THEME.Crimson
	line.BorderSizePixel = 0
	line.ZIndex = 40
	line.Parent = hitmarkerFrame
end
makeHitLine(45)
makeHitLine(-45)

local hitmarkerToken = 0
local function flashHitmarker()
	hitmarkerToken += 1
	local myToken = hitmarkerToken

	-- Flash crosshair ticks crimson red
	for _, tick in ipairs(crosshairTicks) do
		tick.BackgroundColor3 = THEME.Crimson
	end

	local mouseLoc = UserInputService:GetMouseLocation()
	hitmarkerFrame.Position = UDim2.fromOffset(mouseLoc.X, mouseLoc.Y - 36)
	hitmarkerFrame.Visible = true

	task.delay(0.14, function()
		if hitmarkerToken == myToken then
			hitmarkerFrame.Visible = false
			for _, tick in ipairs(crosshairTicks) do
				tick.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			end
		end
	end)
end

local function pulseCrosshairKick()
	tickTop.Position = UDim2.new(0.5, 0, 0.5, -14)
	tickBottom.Position = UDim2.new(0.5, 0, 0.5, 14)
	tickLeft.Position = UDim2.new(0.5, -14, 0.5, 0)
	tickRight.Position = UDim2.new(0.5, 14, 0.5, 0)
	local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(tickTop, ti, { Position = UDim2.new(0.5, 0, 0.5, -10) }):Play()
	TweenService:Create(tickBottom, ti, { Position = UDim2.new(0.5, 0, 0.5, 10) }):Play()
	TweenService:Create(tickLeft, ti, { Position = UDim2.new(0.5, -10, 0.5, 0) }):Play()
	TweenService:Create(tickRight, ti, { Position = UDim2.new(0.5, 10, 0.5, 0) }):Play()
end

-- ============================================================================
-- WEAPON MANAGEMENT, 3D HELD WEAPON SYNC & FIRING
-- ============================================================================

local function isModalOpen(): boolean
	return shopOpen or inventoryOpen or rouletteOpen or promptBribeModal.Visible or bribeOfferModal.Visible
end

local function syncHeldWeapon3D(force: boolean?)
	local active = equippedSlot ~= 0 and weaponSlots[equippedSlot] or nil
	local weaponId: string? = active and active.Id or nil
	if force or weaponId ~= lastSyncedWeaponId then
		lastSyncedWeaponId = weaponId
		Remotes.EquipWeapon:FireServer(weaponId)
	end
end

local function buildWeaponDefFromShop(itemId: string, isAuto: boolean, recoil: number): WeaponDef?
	local item = GameConfig.GetShopItem(itemId)
	if not item then
		return nil
	end
	return {
		Id = item.Id,
		Name = item.Name,
		Damage = item.Damage or 20,
		FireRate = item.FireRate or 0.25,
		MagSize = item.MagSize or 12,
		Range = item.Range or 140,
		Auto = isAuto,
		Recoil = recoil,
	}
end

local function refreshAvailableWeapons()
	if playerState.Role == GameConfig.Roles.Police then
		local p1 = GameConfig.PoliceWeapons.PolicePistol
		local p2 = GameConfig.PoliceWeapons.Taser
		weaponSlots[1] = {
			Id = p1.Id,
			Name = p1.Name,
			Damage = p1.Damage,
			FireRate = p1.FireRate,
			MagSize = p1.MagSize,
			Range = p1.Range,
			Auto = false,
			Recoil = 0.75,
		}
		weaponSlots[2] = {
			Id = p2.Id,
			Name = p2.Name,
			Damage = p2.Damage,
			FireRate = p2.FireRate,
			MagSize = p2.MagSize,
			Range = p2.Range,
			Auto = false,
			Recoil = 0.35,
		}
	else
		local owned = playerState.OwnedItems or {}
		weaponSlots[1] = owned.Pistol and buildWeaponDefFromShop("Pistol", false, 0.85) or nil
		weaponSlots[2] = owned.TacticalRifle and buildWeaponDefFromShop("TacticalRifle", true, 0.55) or nil
	end

	for slot = 1, 2 do
		local w = weaponSlots[slot]
		if w and ammoByWeapon[w.Id] == nil then
			ammoByWeapon[w.Id] = w.MagSize
		end
	end

	if equippedSlot ~= 0 and weaponSlots[equippedSlot] == nil then
		equippedSlot = 0
		isReloading = false
		syncHeldWeapon3D(false)
	end
end

local function updateWeaponHUD()
	local w1 = weaponSlots[1]
	local w2 = weaponSlots[2]

	slot1Label.Text = w1 and ("[1] " .. w1.Name) or "[1] Locked"
	slot1Label.BackgroundColor3 = (equippedSlot == 1 and w1) and THEME.Cyan or THEME.CardBg
	slot1Label.TextColor3 = (equippedSlot == 1 and w1) and Color3.fromRGB(10, 16, 22) or THEME.TextMuted

	slot2Label.Text = w2 and ("[2] " .. w2.Name) or "[2] Locked"
	slot2Label.BackgroundColor3 = (equippedSlot == 2 and w2) and THEME.Cyan or THEME.CardBg
	slot2Label.TextColor3 = (equippedSlot == 2 and w2) and Color3.fromRGB(10, 16, 22) or THEME.TextMuted

	local active = equippedSlot ~= 0 and weaponSlots[equippedSlot] or nil
	crosshairFrame.Visible = (active ~= nil) and not isModalOpen()

	if not active then
		weaponNameLabel.Text = "UNARMED"
		weaponNameLabel.TextColor3 = THEME.TextMuted
		if w1 or w2 then
			ammoStatusLabel.Text = "Press [1] or [2] to equip  |  [Q] Holster"
		else
			ammoStatusLabel.Text = "Buy weapons in [B] Black Market"
		end
		ammoStatusLabel.TextColor3 = THEME.TextMuted
		return
	end

	weaponNameLabel.Text = string.upper(active.Name)
	weaponNameLabel.TextColor3 = THEME.TextPrimary

	if isReloading then
		local rem = math.max(0, reloadEndTime - os.clock())
		ammoStatusLabel.Text = string.format("RELOADING... %.1fs", rem)
		ammoStatusLabel.TextColor3 = THEME.Amber
	else
		local cur = ammoByWeapon[active.Id] or 0
		ammoStatusLabel.Text = string.format("%d / %d  |  [R] Reload  [Q] Holster", cur, active.MagSize)
		ammoStatusLabel.TextColor3 = cur == 0 and THEME.Crimson or THEME.Cyan
	end
end

holsterWeapon = function()
	if equippedSlot == 0 then
		return
	end
	equippedSlot = 0
	isReloading = false
	syncHeldWeapon3D(false)
	updateWeaponHUD()
end

equipSlot = function(slot: number)
	if equippedSlot == slot then
		holsterWeapon()
		return
	end
	if weaponSlots[slot] == nil then
		showToast("WEAPON LOCKED", "Buy weapons in the [B] Black Market first!", "warning", 2.5)
		return
	end
	equippedSlot = slot
	isReloading = false
	syncHeldWeapon3D(false)
	updateWeaponHUD()
end

local function startReload()
	local active = equippedSlot ~= 0 and weaponSlots[equippedSlot] or nil
	if not active or isReloading then
		return
	end
	local cur = ammoByWeapon[active.Id] or 0
	if cur >= active.MagSize then
		return
	end
	isReloading = true
	reloadEndTime = os.clock() + 1.4
	local reloadingWeaponId = active.Id
	local targetMag = active.MagSize
	updateWeaponHUD()

	task.delay(1.4, function()
		if isReloading and equippedSlot ~= 0 then
			local curWeapon = weaponSlots[equippedSlot]
			if curWeapon and curWeapon.Id == reloadingWeaponId then
				ammoByWeapon[reloadingWeaponId] = targetMag
				isReloading = false
				updateWeaponHUD()
			end
		end
	end)
end

local function tryFireWeapon()
	if isModalOpen() or playerState.Surrendered then
		return
	end
	local active = equippedSlot ~= 0 and weaponSlots[equippedSlot] or nil
	if not active or isReloading then
		return
	end
	local now = os.clock()
	if now - lastFireTime < active.FireRate then
		return
	end

	local curAmmo = ammoByWeapon[active.Id] or 0
	if curAmmo <= 0 then
		startReload()
		return
	end

	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or humanoid.Health <= 0 or not hrp then
		return
	end

	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	lastFireTime = now
	ammoByWeapon[active.Id] = curAmmo - 1
	updateWeaponHUD()
	pulseCrosshairKick()
	if active.Id == "Taser" then
		playLocalSound(SOUNDS.TaserZap, 0.45, 1.25)
	elseif active.Id == "TacticalRifle" then
		playLocalSound(SOUNDS.WeaponFire, 0.42, 0.92 + math.random() * 0.08)
	else
		playLocalSound(SOUNDS.WeaponFire, 0.48, 1.12 + math.random() * 0.08)
	end

	-- Subtle upward camera pitch kick on recoil
	local recoilDeg = active.Recoil or 0.7
	cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(recoilDeg), math.rad((math.random() - 0.5) * 0.28), 0)

	local mousePos = UserInputService:GetMouseLocation()
	local unitRay = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
	local rayOrigin = unitRay.Origin
	local rayDir = unitRay.Direction * active.Range

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList: { Instance } = { character }
	local wpFolder = cam:FindFirstChild("RobRunWaypoints")
	if wpFolder then
		table.insert(ignoreList, wpFolder)
	end
	rayParams.FilterDescendantsInstances = ignoreList

	local result = Workspace:Raycast(rayOrigin, rayDir, rayParams)
	local hitPos = result and result.Position or (rayOrigin + rayDir)
	local hitPart: BasePart? = result and result.Instance or nil

	local delta = hitPos - hrp.Position
	local safeDir = delta.Magnitude > 0.01 and delta.Unit or hrp.CFrame.LookVector
	local muzzleOrigin = hrp.Position + Vector3.new(0, 1.4, 0) + safeDir * 1.8

	Remotes.FireWeapon:FireServer(active.Id, muzzleOrigin, hitPos, hitPart)

	if hitPart then
		local model = hitPart:FindFirstAncestorOfClass("Model")
		if model and model ~= character and model:FindFirstChildOfClass("Humanoid") then
			flashHitmarker()
		end
	end

	if ammoByWeapon[active.Id] <= 0 then
		startReload()
	end
end

local function renderTracer(origin: Vector3, hitPos: Vector3, color: Color3?)
	local dist = (hitPos - origin).Magnitude
	if dist < 0.5 or dist > 600 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "RobRunTracer"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = color or THEME.Amber
	beam.Transparency = 0.15
	beam.Size = Vector3.new(0.09, 0.09, dist)
	beam.CFrame = CFrame.lookAt(origin, hitPos) * CFrame.new(0, 0, -dist * 0.5)
	beam.Parent = Workspace.CurrentCamera or Workspace

	TweenService:Create(beam, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
		Size = Vector3.new(0.02, 0.02, dist),
	}):Play()

	Debris:AddItem(beam, 0.09)
end

-- ============================================================================
-- 11. 3-TIER LOW-PC PERFORMANCE PRESET ([P]: HIGH -> MEDIUM -> POTATO)
-- ============================================================================

local savedLighting: {
	GlobalShadows: boolean,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	FogEnd: number,
}? = nil
local savedAtmospheres: { { Instance: Atmosphere, Density: number } } = {}
local savedPostEffects: { { Instance: PostEffect, Enabled: boolean } } = {}
local savedParticles: { { Instance: Instance, Enabled: boolean } } = {}
local graphicsSnapshotted = false

local function setParticleEnabled(inst: Instance, enabled: boolean)
	if
		inst:IsA("ParticleEmitter")
		or inst:IsA("Trail")
		or inst:IsA("Fire")
		or inst:IsA("Smoke")
		or inst:IsA("Sparkles")
	then
		inst.Enabled = enabled
	end
end

local function ensureGraphicsSnapshot()
	if graphicsSnapshotted then
		return
	end
	graphicsSnapshotted = true

	savedLighting = {
		GlobalShadows = Lighting.GlobalShadows,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		FogEnd = Lighting.FogEnd,
	}

	table.clear(savedAtmospheres)
	table.clear(savedPostEffects)
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("PostEffect") then
			table.insert(savedPostEffects, { Instance = child, Enabled = child.Enabled })
		elseif child:IsA("Atmosphere") then
			table.insert(savedAtmospheres, { Instance = child, Density = child.Density })
		end
	end

	table.clear(savedParticles)
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if
			desc:IsA("ParticleEmitter")
			or desc:IsA("Trail")
			or desc:IsA("Fire")
			or desc:IsA("Smoke")
			or desc:IsA("Sparkles")
		then
			table.insert(savedParticles, { Instance = desc, Enabled = desc.Enabled })
		end
	end
end

local function applyPerformancePreset(tierIndex: number, showNotification: boolean)
	ensureGraphicsSnapshot()
	perfTierIndex = tierIndex
	local base = savedLighting

	if tierIndex == 1 then
		-- HIGH: Full shadows, Atmosphere, Bloom, SunRays, ColorCorrection, particles
		if base then
			Lighting.GlobalShadows = base.GlobalShadows
			Lighting.EnvironmentDiffuseScale = base.EnvironmentDiffuseScale
			Lighting.EnvironmentSpecularScale = base.EnvironmentSpecularScale
			Lighting.FogEnd = base.FogEnd
		else
			Lighting.GlobalShadows = true
		end

		for _, entry in ipairs(savedPostEffects) do
			if entry.Instance.Parent then
				entry.Instance.Enabled = entry.Enabled
			end
		end
		for _, atmo in ipairs(savedAtmospheres) do
			if atmo.Instance.Parent then
				atmo.Instance.Density = atmo.Density
			end
		end
		for _, p in ipairs(savedParticles) do
			if p.Instance.Parent then
				setParticleEnabled(p.Instance, p.Enabled)
			end
		end

		fpsBadge.Visible = false
		gfxTierLabel.Text = "[P] HIGH"
		gfxTierLabel.TextColor3 = THEME.Cyan
		fpsPill.BackgroundColor3 = THEME.GlassBg
		fpsPill.TextColor3 = THEME.TextPrimary
		fpsPill.Text = "[P] HIGH"
		if showNotification then
			showToast("GRAPHICS: HIGH", "Full shadows, Atmosphere, Bloom, SunRays & ColorCorrection enabled.", "info", 3.0)
		end
	elseif tierIndex == 2 then
		-- MEDIUM: Shadows OFF, SunRays OFF, Bloom ON, Atmosphere light
		Lighting.GlobalShadows = false
		if base then
			Lighting.EnvironmentDiffuseScale = base.EnvironmentDiffuseScale
			Lighting.EnvironmentSpecularScale = base.EnvironmentSpecularScale
			Lighting.FogEnd = base.FogEnd
		end

		for _, entry in ipairs(savedPostEffects) do
			if entry.Instance.Parent then
				if entry.Instance:IsA("SunRaysEffect") or entry.Instance:IsA("DepthOfFieldEffect") then
					entry.Instance.Enabled = false
				elseif entry.Instance:IsA("BloomEffect") then
					entry.Instance.Enabled = true
				else
					entry.Instance.Enabled = entry.Enabled
				end
			end
		end
		for _, atmo in ipairs(savedAtmospheres) do
			if atmo.Instance.Parent then
				atmo.Instance.Density = math.min(atmo.Density, 0.14)
			end
		end
		for _, p in ipairs(savedParticles) do
			if p.Instance.Parent then
				setParticleEnabled(p.Instance, p.Enabled)
			end
		end

		fpsBadge.Visible = true
		fpsBadge.Text = "GFX: MEDIUM"
		fpsBadge.BackgroundColor3 = THEME.Amber
		gfxTierLabel.Text = "[P] MED"
		gfxTierLabel.TextColor3 = THEME.Amber
		fpsPill.BackgroundColor3 = THEME.Amber
		fpsPill.TextColor3 = Color3.fromRGB(18, 14, 6)
		fpsPill.Text = "[P] MED"
		if showNotification then
			showToast("GRAPHICS: MEDIUM", "Shadows & SunRays disabled, Bloom & light Atmosphere active.", "warning", 3.2)
		end
	else
		-- POTATO: Shadows OFF, ALL post-FX OFF, Atmosphere density 0, ALL particles/trails OFF
		Lighting.GlobalShadows = false
		Lighting.EnvironmentDiffuseScale = 0
		Lighting.EnvironmentSpecularScale = 0
		Lighting.FogEnd = math.max(base and base.FogEnd or Lighting.FogEnd, 10000)

		for _, entry in ipairs(savedPostEffects) do
			if entry.Instance.Parent then
				entry.Instance.Enabled = false
			end
		end
		for _, atmo in ipairs(savedAtmospheres) do
			if atmo.Instance.Parent then
				atmo.Instance.Density = 0
			end
		end
		for _, p in ipairs(savedParticles) do
			if p.Instance.Parent then
				setParticleEnabled(p.Instance, false)
			end
		end

		fpsBadge.Visible = true
		fpsBadge.Text = "GFX: POTATO"
		fpsBadge.BackgroundColor3 = THEME.Emerald
		gfxTierLabel.Text = "[P] POTATO"
		gfxTierLabel.TextColor3 = THEME.Emerald
		fpsPill.BackgroundColor3 = THEME.Emerald
		fpsPill.TextColor3 = Color3.fromRGB(10, 24, 16)
		fpsPill.Text = "[P] POTATO"
		if showNotification then
			showToast("GRAPHICS: POTATO", "Max FPS mode! All shadows, post-FX, atmosphere & particles disabled.", "success", 3.5)
		end
	end
end

local function cyclePerformancePreset()
	local nextTier = (perfTierIndex % 3) + 1
	applyPerformancePreset(nextTier, true)
end

-- ============================================================================
-- HUD STATE SYNC
-- ============================================================================

local function updateHUD()
	local role = playerState.Role or GameConfig.Roles.Citizen
	local maskOn = playerState.MaskOn == true
	local surrendered = playerState.Surrendered == true
	local wanted = math.clamp(tonumber(playerState.WantedLevel) or 0, 0, 5)
	local bankCash = tonumber(playerState.BankCash) or 0
	local pocketCash = tonumber(playerState.PocketCash) or 0
	local debt = tonumber(playerState.Debt)
	if debt == nil then
		debt = GameConfig.StartingData.Debt
	end
	local bagVal = tonumber(playerState.BagValue) or 0
	local bagCap = math.max(1, tonumber(playerState.BagCapacity) or 2500)

	-- Role Pill
	if role == GameConfig.Roles.Police then
		rolePill.Text = "LBPD POLICE"
		rolePill.BackgroundColor3 = THEME.RoyalBlue
		rolePillStroke.Color = THEME.RoyalBlue
		accentStripe.BackgroundColor3 = THEME.RoyalBlue
	elseif role == GameConfig.Roles.Criminal or maskOn then
		rolePill.Text = maskOn and "CRIMINAL [MASKED]" or "CRIMINAL"
		rolePill.BackgroundColor3 = THEME.Crimson
		rolePillStroke.Color = THEME.Crimson
		accentStripe.BackgroundColor3 = THEME.Crimson
	else
		rolePill.Text = "CITIZEN"
		rolePill.BackgroundColor3 = THEME.Slate
		rolePillStroke.Color = THEME.Slate
		accentStripe.BackgroundColor3 = THEME.Cyan
	end

	-- Wanted Stars
	local starActiveColor = wanted >= 3 and THEME.Crimson or THEME.Amber
	for i = 1, 5 do
		starLabels[i].TextColor3 = i <= wanted and starActiveColor or THEME.StarInactive
	end

	-- Cash & Debt
	bankValueLabel.Text = formatCash(bankCash)
	pocketValueLabel.Text = formatCash(pocketCash)
	shopCashSummary.Text = string.format("BANK: %s  |  POCKET: %s", formatCash(bankCash), formatCash(pocketCash))
	rouletteCashLabel.Text = "POCKET: " .. formatCash(pocketCash)

	if debt <= 0 then
		debtValueLabel.Text = "PAID OFF!"
		debtValueLabel.TextColor3 = THEME.Emerald
		debtStroke.Color = THEME.Emerald
	else
		debtValueLabel.Text = "DEBT: " .. formatCash(debt)
		debtValueLabel.TextColor3 = THEME.Crimson
		debtStroke.Color = THEME.Crimson
	end

	-- Duffel Bag Bar
	bagTextLabel.Text = string.format("DUFFEL BAG: %s / %s", formatCash(bagVal), formatCash(bagCap))
	local ratio = math.clamp(bagVal / bagCap, 0, 1)
	local bagColor = THEME.Cyan
	if ratio >= 0.8 then
		bagColor = THEME.Gold
	elseif ratio >= 0.45 then
		bagColor = THEME.Emerald
	end
	TweenService:Create(bagBarFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(ratio, 0, 1, 0),
		BackgroundColor3 = bagColor,
	}):Play()

	-- Action Pill States
	maskPill.Text = maskOn and "[M] Mask: ON" or "[M] Mask: OFF"
	maskPill.BackgroundColor3 = maskOn and THEME.Crimson or THEME.GlassBg

	surrenderPill.Text = surrendered and "[X] Surrendered" or "[X] Surrender"
	surrenderPill.BackgroundColor3 = surrendered and THEME.Amber or THEME.GlassBg
	surrenderPill.TextColor3 = surrendered and Color3.fromRGB(18, 14, 6) or THEME.TextPrimary

	refreshAvailableWeapons()
	updateWeaponHUD()
	if shopOpen then
		rebuildShopItems()
	end
	if inventoryOpen then
		rebuildInventoryModal()
	end
end

-- ============================================================================
-- CLICKABLE KEYBIND PILLS
-- ============================================================================

local function toggleCrouch()
	if playerState.Surrendered then
		isCrouching = false
		return
	end
	isCrouching = not isCrouching
	crouchPill.BackgroundColor3 = isCrouching and THEME.Cyan or THEME.GlassBg
	crouchPill.TextColor3 = isCrouching and Color3.fromRGB(10, 16, 22) or THEME.TextPrimary
end

inventoryPill.MouseButton1Click:Connect(function()
	setInventoryOpen(not inventoryOpen)
end)

shopPill.MouseButton1Click:Connect(function()
	setShopOpen(not shopOpen)
end)

gpsPill.MouseButton1Click:Connect(function()
	toggleGps()
end)

maskPill.MouseButton1Click:Connect(function()
	Remotes.ToggleMask:FireServer()
end)

crouchPill.MouseButton1Click:Connect(function()
	toggleCrouch()
end)

surrenderPill.MouseButton1Click:Connect(function()
	Remotes.ToggleSurrender:FireServer()
end)

weaponPill.MouseButton1Click:Connect(function()
	if equippedSlot == 0 then
		equipSlot(weaponSlots[1] and 1 or 2)
	elseif equippedSlot == 1 then
		if weaponSlots[2] then
			equipSlot(2)
		else
			holsterWeapon()
		end
	else
		holsterWeapon()
	end
end)

sirenPill.MouseButton1Click:Connect(function()
	Remotes.ToggleSiren:FireServer()
end)

fpsPill.MouseButton1Click:Connect(function()
	cyclePerformancePreset()
end)

fpsCounterBtn.MouseButton1Click:Connect(function()
	cyclePerformancePreset()
end)

-- ============================================================================
-- INPUT HANDLING (Tab/I/B/G/M/C/X/H/P/R/1/2/Q + Escape)
-- ============================================================================

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if not gameProcessed and not isModalOpen() then
			mouseButtonDown = true
			tryFireWeapon()
		end
		return
	end

	if gameProcessed then
		return
	end

	local key = input.KeyCode
	if key == Enum.KeyCode.Tab or key == Enum.KeyCode.I then
		setInventoryOpen(not inventoryOpen)
	elseif key == Enum.KeyCode.B then
		setShopOpen(not shopOpen)
	elseif key == Enum.KeyCode.G then
		toggleGps()
	elseif key == Enum.KeyCode.M then
		Remotes.ToggleMask:FireServer()
	elseif key == Enum.KeyCode.C then
		toggleCrouch()
	elseif key == Enum.KeyCode.X then
		Remotes.ToggleSurrender:FireServer()
	elseif key == Enum.KeyCode.H then
		Remotes.ToggleSiren:FireServer()
	elseif key == Enum.KeyCode.P then
		cyclePerformancePreset()
	elseif key == Enum.KeyCode.One then
		equipSlot(1)
	elseif key == Enum.KeyCode.Two then
		equipSlot(2)
	elseif key == Enum.KeyCode.Q then
		holsterWeapon()
	elseif key == Enum.KeyCode.R then
		startReload()
	elseif key == Enum.KeyCode.Escape then
		if shopOpen then
			setShopOpen(false)
		elseif inventoryOpen then
			setInventoryOpen(false)
		elseif rouletteOpen then
			setRouletteOpen(false)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseButtonDown = false
	end
end)

-- ============================================================================
-- REMOTE LISTENERS (SERVER -> CLIENT)
-- ============================================================================

local hasReceivedInitialSync = false

Remotes.StateSync.OnClientEvent:Connect(function(newState: { [string]: any })
	if type(newState) ~= "table" then
		return
	end
	if hasReceivedInitialSync then
		local prevBag = tonumber(playerState.BagValue) or 0
		local nextBag = tonumber(newState.BagValue) or 0
		local prevTotalCash = (tonumber(playerState.PocketCash) or 0) + (tonumber(playerState.BankCash) or 0)
		local nextTotalCash = (tonumber(newState.PocketCash) or 0) + (tonumber(newState.BankCash) or 0)
		if (prevBag > 0 and nextBag == 0 and nextTotalCash > prevTotalCash) or (nextTotalCash - prevTotalCash >= 50 and not rouletteOpen) then
			playLocalSound(SOUNDS.CashChime, 0.45, 1.05)
		end
	end
	hasReceivedInitialSync = true

	playerState = newState
	if playerState.Surrendered then
		isCrouching = false
		crouchPill.BackgroundColor3 = THEME.GlassBg
		crouchPill.TextColor3 = THEME.TextPrimary
	end
	updateHUD()
end)

Remotes.Notify.OnClientEvent:Connect(function(title: string, message: string, kind: string?)
	showToast(tostring(title or "INFO"), tostring(message or ""), kind, 4.5)
end)

Remotes.CrimeAlert.OnClientEvent:Connect(function(alertData: { [string]: any })
	if type(alertData) ~= "table" then
		return
	end
	local title = alertData.title or alertData.Title or "CRIME IN PROGRESS!"
	local pos = alertData.position or alertData.Position
	local duration = tonumber(alertData.duration or alertData.Duration) or 20
	if typeof(pos) ~= "Vector3" then
		return
	end
	createWaypointMarker(tostring(title), pos, THEME.Crimson, false, duration)
	addRadarCrimeBlip(pos, duration)
	playLocalSound(SOUNDS.CrimePing, 0.48, 1.0)
	showToast("CRIME ALERT", tostring(title), "danger", 5.0)
end)

Remotes.WeaponFX.OnClientEvent:Connect(function(origin: Vector3, hitPos: Vector3, color: Color3?)
	if typeof(origin) == "Vector3" and typeof(hitPos) == "Vector3" then
		renderTracer(origin, hitPos, color)
	end
end)

Remotes.OpenRoulette.OnClientEvent:Connect(function()
	setRouletteOpen(true)
end)

Remotes.RouletteResult.OnClientEvent:Connect(function(res: { [string]: any })
	rouletteSpinning = false
	rouletteSpinToken += 1
	if type(res) ~= "table" then
		return
	end
	local landedNum = tonumber(res.number or res.Number) or 0
	local landedColor = string.upper(tostring(res.color or res.Color or "RED"))
	local won = (res.won == true) or (res.Won == true)
	local payout = tonumber(res.payout or res.Payout) or 0

	if won then
		rouletteResultLabel.Text = string.format("LANDED ON %d %s — WON %s!", landedNum, landedColor, formatCash(payout))
		rouletteResultLabel.TextColor3 = THEME.Emerald
		rouletteBannerStroke.Color = THEME.Emerald
		playLocalSound(SOUNDS.RouletteWin, 0.55, 1.05)
	else
		rouletteResultLabel.Text = string.format("LANDED ON %d %s — BUST!", landedNum, landedColor)
		rouletteResultLabel.TextColor3 = THEME.Crimson
		rouletteBannerStroke.Color = THEME.Crimson
		playLocalSound(SOUNDS.RouletteBust, 0.4, 0.85)
	end
	rouletteCashLabel.Text = "POCKET: " .. formatCash(playerState.PocketCash)
end)

Remotes.PromptBribe.OnClientEvent:Connect(function(copUserId: number, copName: string, maxCash: number?)
	activePromptCopId = copUserId
	local cashAvail = tonumber(maxCash) or ((tonumber(playerState.PocketCash) or 0) + (tonumber(playerState.BankCash) or 0))
	activePromptMaxCash = cashAvail
	promptBribeDesc.Text = string.format(
		"Officer %s has cuffed you!\nAvailable Cash: %s",
		tostring(copName or "LBPD"),
		formatCash(cashAvail)
	)
	for _, info in ipairs(bribeAmountButtons) do
		local canAfford = cashAvail >= info.Amount
		info.Button.Active = canAfford
		info.Button.AutoButtonColor = canAfford
		info.Button.BackgroundTransparency = canAfford and 0.12 or 0.72
		info.Button.TextTransparency = canAfford and 0 or 0.5
	end
	setShopOpen(false)
	setInventoryOpen(false)
	setRouletteOpen(false)
	promptBribeModal.Visible = true
end)

Remotes.BribeOffer.OnClientEvent:Connect(function(criminalUserId: number, criminalName: string, amount: number)
	activeOfferCriminalId = criminalUserId
	bribeOfferDesc.Text = string.format(
		"%s offers %s BRIBE",
		tostring(criminalName or "Suspect"),
		formatCash(amount)
	)
	setShopOpen(false)
	setInventoryOpen(false)
	setRouletteOpen(false)
	bribeOfferModal.Visible = true
end)

-- ============================================================================
-- CHARACTER RESPAWN & MAIN RENDER LOOP
-- ============================================================================

local function isSeatedInPoliceCruiser(humanoid: Humanoid): boolean
	local seat = humanoid.SeatPart
	if not seat then
		return false
	end
	local model = seat:FindFirstAncestorOfClass("Model")
	if not model then
		return false
	end
	if model:GetAttribute("IsPoliceVehicle") == true then
		return true
	end
	local lower = string.lower(model.Name)
	return string.find(lower, "police", 1, true) ~= nil or string.find(lower, "cruiser", 1, true) ~= nil
end

LocalPlayer.CharacterAdded:Connect(function()
	isCrouching = false
	isReloading = false
	stamina = maxStamina
	crouchPill.BackgroundColor3 = THEME.GlassBg
	crouchPill.TextColor3 = THEME.TextPrimary
	updateWeaponHUD()

	-- Re-sync 3D held weapon on respawn if a weapon is equipped
	if equippedSlot ~= 0 and weaponSlots[equippedSlot] ~= nil then
		task.delay(0.2, function()
			syncHeldWeapon3D(true)
		end)
	else
		lastSyncedWeaponId = nil
	end
end)

-- Live District & Safe Zone Banner updater (every 0.4s)
task.spawn(function()
	while true do
		local character = LocalPlayer.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			updateDistrictBanner(hrp.Position)
		end
		task.wait(0.4)
	end
end)

local fpsFrameCount = 0
local fpsTimeAccum = 0
local radarUpdateAccum = 0

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local pulseAlpha = 0.5 + 0.5 * math.sin(now * 10)
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- 0. Rolling Average FPS Counter (updated every 0.5s)
	fpsFrameCount += 1
	fpsTimeAccum += dt
	if fpsTimeAccum >= 0.5 then
		local avgFps = math.max(1, math.floor((fpsFrameCount / fpsTimeAccum) + 0.5))
		fpsFrameCount = 0
		fpsTimeAccum = 0
		fpsCounterLabel.Text = "FPS: " .. tostring(avgFps)
		if avgFps >= 45 then
			fpsCounterLabel.TextColor3 = THEME.Emerald
		elseif avgFps >= 25 then
			fpsCounterLabel.TextColor3 = THEME.Amber
		else
			fpsCounterLabel.TextColor3 = THEME.Crimson
		end
	end

	-- 1. Movement, Stamina, Crouch, Police Siren Pill & Vehicle Speedometer HUD
	if humanoid and humanoid.Health > 0 then
		local shiftHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		local isMoving = humanoid.MoveDirection.Magnitude > 0.1
		local surrendered = playerState.Surrendered == true
		local seatPart = humanoid.SeatPart
		local seated = seatPart ~= nil

		sirenPill.Visible = seated and isSeatedInPoliceCruiser(humanoid)

		if seatPart and seatPart:IsA("VehicleSeat") then
			setSpeedoVisible(true)
			local vehName, maxKmh, isPolice, sirenOn = getVehicleHudInfo(seatPart)
			speedoVehName.Text = vehName
			speedoSirenBadge.Visible = isPolice
			if isPolice then
				if sirenOn then
					speedoSirenBadge.Text = "SIREN: ON"
					speedoSirenBadge.BackgroundColor3 = pulseAlpha > 0.5 and THEME.Crimson or THEME.RoyalBlue
					speedoStroke.Color = pulseAlpha > 0.5 and THEME.Crimson or THEME.RoyalBlue
				else
					speedoSirenBadge.Text = "[H] SIREN"
					speedoSirenBadge.BackgroundColor3 = THEME.RoyalBlue
					speedoStroke.Color = THEME.RoyalBlue
				end
			else
				speedoStroke.Color = THEME.Cyan
			end

			local kmh = math.floor(seatPart.AssemblyLinearVelocity.Magnitude * 1.45)
			speedoDigits.Text = tostring(kmh)
			local targetRatio = math.clamp(kmh / math.max(1, maxKmh), 0, 1)
			speedoDisplayedRatio += (targetRatio - speedoDisplayedRatio) * math.clamp(dt * 12, 0, 1)
			speedoBarFill.Size = UDim2.new(speedoDisplayedRatio, 0, 1, 0)
			if speedoDisplayedRatio >= 0.85 then
				speedoBarFill.BackgroundColor3 = THEME.Crimson
			elseif speedoDisplayedRatio >= 0.55 then
				speedoBarFill.BackgroundColor3 = THEME.Amber
			else
				speedoBarFill.BackgroundColor3 = THEME.Cyan
			end
		else
			setSpeedoVisible(false)
		end

		if surrendered then
			isSprinting = false
			isCrouching = false
			humanoid.WalkSpeed = 6
		elseif seated then
			isSprinting = false
			stamina = math.min(maxStamina, stamina + 20 * dt)
		else
			local canSprint = shiftHeld and isMoving and not isCrouching and (isSprinting and stamina > 0.5 or stamina > 5)
			if canSprint then
				isSprinting = true
				humanoid.WalkSpeed = 24
				stamina = math.max(0, stamina - 24 * dt)
			else
				isSprinting = false
				humanoid.WalkSpeed = isCrouching and 10 or 16
				local regenRate = isMoving and 12 or 20
				stamina = math.min(maxStamina, stamina + regenRate * dt)
			end
		end

		local targetOffset = (isCrouching and not seated) and Vector3.new(0, -1.3, 0) or Vector3.zero
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(targetOffset, math.clamp(dt * 12, 0, 1))
	else
		sirenPill.Visible = false
		setSpeedoVisible(false)
	end

	-- Update Stamina Bar visuals
	local stamRatio = math.clamp(stamina / maxStamina, 0, 1)
	staminaBarFill.Size = UDim2.new(stamRatio, 0, 1, 0)
	if stamRatio < 0.25 then
		staminaBarFill.BackgroundColor3 = THEME.Crimson
	elseif stamRatio < 0.55 then
		staminaBarFill.BackgroundColor3 = THEME.Amber
	else
		staminaBarFill.BackgroundColor3 = THEME.Cyan
	end

	-- 2. Auto-fire support & crosshair visibility sync
	local hasActiveWeapon = equippedSlot ~= 0 and weaponSlots[equippedSlot] ~= nil
	crosshairFrame.Visible = hasActiveWeapon and not isModalOpen()

	if mouseButtonDown and not isModalOpen() and hasActiveWeapon then
		local active = weaponSlots[equippedSlot]
		if active and active.Auto then
			tryFireWeapon()
		end
	end

	if isReloading then
		updateWeaponHUD()
	end

	-- 3. 3D Waypoints distance, fade & pulsing siren
	local playerPos = hrp and hrp.Position or (Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position)

	for i = #activeWaypoints, 1, -1 do
		local wp = activeWaypoints[i]
		if (wp.ExpiresAt and now >= wp.ExpiresAt) or not wp.Part.Parent then
			if wp.Part.Parent then
				wp.Part:Destroy()
			end
			table.remove(activeWaypoints, i)
		else
			if playerPos then
				local dist = math.floor((wp.Part.Position - playerPos).Magnitude)
				wp.DistanceLabel.Text = tostring(dist) .. "m"
				if wp.IsLandmark then
					wp.Billboard.Enabled = gpsEnabled and dist > 26
				end
			end
			if wp.PulseDot then
				wp.PulseDot.BackgroundColor3 = THEME.Crimson:Lerp(Color3.fromRGB(255, 160, 160), pulseAlpha)
			end
		end
	end

	-- 4. 2D Tactical Minimap / Radar (throttled 15 Hz for ultra-low CPU)
	radarUpdateAccum += dt
	if radarUpdateAccum >= (1 / 15) then
		radarUpdateAccum = 0
		if hrp then
			local u, v = worldToRadar(hrp.Position.X, hrp.Position.Z)
			playerRadarArrow.Position = UDim2.fromScale(u, v)
			local look = hrp.CFrame.LookVector
			playerRadarArrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
		end

		for i = #radarCrimeBlips, 1, -1 do
			local blip = radarCrimeBlips[i]
			if now >= blip.ExpiresAt or not blip.Core.Parent then
				if blip.Core.Parent then
					blip.Core:Destroy()
				end
				if blip.Halo.Parent then
					blip.Halo:Destroy()
				end
				table.remove(radarCrimeBlips, i)
			else
				local haloSize = math.floor(10 + 8 * pulseAlpha)
				blip.Halo.Size = UDim2.fromOffset(haloSize, haloSize)
				blip.Halo.BackgroundTransparency = 0.25 + 0.60 * pulseAlpha
				blip.Core.BackgroundColor3 = THEME.Crimson:Lerp(Color3.fromRGB(255, 190, 190), pulseAlpha)
			end
		end
	end
end)

-- ============================================================================
-- INITIALIZATION ON SPAWN
-- ============================================================================

updateHUD()

-- Sync state from server on frame 1
Remotes.RequestSync:FireServer()

-- 6-second welcome toast
showToast(
	"ROB RUN v3 // LOOTY BAY",
	"Welcome to ROB RUN v3! Use [Tab] Bag, [B] Market, [M] Mask, [G] GPS, or [P] to cycle HIGH / MED / POTATO graphics.",
	"info",
	6.0
)
