--!strict
-- RobberySystem.server.luau (Script in ServerScriptService)
-- Handles all robbery targets, lockpick bonuses, ski-mask validation, alarms & 3D crime alerts,
-- Central Bank Vault door hacking, and dropped duffel bags on death.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PlayerStore = require(ServerScriptService:WaitForChild("PlayerStore"))
local AntiCheat = require(ServerScriptService:WaitForChild("AntiCheat"))

-- Ensure DroppedLoot container exists in Workspace
local function getDroppedLootFolder(): Folder
	local existing = Workspace:FindFirstChild("DroppedLoot")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "DroppedLoot"
	folder.Parent = Workspace
	return folder
end

local droppedLootFolder = getDroppedLootFolder()

-- Resolve a BasePart anchor from a Part or Model
local function getTargetPart(target: Instance): BasePart?
	if target:IsA("BasePart") then
		return target
	end
	if target:IsA("Model") then
		if target.PrimaryPart then
			return target.PrimaryPart
		end
		return target:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

-- Collect all BaseParts belonging to a target for dimming/restoring visuals
local function collectVisualParts(target: Instance): { BasePart }
	local parts: { BasePart } = {}
	if target:IsA("BasePart") then
		table.insert(parts, target)
	else
		for _, desc in ipairs(target:GetDescendants()) do
			if desc:IsA("BasePart") then
				table.insert(parts, desc)
			end
		end
	end
	return parts
end

-- Flash a red alarm PointLight on a BasePart for `duration` seconds
local function flashAlarmLight(anchorPart: BasePart, duration: number)
	if not anchorPart or not anchorPart.Parent then
		return
	end

	local existing = anchorPart:FindFirstChild("RobberyAlarmLight")
	if existing then
		existing:Destroy()
	end

	local light = Instance.new("PointLight")
	light.Name = "RobberyAlarmLight"
	light.Color = Color3.fromRGB(239, 68, 68)
	light.Range = 22
	light.Brightness = 4
	light.Parent = anchorPart

	task.spawn(function()
		local elapsed = 0
		local interval = 0.35
		while elapsed < duration and light.Parent ~= nil and anchorPart.Parent ~= nil do
			light.Enabled = not light.Enabled
			task.wait(interval)
			elapsed += interval
		end
		if light.Parent then
			light:Destroy()
		end
	end)
end

-- Create or remove a "ROBBED" BillboardGui indicator on a target on cooldown
local function createRobbedIndicator(anchorPart: BasePart): BillboardGui
	local existing = anchorPart:FindFirstChild("RobbedIndicator")
	if existing and existing:IsA("BillboardGui") then
		existing:Destroy()
	end

	local bill = Instance.new("BillboardGui")
	bill.Name = "RobbedIndicator"
	bill.Size = UDim2.new(0, 110, 0, 28)
	bill.StudsOffset = Vector3.new(0, math.max(2.2, anchorPart.Size.Y * 0.5 + 1.2), 0)
	bill.AlwaysOnTop = false
	bill.MaxDistance = 55
	bill.Parent = anchorPart

	local label = Instance.new("TextLabel")
	label.Name = "StatusLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(127, 29, 29)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(254, 202, 202)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "ROBBED"
	label.Parent = bill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label

	return bill
end

-- Validate whether a player can perform a criminal action (robbery / vault hack)
local function validateCriminalAction(player: Player, requireBagSpace: boolean): (boolean, any)
	local profile = PlayerStore.GetProfile(player)

	if profile.Role == GameConfig.Roles.Police then
		PlayerStore.Notify(player, "On Duty", "You are on Police duty!", "warning")
		return false, profile
	end

	if not profile.MaskOn then
		PlayerStore.Notify(player, "Mask Required", "Put on your Ski Mask [M] to commit crimes!", "warning")
		return false, profile
	end

	if profile.Surrendered then
		PlayerStore.Notify(player, "Surrendered", "Lower your hands before committing crimes!", "warning")
		return false, profile
	end

	if requireBagSpace and profile.BagValue >= profile.BagCapacity then
		PlayerStore.Notify(
			player,
			"Bag Full",
			"Duffel Bag is FULL! Sell loot at Lenny's Motel or Docks Fence.",
			"warning"
		)
		return false, profile
	end

	-- Ensure masked citizens are flagged as Criminals
	if profile.Role == GameConfig.Roles.Citizen then
		profile.Role = GameConfig.Roles.Criminal
	end

	return true, profile
end

--------------------------------------------------------------------------------
-- 1. ROBBERY TARGETS SYSTEM
--------------------------------------------------------------------------------

local wiredTargets: { [Instance]: boolean } = {}
local targetOnCooldown: { [Instance]: boolean } = {}

local function setupRobberyTarget(target: Instance)
	if wiredTargets[target] then
		return
	end

	local anchorPart = getTargetPart(target)
	if not anchorPart then
		return
	end

	local robberyTypeAttr = target:GetAttribute("RobberyType") or anchorPart:GetAttribute("RobberyType")
	if type(robberyTypeAttr) ~= "string" then
		return
	end

	local cfg = (GameConfig.Robberies :: { [string]: any })[robberyTypeAttr]
	if not cfg then
		warn("[RobberySystem] Unknown RobberyType '" .. robberyTypeAttr .. "' on " .. target:GetFullName())
		return
	end

	wiredTargets[target] = true

	local displayNameAttr = target:GetAttribute("DisplayName") or anchorPart:GetAttribute("DisplayName")
	local displayName = if type(displayNameAttr) == "string" and displayNameAttr ~= ""
		then displayNameAttr
		else cfg.DisplayName

	local prompt = anchorPart:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RobberyPrompt"
		prompt.Parent = anchorPart
	end

	prompt.ActionText = "Rob " .. displayName
	prompt.ObjectText = string.format("$%d - $%d", cfg.MinLoot, cfg.MaxLoot)
	prompt.HoldDuration = cfg.BaseHoldTime
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true

	-- Track active holder to restore BaseHoldTime cleanly after Lockpick speedup
	local activeLockpickHolders = 0

	prompt.PromptButtonHoldBegan:Connect(function(player: Player)
		local profile = PlayerStore.GetProfile(player)
		if profile.Role == GameConfig.Roles.Police then
			PlayerStore.Notify(player, "On Duty", "You are on Police duty!", "warning")
			return
		end
		if not profile.MaskOn then
			PlayerStore.Notify(player, "Mask Required", "Put on your Ski Mask [M] to commit crimes!", "warning")
			return
		end
		if profile.BagValue >= profile.BagCapacity then
			PlayerStore.Notify(
				player,
				"Bag Full",
				"Duffel Bag is FULL! Sell loot at Lenny's Motel or Docks Fence.",
				"warning"
			)
			return
		end

		if profile.OwnedItems and profile.OwnedItems.Lockpick then
			activeLockpickHolders += 1
			prompt.HoldDuration = math.max(0.8, cfg.BaseHoldTime * 0.55)
			prompt:SetAttribute("LockpickActive", true)
		end
	end)

	prompt.PromptButtonHoldEnded:Connect(function(player: Player)
		local profile = PlayerStore.GetProfile(player)
		if profile.OwnedItems and profile.OwnedItems.Lockpick and activeLockpickHolders > 0 then
			activeLockpickHolders = math.max(0, activeLockpickHolders - 1)
		end
		if activeLockpickHolders == 0 then
			prompt.HoldDuration = cfg.BaseHoldTime
			prompt:SetAttribute("LockpickActive", false)
		end
	end)

	prompt.Triggered:Connect(function(player: Player)
		activeLockpickHolders = 0
		prompt.HoldDuration = cfg.BaseHoldTime
		prompt:SetAttribute("LockpickActive", false)

		if not AntiCheat.CheckRateLimit(player, "Rob", 4, 5) then
			return
		end

		if not AntiCheat.CheckDistance(player, anchorPart.Position, 18) then
			AntiCheat.Flag(player, "RobDistance", 1)
			return
		end

		if robberyTypeAttr == "BankVaultGold" and Workspace:GetAttribute("BankVaultOpen") ~= true then
			AntiCheat.Flag(player, "VaultNoclip", 2)
			PlayerStore.Notify(player, "Vault Locked", "Hack the Central Bank Vault terminal first!", "danger")
			return
		end

		if targetOnCooldown[target] then
			return
		end

		local canRob, profile = validateCriminalAction(player, true)
		if not canRob then
			return
		end

		targetOnCooldown[target] = true
		prompt.Enabled = false

		-- Compute loot with optional Pro Lockpick (+20%) and BankDrill (+25% on BankVaultGold)
		local hasLockpick = profile.OwnedItems ~= nil and profile.OwnedItems.Lockpick == true
		local hasBankDrill = robberyTypeAttr == "BankVaultGold"
			and profile.OwnedItems ~= nil
			and profile.OwnedItems.BankDrill == true

		local baseLoot = math.random(cfg.MinLoot, cfg.MaxLoot)
		if hasLockpick then
			baseLoot = math.floor(baseLoot * 1.2)
		end
		if hasBankDrill then
			baseLoot = math.floor(baseLoot * 1.25)
		end

		local remainingCapacity = math.max(0, profile.BagCapacity - profile.BagValue)
		local actualLoot = math.min(baseLoot, remainingCapacity)

		if actualLoot > 0 then
			profile.BagValue += actualLoot
			table.insert(profile.BagItems, {
				Name = cfg.ItemName or displayName,
				Value = actualLoot,
			})
		end
		profile.WantedLevel = math.min(5, (profile.WantedLevel or 0) + (cfg.WantedGain or 1))
		profile.HeistsCompleted = (profile.HeistsCompleted or 0) + 1

		PlayerStore.UpdateBagVisual(player)
		PlayerStore.SyncClient(player)

		local bonusTag = ""
		if hasLockpick then
			bonusTag ..= " (Lockpick +20%)"
		end
		if hasBankDrill then
			bonusTag ..= " (Vault Drill +25%)"
		end
		local fullTag = if profile.BagValue >= profile.BagCapacity then " — Bag FULL!" else ""
		PlayerStore.Notify(
			player,
			displayName .. " Robbed",
			string.format("Stole %s (+$%d)%s%s", cfg.ItemName or displayName, actualLoot, bonusTag, fullTag),
			"success"
		)

		-- Alarm & 3D Crime Alert roll (BankVaultGold is always 100%)
		local alarmChance = cfg.AlarmChance or 0.5
		if robberyTypeAttr == "BankVaultGold" then
			alarmChance = 1.0
		elseif hasLockpick then
			alarmChance = alarmChance * 0.55
		end

		if math.random() <= alarmChance then
			flashAlarmLight(anchorPart, 12)
			PlayerStore.BroadcastCrimeAlert(
				target.Name,
				(cfg.DisplayName or displayName) .. " ROBBERY!",
				anchorPart.Position,
				25
			)
		end

		-- Dim target visuals & add ROBBED indicator during cooldown
		local visualParts = collectVisualParts(target)
		local originalState: { { Part: BasePart, Color: Color3, Material: Enum.Material } } = {}
		for _, part in ipairs(visualParts) do
			table.insert(originalState, {
				Part = part,
				Color = part.Color,
				Material = part.Material,
			})
			part.Color = part.Color:Lerp(Color3.fromRGB(45, 48, 56), 0.65)
			part.Material = Enum.Material.SmoothPlastic
		end

		local indicator = createRobbedIndicator(anchorPart)

		-- Restore target after cooldown
		local cooldownSec = cfg.Cooldown or 45
		task.delay(cooldownSec, function()
			for _, saved in ipairs(originalState) do
				if saved.Part and saved.Part.Parent then
					saved.Part.Color = saved.Color
					saved.Part.Material = saved.Material
				end
			end
			if indicator and indicator.Parent then
				indicator:Destroy()
			end
			targetOnCooldown[target] = nil
			if prompt and prompt.Parent then
				prompt.Enabled = true
			end
		end)
	end)
end

task.spawn(function()
	local robberyTargetsFolder = Workspace:WaitForChild("RobberyTargets")
	for _, child in ipairs(robberyTargetsFolder:GetChildren()) do
		setupRobberyTarget(child)
	end
	robberyTargetsFolder.ChildAdded:Connect(function(child: Instance)
		task.defer(setupRobberyTarget, child)
	end)
end)

--------------------------------------------------------------------------------
-- 2. CENTRAL BANK VAULT DOOR SYSTEM
--------------------------------------------------------------------------------

local vaultInitialized = false
local vaultIsOpen = false
Workspace:SetAttribute("BankVaultOpen", false)

local function tweenDoorInstance(door: Instance, targetCFrame: CFrame, duration: number)
	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	if door:IsA("BasePart") then
		local tween = TweenService:Create(door, tweenInfo, { CFrame = targetCFrame })
		tween:Play()
		return tween
	elseif door:IsA("Model") then
		local cfVal = Instance.new("CFrameValue")
		cfVal.Value = door:GetPivot()
		local conn = cfVal.Changed:Connect(function(newCF: CFrame)
			if door.Parent then
				door:PivotTo(newCF)
			end
		end)
		local tween = TweenService:Create(cfVal, tweenInfo, { Value = targetCFrame })
		tween.Completed:Connect(function()
			conn:Disconnect()
			cfVal:Destroy()
		end)
		tween:Play()
		return tween
	end
	return nil
end

local function setDoorCollision(door: Instance, canCollide: boolean)
	if door:IsA("BasePart") then
		door.CanCollide = canCollide
	else
		for _, desc in ipairs(door:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.CanCollide = canCollide
			end
		end
	end
end

local function tryInitBankVault()
	if vaultInitialized then
		return
	end

	local terminal = Workspace:FindFirstChild("BankVaultTerminal")
	local door = Workspace:FindFirstChild("BankVaultDoor")
	if not terminal or not door then
		return
	end

	local terminalPart = getTargetPart(terminal)
	local doorPart = getTargetPart(door)
	if not terminalPart or not doorPart then
		return
	end

	vaultInitialized = true

	local closedCFrame: CFrame = if door:IsA("Model") then door:GetPivot() else doorPart.CFrame
	local doorHeight = if door:IsA("Model") then door:GetExtentsSize().Y else doorPart.Size.Y
	local openCFrame = closedCFrame * CFrame.new(0, math.max(doorHeight + 0.5, 9), 0)

	local prompt = terminalPart:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "VaultHackPrompt"
		prompt.Parent = terminalPart
	end

	local VAULT_BASE_HOLD_TIME = 4.5
	local VAULT_DRILL_HOLD_TIME = 2.2
	local activeDrillHolders = 0

	prompt.ActionText = "Hack Bank Vault"
	prompt.ObjectText = "Central Bank Security"
	prompt.HoldDuration = VAULT_BASE_HOLD_TIME
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = true

	prompt.PromptButtonHoldBegan:Connect(function(player: Player)
		local profile = PlayerStore.GetProfile(player)
		if profile.Role == GameConfig.Roles.Police then
			PlayerStore.Notify(player, "On Duty", "You are on Police duty!", "warning")
			return
		elseif not profile.MaskOn then
			PlayerStore.Notify(player, "Mask Required", "Put on your Ski Mask [M] to commit crimes!", "warning")
			return
		end

		if profile.OwnedItems and profile.OwnedItems.BankDrill then
			activeDrillHolders += 1
			prompt.HoldDuration = VAULT_DRILL_HOLD_TIME
			prompt:SetAttribute("BankDrillActive", true)
			PlayerStore.Notify(player, "Thermal Vault Drill", "Thermal Vault Drill active!", "info")
		end
	end)

	prompt.PromptButtonHoldEnded:Connect(function(player: Player)
		local profile = PlayerStore.GetProfile(player)
		if profile.OwnedItems and profile.OwnedItems.BankDrill and activeDrillHolders > 0 then
			activeDrillHolders = math.max(0, activeDrillHolders - 1)
		end
		if activeDrillHolders == 0 then
			prompt.HoldDuration = VAULT_BASE_HOLD_TIME
			prompt:SetAttribute("BankDrillActive", false)
		end
	end)

	prompt.Triggered:Connect(function(player: Player)
		activeDrillHolders = 0
		prompt.HoldDuration = VAULT_BASE_HOLD_TIME
		prompt:SetAttribute("BankDrillActive", false)

		if vaultIsOpen then
			return
		end

		if not AntiCheat.CheckDistance(player, terminalPart.Position, 18) then
			AntiCheat.Flag(player, "VaultDistance", 1)
			return
		end

		local canHack, profile = validateCriminalAction(player, false)
		if not canHack then
			return
		end

		vaultIsOpen = true
		Workspace:SetAttribute("BankVaultOpen", true)
		prompt.Enabled = false

		profile.WantedLevel = math.min(5, (profile.WantedLevel or 0) + 2)
		PlayerStore.SyncClient(player)
		PlayerStore.Notify(
			player,
			"Vault Breached!",
			"Central Bank Vault is open for 75 seconds! Grab the gold!",
			"success"
		)

		-- Trigger city-wide breach alert & alarm light
		local doorPos = if door:IsA("Model") then door:GetPivot().Position else doorPart.Position
		flashAlarmLight(terminalPart, 15)
		PlayerStore.BroadcastCrimeAlert("BankVault", "CENTRAL BANK VAULT BREACHED!", doorPos, 40)

		-- Slide vault door open smoothly
		setDoorCollision(door, false)
		tweenDoorInstance(door, openCFrame, 2.5)

		-- Keep open for 75 seconds, then close and reset
		task.delay(75, function()
			if door and door.Parent then
				local closeTween = tweenDoorInstance(door, closedCFrame, 2.5)
				if closeTween then
					closeTween.Completed:Wait()
				else
					task.wait(2.5)
				end
				if door and door.Parent then
					setDoorCollision(door, true)
				end
			end
			vaultIsOpen = false
			Workspace:SetAttribute("BankVaultOpen", false)
			if prompt and prompt.Parent then
				prompt.Enabled = true
			end
		end)
	end)
end

tryInitBankVault()
if not vaultInitialized then
	Workspace.ChildAdded:Connect(function(child: Instance)
		if not vaultInitialized and (child.Name == "BankVaultTerminal" or child.Name == "BankVaultDoor") then
			task.defer(tryInitBankVault)
		end
	end)
end

--------------------------------------------------------------------------------
-- 3. DROPPED LOOT BAG ON DEATH (EXTRACTION RISK-REWARD)
--------------------------------------------------------------------------------

type BagItemEntry = {
	Name: string,
	Value: number,
}

local function spawnDroppedLootBag(
	position: Vector3,
	initialAmount: number,
	dropperName: string,
	droppedItems: { BagItemEntry }?
)
	local amount = math.floor(initialAmount)
	if amount <= 0 then
		return
	end

	-- Preserve itemized loot entries for clean pickup
	local remainingItems: { BagItemEntry } = {}
	if droppedItems then
		for _, entry in ipairs(droppedItems) do
			if type(entry) == "table" and type(entry.Name) == "string" and type(entry.Value) == "number" then
				local val = math.floor(entry.Value)
				if val > 0 then
					table.insert(remainingItems, {
						Name = entry.Name,
						Value = val,
					})
				end
			end
		end
	end

	local bag = Instance.new("Part")
	bag.Name = "DroppedLootBag_" .. dropperName
	bag.Size = Vector3.new(2.2, 1.35, 1.35)
	bag.Position = position + Vector3.new(0, 1.0, 0)
	bag.Anchored = true
	bag.CanCollide = false
	bag.Material = Enum.Material.Neon
	bag.Color = Color3.fromRGB(250, 204, 21)
	bag.Parent = droppedLootFolder

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(250, 204, 21)
	glow.Range = 14
	glow.Brightness = 2.2
	glow.Parent = bag

	local bill = Instance.new("BillboardGui")
	bill.Name = "DroppedLootLabel"
	bill.Size = UDim2.new(0, 170, 0, 34)
	bill.StudsOffset = Vector3.new(0, 2.1, 0)
	bill.AlwaysOnTop = true
	bill.MaxDistance = 75
	bill.Parent = bag

	local label = Instance.new("TextLabel")
	label.Name = "AmountLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(250, 204, 21)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "DROPPED LOOT $" .. tostring(amount)
	label.Parent = bill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = label

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LootBagPrompt"
	prompt.ActionText = "Pick Up / Confiscate"
	prompt.ObjectText = "DROPPED LOOT $" .. tostring(amount)
	prompt.HoldDuration = 1.0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = bag

	local remainingAmount = amount
	local claimed = false

	prompt.Triggered:Connect(function(player: Player)
		if claimed or remainingAmount <= 0 or not bag.Parent then
			return
		end

		local profile = PlayerStore.GetProfile(player)

		-- Police confiscate for a 40% Recovery Bonus straight to BankCash
		if profile.Role == GameConfig.Roles.Police then
			claimed = true
			local bonus = math.floor(remainingAmount * 0.40)
			profile.BankCash += bonus
			PlayerStore.SyncClient(player)
			PlayerStore.Notify(
				player,
				"Loot Confiscated",
				string.format("Recovered $%d in stolen loot! +$%d Police Bonus banked.", remainingAmount, bonus),
				"success"
			)
			bag:Destroy()
			return
		end

		-- Citizens must put on their Ski Mask to claim stolen loot
		if not profile.MaskOn and profile.Role ~= GameConfig.Roles.Criminal then
			PlayerStore.Notify(player, "Mask Required", "Put on your Ski Mask [M] to claim stolen loot!", "warning")
			return
		end

		-- Criminal picks up itemized loot up to BagCapacity
		local space = math.max(0, profile.BagCapacity - profile.BagValue)
		if space <= 0 then
			PlayerStore.Notify(
				player,
				"Bag Full",
				"Duffel Bag is FULL! Sell loot at Lenny's Motel or Docks Fence.",
				"warning"
			)
			return
		end

		local maxTake = math.min(remainingAmount, space)
		local spaceLeft = maxTake
		local taken = 0

		while spaceLeft > 0 and #remainingItems > 0 do
			local item = remainingItems[1]
			if item.Value <= spaceLeft then
				table.remove(remainingItems, 1)
				table.insert(profile.BagItems, {
					Name = item.Name,
					Value = item.Value,
				})
				taken += item.Value
				spaceLeft -= item.Value
			else
				table.insert(profile.BagItems, {
					Name = item.Name,
					Value = spaceLeft,
				})
				item.Value -= spaceLeft
				taken += spaceLeft
				spaceLeft = 0
			end
		end

		if spaceLeft > 0 then
			table.insert(profile.BagItems, {
				Name = "Dropped Duffel Loot",
				Value = spaceLeft,
			})
			taken += spaceLeft
		end

		remainingAmount = math.max(0, remainingAmount - taken)

		if profile.Role == GameConfig.Roles.Citizen then
			profile.Role = GameConfig.Roles.Criminal
		end
		profile.BagValue += taken
		PlayerStore.UpdateBagVisual(player)
		PlayerStore.SyncClient(player)

		PlayerStore.Notify(
			player,
			"Loot Claimed",
			string.format("Picked up $%d from a dropped duffel bag!", taken),
			"success"
		)

		if remainingAmount <= 0 then
			claimed = true
			bag:Destroy()
		else
			label.Text = "DROPPED LOOT $" .. tostring(remainingAmount)
			prompt.ObjectText = "DROPPED LOOT $" .. tostring(remainingAmount)
		end
	end)

	-- Auto-despawn after 90 seconds if unclaimed
	task.delay(90, function()
		if bag and bag.Parent then
			bag:Destroy()
		end
	end)
end

local function hookCharacterDeath(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	local handledDeath = false
	humanoid.Died:Connect(function()
		if handledDeath then
			return
		end
		handledDeath = true

		local profile = PlayerStore.GetProfile(player)
		local droppedValue = math.floor(profile.BagValue or 0)
		if droppedValue <= 0 then
			return
		end

		local root = character:FindFirstChild("HumanoidRootPart")
			or character:FindFirstChild("UpperTorso")
			or character:FindFirstChild("Torso")
			or character:FindFirstChild("Head")

		local dropPos = if root and root:IsA("BasePart") then root.Position else Vector3.new(0, 5, 0)

		-- Snapshot itemized loot before clearing player's bag
		local droppedItems: { BagItemEntry } = {}
		if type(profile.BagItems) == "table" then
			for _, entry in ipairs(profile.BagItems) do
				if type(entry) == "table" and type(entry.Name) == "string" and type(entry.Value) == "number" then
					table.insert(droppedItems, {
						Name = entry.Name,
						Value = math.floor(entry.Value),
					})
				end
			end
		end

		-- Reset player's carried loot and heat
		profile.BagValue = 0
		profile.BagItems = {}
		profile.WantedLevel = 0
		profile.Surrendered = false

		PlayerStore.UpdateBagVisual(player)
		PlayerStore.SyncClient(player)
		PlayerStore.Notify(
			player,
			"Loot Dropped!",
			string.format("You dropped $%d of loot on death!", droppedValue),
			"error"
		)

		spawnDroppedLootBag(dropPos, droppedValue, player.Name, droppedItems)
	end)
end

local function hookPlayer(player: Player)
	if player.Character then
		task.spawn(hookCharacterDeath, player, player.Character)
	end
	player.CharacterAdded:Connect(function(character: Model)
		hookCharacterDeath(player, character)
	end)
end

for _, player in ipairs(Players:GetPlayers()) do
	hookPlayer(player)
end
Players.PlayerAdded:Connect(hookPlayer)
