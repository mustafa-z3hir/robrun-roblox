--!strict
-- DataAndEconomy.server.luau (v2 — ROB RUN: Looty Bay)
-- Manages safe DataStore persistence, player lifecycle/spawning, shop purchases,
-- itemized loot selling, bank deposits, hideout ownership, Lenny's Casino Roulette,
-- $1,000,000 Lenny's Debt repayment, and world economy ProximityPrompts.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PlayerStore = require(ServerScriptService:WaitForChild("PlayerStore"))
local AntiCheat = require(ServerScriptService:WaitForChild("AntiCheat"))

-- Safe DataStore initialization (never errors in Studio if API Services are disabled)
local DATASTORE_NAME = "RobRunLootyBay_v2"
local playerDataStore: GlobalDataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and result then
		playerDataStore = result
	else
		warn("[DataAndEconomy] DataStore unavailable (Studio API access may be off). Using in-memory session data.")
	end
end

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function formatCash(amount: number): string
	local rounded = math.floor(amount)
	local formatted = tostring(rounded)
	while true do
		local nextStr, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		formatted = nextStr
		if count == 0 then
			break
		end
	end
	return "$" .. formatted
end

local function buildDefaultProfile(): any
	return deepCopy(GameConfig.StartingData)
end

local function loadProfile(player: Player): any
	local profile = buildDefaultProfile()
	local ds = playerDataStore
	if ds then
		local ok, saved = pcall(function()
			return ds:GetAsync("Player_" .. tostring(player.UserId))
		end)
		if ok and type(saved) == "table" then
			if type(saved.BankCash) == "number" then
				profile.BankCash = math.max(0, math.floor(saved.BankCash))
			end
			if type(saved.PocketCash) == "number" then
				profile.PocketCash = math.max(0, math.floor(saved.PocketCash))
			end
			if type(saved.Debt) == "number" then
				profile.Debt = math.max(0, math.floor(saved.Debt))
			end
			if type(saved.BagCapacity) == "number" then
				profile.BagCapacity = math.max(GameConfig.StartingData.BagCapacity, math.floor(saved.BagCapacity))
			end
			if type(saved.BagTier) == "string" and saved.BagTier ~= "" then
				profile.BagTier = saved.BagTier
			end
			if type(saved.OwnedItems) == "table" then
				for itemId, owned in pairs(saved.OwnedItems) do
					if owned == true then
						profile.OwnedItems[itemId] = true
					end
				end
			end
			if type(saved.OwnedHideout) == "string" then
				profile.OwnedHideout = saved.OwnedHideout
			end
			if type(saved.Arrests) == "number" then
				profile.Arrests = math.max(0, math.floor(saved.Arrests))
			end
			if type(saved.HeistsCompleted) == "number" then
				profile.HeistsCompleted = math.max(0, math.floor(saved.HeistsCompleted))
			end
		elseif not ok then
			warn("[DataAndEconomy] Failed to load data for " .. player.Name .. ": " .. tostring(saved))
		end
	end

	-- Guarantee starter items are always owned
	profile.OwnedItems.StarterBag = true
	profile.OwnedItems.RentalCar = true

	-- Reset transient session state on join
	profile.BagValue = 0
	profile.BagItems = {}
	profile.WantedLevel = 0
	profile.Surrendered = false
	profile.MaskOn = false
	profile.EquippedWeapon = ""

	PlayerStore.Profiles[player.UserId] = profile
	return profile
end

local function saveProfile(player: Player)
	local ds = playerDataStore
	if not ds then
		return
	end
	local profile = PlayerStore.Profiles[player.UserId]
	if not profile then
		return
	end

	local payload = {
		BankCash = math.floor(profile.BankCash or 0),
		PocketCash = math.floor(profile.PocketCash or 0),
		Debt = math.max(0, math.floor(if type(profile.Debt) == "number" then profile.Debt else GameConfig.StartingData.Debt)),
		BagCapacity = math.floor(profile.BagCapacity or GameConfig.StartingData.BagCapacity),
		BagTier = profile.BagTier or GameConfig.StartingData.BagTier,
		OwnedItems = deepCopy(profile.OwnedItems or {}),
		OwnedHideout = profile.OwnedHideout or "",
		Arrests = math.floor(profile.Arrests or 0),
		HeistsCompleted = math.floor(profile.HeistsCompleted or 0),
	}

	local ok, err = pcall(function()
		ds:SetAsync("Player_" .. tostring(player.UserId), payload)
	end)
	if not ok then
		warn("[DataAndEconomy] Failed to save data for " .. player.Name .. ": " .. tostring(err))
	end
end

-- Safe helper to get a world CFrame from a Part, Model, or SpawnLocation
local function getInstanceCFrame(inst: Instance?): CFrame?
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.CFrame
	elseif inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart.CFrame
		end
		local part = inst:FindFirstChildWhichIsA("BasePart", true)
		if part then
			return part.CFrame
		end
	end
	return nil
end

local function findWorldObject(name: string): Instance?
	local spawns = Workspace:FindFirstChild("Spawns")
	if spawns then
		local found = spawns:FindFirstChild(name)
		if found then
			return found
		end
	end
	local interactables = Workspace:FindFirstChild("Interactables")
	if interactables then
		local found = interactables:FindFirstChild(name)
		if found then
			return found
		end
	end
	return Workspace:FindFirstChild(name, true)
end

local function getHideoutSpawnCFrame(plotId: string): CFrame?
	if plotId == "MotelGarage" then
		local spawnObj = findWorldObject("MotelGarageSpawn") or findWorldObject("MotelGarageSign")
		local cf = getInstanceCFrame(spawnObj)
		if cf then
			return cf * CFrame.new(0, 3.5, 4)
		end
	elseif plotId == "DocksWarehouse" then
		local spawnObj = findWorldObject("DocksWarehouseSpawn") or findWorldObject("DocksWarehouseSign")
		local cf = getInstanceCFrame(spawnObj)
		if cf then
			return cf * CFrame.new(0, 3.5, 4)
		end
	end
	return nil
end

local function positionCharacterAtSpawn(player: Player, character: Model)
	local profile = PlayerStore.GetProfile(player)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp then
		return
	end

	local targetCFrame: CFrame? = nil
	if profile.Role == GameConfig.Roles.Police then
		local policeSpawn = findWorldObject("PoliceSpawn")
		local cf = getInstanceCFrame(policeSpawn)
		if cf then
			targetCFrame = cf + Vector3.new(0, 3.5, 0)
		end
	elseif profile.OwnedHideout and profile.OwnedHideout ~= "" then
		targetCFrame = getHideoutSpawnCFrame(profile.OwnedHideout)
	end

	if targetCFrame then
		local destCF = targetCFrame
		AntiCheat.GrantTeleport(player, 2.5)
		task.defer(function()
			if character.Parent and hrp.Parent then
				character:PivotTo(destCF)
			end
		end)
	end
end

local function onCharacterAdded(player: Player, character: Model)
	character:WaitForChild("Humanoid", 5)
	character:WaitForChild("HumanoidRootPart", 5)
	task.wait(0.1)

	if not player.Parent or not character.Parent then
		return
	end

	positionCharacterAtSpawn(player, character)
	PlayerStore.ApplyArmor(player)
	PlayerStore.UpdateMaskVisual(player)
	PlayerStore.UpdateBagVisual(player)
	PlayerStore.SyncClient(player)
end

local function onPlayerAdded(player: Player)
	loadProfile(player)
	PlayerStore.UpdateLeaderstats(player)
	PlayerStore.SyncClient(player)

	player.CharacterAdded:Connect(function(character: Model)
		onCharacterAdded(player, character)
	end)

	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	saveProfile(player)
	PlayerStore.Profiles[player.UserId] = nil
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveProfile(player)
	end
end)

-- ============================================================================
-- Economy Actions
-- ============================================================================

local function getPlayerPosition(player: Player): Vector3?
	local char = player.Character
	if not char then
		return nil
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function deductFunds(profile: any, amount: number): boolean
	local totalFunds = (profile.BankCash or 0) + (profile.PocketCash or 0)
	if totalFunds < amount then
		return false
	end

	local remaining = amount
	if profile.BankCash >= remaining then
		profile.BankCash -= remaining
	else
		remaining -= profile.BankCash
		profile.BankCash = 0
		profile.PocketCash = math.max(0, profile.PocketCash - remaining)
	end
	return true
end

local function buyShopItem(player: Player, itemId: string)
	local item = GameConfig.GetShopItem(itemId)
	if not item then
		PlayerStore.Notify(player, "Shop Error", "Unknown item requested.", "error")
		return
	end

	local profile = PlayerStore.GetProfile(player)
	if profile.OwnedItems[itemId] then
		PlayerStore.Notify(player, "Already Owned", "You already own " .. item.Name .. "!", "info")
		return
	end

	if not deductFunds(profile, item.Price) then
		PlayerStore.Notify(
			player,
			"Not Enough Cash",
			"You need " .. formatCash(item.Price) .. " to buy " .. item.Name .. ".",
			"error"
		)
		return
	end

	profile.OwnedItems[itemId] = true

	if item.Category == "Bags" and item.Capacity then
		if item.Capacity > (profile.BagCapacity or 0) then
			profile.BagCapacity = item.Capacity
			profile.BagTier = item.Id
		end
		PlayerStore.UpdateBagVisual(player)
	elseif itemId == "KevlarVest" then
		PlayerStore.ApplyArmor(player)
	end

	PlayerStore.SyncClient(player)
	PlayerStore.Notify(
		player,
		"Item Purchased!",
		"Bought " .. item.Name .. " for " .. formatCash(item.Price) .. "!",
		"success"
	)
end

local function sellPlayerLoot(player: Player, triggeredFromPrompt: boolean, promptIsFence: boolean)
	local profile = PlayerStore.GetProfile(player)

	-- Reconcile itemized BagItems ({ Name, Value }) with BagValue
	local itemCount = 0
	local itemizedSum = 0
	if type(profile.BagItems) == "table" then
		for _, entry in ipairs(profile.BagItems) do
			if type(entry) == "table" and type(entry.Value) == "number" and entry.Value > 0 then
				itemCount += 1
				itemizedSum += math.floor(entry.Value)
			end
		end
	end

	local baseValue = math.max(math.floor(profile.BagValue or 0), itemizedSum)
	if baseValue <= 0 then
		PlayerStore.Notify(player, "Empty Bag", "You have no loot to sell!", "warning")
		return
	end

	local interactables = Workspace:FindFirstChild("Interactables")
	local docksFence = if interactables then interactables:FindFirstChild("DocksFence") else nil
	local blackMarketLaptop = if interactables then interactables:FindFirstChild("BlackMarketLaptop") else nil

	local isBonus = false
	local canSell = false

	if triggeredFromPrompt then
		canSell = true
		isBonus = promptIsFence == true
	else
		local pos = getPlayerPosition(player)
		if pos then
			local fenceCF = getInstanceCFrame(docksFence)
			local laptopCF = getInstanceCFrame(blackMarketLaptop)

			if fenceCF and (pos - fenceCF.Position).Magnitude <= 28 then
				canSell = true
				isBonus = true
			elseif laptopCF and (pos - laptopCF.Position).Magnitude <= 28 then
				canSell = true
				isBonus = false
			elseif not fenceCF and not laptopCF then
				canSell = true
			end
		end
	end

	if not canSell then
		PlayerStore.Notify(
			player,
			"Find a Buyer",
			"Head to Lenny's Motel Laptop or the Docks Fence (+15% bonus) to sell your loot!",
			"warning"
		)
		return
	end

	local payout = if isBonus then math.floor(baseValue * 1.15) else baseValue

	profile.BankCash += payout
	profile.BagValue = 0
	profile.BagItems = {}
	profile.HeistsCompleted = (profile.HeistsCompleted or 0) + 1

	PlayerStore.UpdateBagVisual(player)
	PlayerStore.SyncClient(player)

	local itemSummary = if itemCount == 1
		then "1 stolen item"
		elseif itemCount > 1 then (tostring(itemCount) .. " stolen items")
		else "loot"

	if isBonus then
		PlayerStore.Notify(
			player,
			"Extraction Bonus (+15%)!",
			"Fenced " .. itemSummary .. " for " .. formatCash(payout) .. " directly into your Bank!",
			"success"
		)
	else
		PlayerStore.Notify(
			player,
			"Loot Sold!",
			"Sold " .. itemSummary .. " for " .. formatCash(payout) .. " into your Bank!",
			"success"
		)
	end
end

local function depositPocketCash(player: Player)
	local profile = PlayerStore.GetProfile(player)
	local amount = math.floor(profile.PocketCash or 0)
	if amount <= 0 then
		PlayerStore.Notify(player, "No Pocket Cash", "You have no pocket cash to deposit.", "warning")
		return
	end

	profile.BankCash += amount
	profile.PocketCash = 0

	PlayerStore.SyncClient(player)
	PlayerStore.Notify(
		player,
		"Bank Deposit",
		"Deposited " .. formatCash(amount) .. " safely into your Bank!",
		"success"
	)
end

local function buyHideout(player: Player, plotId: any)
	if type(plotId) ~= "string" then
		return
	end
	local hideout = GameConfig.Hideouts[plotId]
	if not hideout then
		PlayerStore.Notify(player, "Invalid Hideout", "That property does not exist.", "error")
		return
	end

	local profile = PlayerStore.GetProfile(player)
	if profile.OwnedHideout == plotId then
		PlayerStore.Notify(player, "Already Owned", "You already own " .. hideout.Name .. "!", "info")
		return
	end

	if profile.BankCash < hideout.Price then
		PlayerStore.Notify(
			player,
			"Insufficient Bank Funds",
			"You need " .. formatCash(hideout.Price) .. " in your Bank to buy " .. hideout.Name .. ".",
			"error"
		)
		return
	end

	profile.BankCash -= hideout.Price
	profile.OwnedHideout = plotId

	PlayerStore.SyncClient(player)
	PlayerStore.Notify(
		player,
		"Hideout Purchased!",
		"You now own " .. hideout.Name .. "! You will spawn here automatically.",
		"success"
	)
end

-- ============================================================================
-- Lenny's Casino Roulette & Lenny's $1,000,000 Debt Payment
-- ============================================================================

local VALID_ROULETTE_COLORS: { [string]: boolean } = {
	Red = true,
	Black = true,
	Green = true,
}

local function playRoulette(player: Player, betColor: any, rawAmount: any)
	if type(betColor) ~= "string" or not VALID_ROULETTE_COLORS[betColor] then
		PlayerStore.Notify(player, "Invalid Bet", "Choose Red, Black, or Green (0).", "error")
		return
	end
	if not AntiCheat.IsFiniteNumber(rawAmount) then
		PlayerStore.Notify(player, "Invalid Wager", "Enter a valid bet amount.", "error")
		return
	end

	local amount = math.floor(rawAmount)
	if amount < 50 or amount > 25000 then
		PlayerStore.Notify(player, "Bet Limits", "Wager must be between $50 and $25,000.", "warning")
		return
	end

	local profile = PlayerStore.GetProfile(player)
	local totalFunds = (profile.BankCash or 0) + (profile.PocketCash or 0)
	if amount > totalFunds then
		PlayerStore.Notify(player, "Insufficient Funds", "You don't have enough cash for that bet!", "error")
		return
	end

	deductFunds(profile, amount)

	-- Single-zero 37-pocket wheel: 0 = Green (14x), 1..18 = Red (2x), 19..36 = Black (2x)
	local roll = math.random(0, 36)
	local rollColor = if roll == 0 then "Green" elseif roll <= 18 then "Red" else "Black"
	local won = rollColor == betColor
	local payout = 0
	if won then
		payout = if rollColor == "Green" then amount * 14 else amount * 2
		profile.BankCash += payout
	end

	local rouletteResultRemote = PlayerStore.Remotes[GameConfig.Remotes.RouletteResult]
	if rouletteResultRemote then
		rouletteResultRemote:FireClient(player, {
			Number = roll,
			Color = rollColor,
			Won = won,
			Payout = payout,
		})
	end

	PlayerStore.SyncClient(player)

	if won then
		PlayerStore.Notify(
			player,
			"Lenny's Roulette WIN!",
			"Landed on " .. tostring(roll) .. " (" .. rollColor .. ")! You won " .. formatCash(payout) .. "!",
			"success"
		)
	else
		PlayerStore.Notify(
			player,
			"Lenny's Roulette",
			"Landed on " .. tostring(roll) .. " (" .. rollColor .. "). Lost " .. formatCash(amount) .. ".",
			"warning"
		)
	end
end

local function payDebt(player: Player, rawAmount: any)
	if not AntiCheat.IsFiniteNumber(rawAmount) then
		PlayerStore.Notify(player, "Invalid Payment", "Enter a valid dollar amount.", "error")
		return
	end

	local profile = PlayerStore.GetProfile(player)
	local currentDebt = math.max(0, math.floor(profile.Debt or 0))
	if currentDebt <= 0 then
		PlayerStore.Notify(player, "Debt Free!", "You already paid off Lenny's $1,000,000 Debt!", "success")
		return
	end

	local amount = math.floor(rawAmount)
	if amount <= 0 then
		PlayerStore.Notify(player, "Invalid Payment", "Payment amount must be greater than $0.", "warning")
		return
	end

	if amount > (profile.BankCash or 0) then
		PlayerStore.Notify(player, "Insufficient Bank Funds", "Deposit cash into your Bank before paying Lenny.", "error")
		return
	end

	local pay = math.min(amount, currentDebt)
	profile.BankCash -= pay
	profile.Debt = currentDebt - pay

	PlayerStore.SyncClient(player)

	if profile.Debt <= 0 then
		PlayerStore.Notify(
			player,
			"DEBT PAID OFF!",
			"CONGRATULATIONS! You paid off the entire $1,000,000 Lenny's Debt! You own Looty Bay!",
			"success"
		)
	else
		PlayerStore.Notify(
			player,
			"Debt Payment Accepted",
			"Paid " .. formatCash(pay) .. " to Lenny. Remaining debt: " .. formatCash(profile.Debt) .. ".",
			"success"
		)
	end
end

-- ============================================================================
-- RemoteEvent Handlers
-- ============================================================================

local Remotes = PlayerStore.Remotes

Remotes[GameConfig.Remotes.RequestSync].OnServerEvent:Connect(function(player: Player)
	PlayerStore.SyncClient(player)
end)

Remotes[GameConfig.Remotes.BuyItem].OnServerEvent:Connect(function(player: Player, itemId: any)
	if not AntiCheat.CheckRateLimit(player, "BuyItem", 6, 5) then
		return
	end
	if type(itemId) ~= "string" then
		return
	end
	buyShopItem(player, itemId)
end)

Remotes[GameConfig.Remotes.SellLoot].OnServerEvent:Connect(function(player: Player)
	if not AntiCheat.CheckRateLimit(player, "SellLoot", 5, 5) then
		return
	end
	sellPlayerLoot(player, false, false)
end)

Remotes[GameConfig.Remotes.BankDeposit].OnServerEvent:Connect(function(player: Player)
	if not AntiCheat.CheckRateLimit(player, "BankDeposit", 5, 5) then
		return
	end
	depositPocketCash(player)
end)

Remotes[GameConfig.Remotes.BuyHideout].OnServerEvent:Connect(function(player: Player, plotId: any)
	if not AntiCheat.CheckRateLimit(player, "BuyHideout", 4, 5) then
		return
	end
	buyHideout(player, plotId)
end)

Remotes[GameConfig.Remotes.PlayRoulette].OnServerEvent:Connect(function(player: Player, betColor: any, amount: any)
	if not AntiCheat.CheckRateLimit(player, "PlayRoulette", 5, 5) then
		return
	end
	if not AntiCheat.IsFiniteNumber(amount) then
		return
	end
	playRoulette(player, betColor, amount)
end)

Remotes[GameConfig.Remotes.PayDebt].OnServerEvent:Connect(function(player: Player, amount: any)
	if not AntiCheat.CheckRateLimit(player, "PayDebt", 5, 5) then
		return
	end
	if not AntiCheat.IsFiniteNumber(amount) then
		return
	end
	payDebt(player, amount)
end)

-- ============================================================================
-- World Interactables ProximityPrompts
-- ============================================================================

local function getOrCreatePrompt(
	target: Instance?,
	actionText: string,
	objectText: string,
	holdDuration: number?,
	maxDistance: number?
): ProximityPrompt?
	if not target then
		return nil
	end
	local existing = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	if existing then
		existing.ActionText = actionText
		existing.ObjectText = objectText
		return existing
	end

	local hostPart: Instance? = target
	if target:IsA("Model") then
		hostPart = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
	end
	if not hostPart or not hostPart:IsA("BasePart") then
		return nil
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdDuration or 0.35
	prompt.MaxActivationDistance = maxDistance or 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = hostPart
	return prompt
end

local function hookHideoutSign(interactables: Instance, signName: string, plotId: string)
	local sign = interactables:WaitForChild(signName, 10)
	if not sign then
		return
	end
	local hideout = GameConfig.Hideouts[plotId]
	if not hideout then
		return
	end

	local prompt = getOrCreatePrompt(
		sign,
		"Buy / Enter (" .. formatCash(hideout.Price) .. ")",
		hideout.Name,
		0.4,
		12
	)
	if not prompt then
		return
	end

	prompt.Triggered:Connect(function(player: Player)
		local profile = PlayerStore.GetProfile(player)
		if profile.OwnedHideout == plotId then
			local destCF = getHideoutSpawnCFrame(plotId)
			if destCF and player.Character then
				AntiCheat.GrantTeleport(player, 2.5)
				player.Character:PivotTo(destCF)
			end
			PlayerStore.Notify(player, hideout.Name, "Welcome back to your hideout!", "info")
		else
			buyHideout(player, plotId)
		end
	end)
end

task.spawn(function()
	local interactables = Workspace:WaitForChild("Interactables", 15)
	if not interactables then
		warn("[DataAndEconomy] Workspace.Interactables not found within 15s; skipping world prompt binding.")
		return
	end

	-- DocksFence: Sell Loot with +15% Extraction Bonus
	task.spawn(function()
		local fence = interactables:WaitForChild("DocksFence", 10)
		if fence then
			local prompt = getOrCreatePrompt(fence, "Sell Loot (+15% Bonus)", "Docks Fence", 0.4, 14)
			if prompt then
				prompt.Triggered:Connect(function(player: Player)
					sellPlayerLoot(player, true, true)
				end)
			end
		end
	end)

	-- BankDepositATM: Deposit PocketCash into BankCash
	task.spawn(function()
		local atm = interactables:WaitForChild("BankDepositATM", 10)
		if atm then
			local prompt = getOrCreatePrompt(atm, "Deposit Pocket Cash", "Bank ATM", 0.3, 12)
			if prompt then
				prompt.Triggered:Connect(function(player: Player)
					depositPocketCash(player)
				end)
			end
		end
	end)

	-- BlackMarketLaptop: Sell Loot at Lenny's Motel or remind about [B] Shop
	task.spawn(function()
		local laptop = interactables:WaitForChild("BlackMarketLaptop", 10)
		if laptop then
			local prompt = getOrCreatePrompt(laptop, "Sell Loot / Use Laptop", "Black Market Laptop", 0.35, 12)
			if prompt then
				prompt.Triggered:Connect(function(player: Player)
					local profile = PlayerStore.GetProfile(player)
					local hasLoot = (profile.BagValue or 0) > 0
						or (type(profile.BagItems) == "table" and #profile.BagItems > 0)
					if hasLoot then
						sellPlayerLoot(player, true, false)
					else
						PlayerStore.Notify(player, "Black Market", "Press [B] to open the Black Market Shop!", "info")
					end
				end)
			end
		end
	end)

	-- RouletteTable: Open Lenny's Casino Roulette UI
	task.spawn(function()
		local rouletteTable = interactables:WaitForChild("RouletteTable", 10)
		if rouletteTable then
			local prompt = getOrCreatePrompt(rouletteTable, "Play Lenny's Roulette", "Lenny's Casino", 0.3, 12)
			if prompt then
				prompt.Triggered:Connect(function(player: Player)
					local openRemote = Remotes[GameConfig.Remotes.OpenRoulette]
					if openRemote then
						openRemote:FireClient(player)
					end
				end)
			end
		end
	end)

	-- SuspiciousDoor: Barter directly for the Thermal Vault Drill ($1,800)
	task.spawn(function()
		local suspiciousDoor = interactables:WaitForChild("SuspiciousDoor", 10)
		if suspiciousDoor then
			local prompt = getOrCreatePrompt(
				suspiciousDoor,
				"Barter: Thermal Vault Drill ($1,800)",
				"Suspicious Door",
				0.4,
				12
			)
			if prompt then
				prompt.Triggered:Connect(function(player: Player)
					buyShopItem(player, "BankDrill")
				end)
			end
		end
	end)

	-- Hideout Signs
	task.spawn(hookHideoutSign, interactables, "MotelGarageSign", "MotelGarage")
	task.spawn(hookHideoutSign, interactables, "DocksWarehouseSign", "DocksWarehouse")
end)
