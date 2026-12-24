--!strict
-- RoleAndPoliceSystem.server.luau (Script in ServerScriptService)
-- Manages Mask Toggle, Police Duty Switching, Surrender, Arrest & Bribe System,
-- Server-Validated Raycast Combat, AI Patrol Police, and Wanted Level Decay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PlayerStore = require(ServerScriptService:WaitForChild("PlayerStore"))
local AntiCheat = require(ServerScriptService:WaitForChild("AntiCheat"))

local Remotes = PlayerStore.Remotes

-- Runtime state tables
type BribeSession = {
	copUserId: number,
	cop: Player,
	criminal: Player,
	offerAmount: number?,
	resolved: boolean,
	startedAt: number,
}

local activeBribes: { [number]: BribeSession } = {} -- keyed by criminal UserId
local lastBribePromptTime: { [number]: number } = {}
local jailedUntil: { [number]: number } = {}
local jailToken: { [number]: number } = {}
local stunnedUntil: { [number]: number } = {}
local lastShotTime: { [number]: number } = {}
local lastSeenWanted: { [number]: number } = {}
local wantedHiddenSince: { [number]: number } = {}

-- AI Patrol Police state
local MAX_AI_OFFICERS = 2
local AI_RESPAWN_DELAY = 25
local AI_LOOP_INTERVAL = 0.6
local WANTED_DECAY_SECONDS = 45
local AI_DETECT_RANGE = 95
local AI_ARREST_RANGE = 7
local AI_SHOOT_RANGE = 55

type AIOfficerState = {
	id: number,
	model: Model?,
	waypointIndex: number,
	lastShotAt: number,
	lastArrestAt: number,
	respawnAt: number,
	stuckTimer: number,
	lastPos: Vector3,
}

local aiOfficers: { AIOfficerState } = {}
for i = 1, MAX_AI_OFFICERS do
	table.insert(aiOfficers, {
		id = i,
		model = nil,
		waypointIndex = ((i - 1) * 4) + 1,
		lastShotAt = 0,
		lastArrestAt = 0,
		respawnAt = 0,
		stuckTimer = 0,
		lastPos = Vector3.zero,
	})
end

----------------------------------------------------------------------
-- Utility Helpers
----------------------------------------------------------------------

local function getCharacterParts(player: Player): (Model?, Humanoid?, BasePart?, BasePart?)
	local char = player.Character
	if not char then
		return nil, nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	local rootPart = if root and root:IsA("BasePart") then root else nil
	local headPart = if head and head:IsA("BasePart") then head else nil
	return char, hum, rootPart, headPart
end

local function isAlive(player: Player): boolean
	local _, hum, root = getCharacterParts(player)
	return hum ~= nil and hum.Health > 0 and root ~= nil
end

local function isJailed(player: Player): boolean
	local untilTime = jailedUntil[player.UserId]
	return untilTime ~= nil and os.clock() < untilTime
end

local function isStunned(player: Player): boolean
	local untilTime = stunnedUntil[player.UserId]
	return untilTime ~= nil and os.clock() < untilTime
end

local function isCuffedInBribe(player: Player): boolean
	local session = activeBribes[player.UserId]
	return session ~= nil and not session.resolved
end

local function getSpawnCFrame(spawnName: string): CFrame
	local spawns = Workspace:FindFirstChild("Spawns")
	if spawns then
		local target = spawns:FindFirstChild(spawnName)
		if target then
			if target:IsA("BasePart") then
				return target.CFrame + Vector3.new(0, 3.5, 0)
			elseif target:IsA("Model") then
				return target:GetPivot() + Vector3.new(0, 3.5, 0)
			end
		end
	end
	return CFrame.new(0, 12, 0)
end

local function teleportPlayer(player: Player, spawnName: string)
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		hum.Sit = false
	end
	AntiCheat.GrantTeleport(player, 2.5)
	char:PivotTo(getSpawnCFrame(spawnName))
end

local function updateSurrenderVisual(player: Player)
	local char, _, _, head = getCharacterParts(player)
	if not char or not head then
		return
	end
	local profile = PlayerStore.GetProfile(player)
	local existing = head:FindFirstChild("SurrenderGui")

	if not profile.Surrendered then
		if existing then
			existing:Destroy()
		end
		return
	end

	if existing then
		return
	end

	local bill = Instance.new("BillboardGui")
	bill.Name = "SurrenderGui"
	bill.Size = UDim2.new(0, 130, 0, 34)
	bill.StudsOffset = Vector3.new(0, 2.6, 0)
	bill.AlwaysOnTop = true
	bill.MaxDistance = 80
	bill.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(234, 179, 8)
	lbl.BackgroundTransparency = 0.1
	lbl.TextColor3 = Color3.fromRGB(15, 23, 42)
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Text = "HANDS UP"
	lbl.Parent = bill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl
end

local function applyMovementState(player: Player)
	local _, hum = getCharacterParts(player)
	if not hum then
		return
	end
	local profile = PlayerStore.GetProfile(player)

	if isCuffedInBribe(player) then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	elseif isStunned(player) then
		hum.WalkSpeed = 2
		hum.JumpPower = 0
		hum.JumpHeight = 0
	elseif profile.Surrendered then
		hum.WalkSpeed = 4
		hum.JumpPower = 20
		hum.JumpHeight = 2
	else
		hum.WalkSpeed = 16
		hum.JumpPower = 50
		hum.JumpHeight = 7.2
	end
end

local function isArrestable(player: Player): boolean
	if isJailed(player) or isCuffedInBribe(player) then
		return false
	end
	if not isAlive(player) then
		return false
	end
	local profile = PlayerStore.GetProfile(player)
	if profile.Role == GameConfig.Roles.Police then
		return false
	end
	return profile.WantedLevel > 0 or profile.MaskOn == true or profile.Role == GameConfig.Roles.Criminal
end

-- Forward declaration for arrest flow
local attemptArrest: (cop: Player, criminal: Player) -> ()

local function updateArrestPrompt(player: Player)
	local _, _, root = getCharacterParts(player)
	if not root then
		return
	end

	local existing = root:FindFirstChild("ArrestPrompt")
	if not isArrestable(player) then
		if existing then
			existing:Destroy()
		end
		return
	end

	if existing and existing:IsA("ProximityPrompt") then
		existing.Enabled = true
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ArrestPrompt"
	prompt.ActionText = "Arrest Suspect"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Parent = root

	prompt.Triggered:Connect(function(triggeringPlayer: Player)
		if triggeringPlayer == player then
			return
		end
		attemptArrest(triggeringPlayer, player)
	end)
end

----------------------------------------------------------------------
-- 1. Mask Toggle (Remotes.ToggleMask)
----------------------------------------------------------------------

Remotes[GameConfig.Remotes.ToggleMask].OnServerEvent:Connect(function(player: Player)
	if not AntiCheat.CheckRateLimit(player, "ToggleMask", 5, 5) then
		return
	end
	if isJailed(player) or isCuffedInBribe(player) then
		PlayerStore.Notify(player, "Unavailable", "You cannot toggle your mask right now.", "warning")
		return
	end

	local profile = PlayerStore.GetProfile(player)
	if profile.Role == GameConfig.Roles.Police then
		PlayerStore.Notify(player, "On Duty", "Clock off Police duty first before putting on a criminal mask!", "warning")
		return
	end

	profile.MaskOn = not profile.MaskOn

	if profile.MaskOn then
		profile.Role = GameConfig.Roles.Criminal
		PlayerStore.Notify(player, "Mask On", "You are now flagged as a Criminal. Watch out for LBPD!", "warning")
	else
		if profile.WantedLevel == 0 and profile.BagValue == 0 then
			profile.Role = GameConfig.Roles.Citizen
			if profile.Surrendered then
				profile.Surrendered = false
				updateSurrenderVisual(player)
				applyMovementState(player)
			end
			PlayerStore.Notify(player, "Mask Off", "You blended back in as a Citizen.", "info")
		else
			PlayerStore.Notify(
				player,
				"Mask Off (Still Hot)",
				"Mask removed, but you stay Criminal until your loot is stashed and wanted stars clear.",
				"info"
			)
		end
	end

	PlayerStore.UpdateMaskVisual(player)
	PlayerStore.SyncClient(player)
	updateArrestPrompt(player)
end)

----------------------------------------------------------------------
-- 2. Police Duty Switch (Remotes.SwitchRole & PoliceDutyDesk Prompt)
----------------------------------------------------------------------

local function switchRole(player: Player, targetRole: string)
	if isJailed(player) or isCuffedInBribe(player) then
		PlayerStore.Notify(player, "Unavailable", "You cannot switch roles while detained or jailed.", "warning")
		return
	end

	local profile = PlayerStore.GetProfile(player)

	if targetRole == GameConfig.Roles.Police then
		if profile.Role == GameConfig.Roles.Police then
			PlayerStore.Notify(player, "Already On Duty", "You are already clocked in as an LBPD Officer.", "info")
			return
		end
		if profile.WantedLevel > 0 then
			PlayerStore.Notify(player, "Wanted Suspect", "Clear your Wanted Level before clocking in as Police!", "error")
			return
		end

		profile.MaskOn = false
		profile.BagValue = 0
		profile.BagItems = {}
		profile.Surrendered = false
		profile.Role = GameConfig.Roles.Police

		PlayerStore.UpdateMaskVisual(player)
		PlayerStore.UpdateBagVisual(player)
		updateSurrenderVisual(player)
		applyMovementState(player)
		updateArrestPrompt(player)
		PlayerStore.SyncClient(player)

		teleportPlayer(player, "PoliceSpawn")
		PlayerStore.Notify(
			player,
			"LBPD — On Duty",
			"Issued: Police Pistol, Taser, Handcuffs, and Patrol Cruiser! Respond to crime alerts to earn bounties.",
			"success"
		)
	elseif targetRole == GameConfig.Roles.Citizen then
		if profile.Role ~= GameConfig.Roles.Police then
			PlayerStore.Notify(player, "Off Duty", "You are not currently on Police duty.", "info")
			return
		end

		profile.Role = GameConfig.Roles.Citizen
		profile.MaskOn = false
		profile.Surrendered = false
		if profile.EquippedWeapon == "PolicePistol" or profile.EquippedWeapon == "Taser" then
			profile.EquippedWeapon = ""
			PlayerStore.EquipWeaponVisual(player, "")
		end

		PlayerStore.UpdateMaskVisual(player)
		updateSurrenderVisual(player)
		applyMovementState(player)
		updateArrestPrompt(player)
		PlayerStore.SyncClient(player)

		teleportPlayer(player, "MotelSpawn")
		PlayerStore.Notify(player, "Off Duty", "Clocked off LBPD duty and returned to Lenny's Motel.", "info")
	end
end

Remotes[GameConfig.Remotes.SwitchRole].OnServerEvent:Connect(function(player: Player, roleName: any)
	if not AntiCheat.CheckRateLimit(player, "SwitchRole", 4, 5) then
		return
	end
	if type(roleName) ~= "string" then
		return
	end
	if roleName == GameConfig.Roles.Police or roleName == GameConfig.Roles.Citizen then
		switchRole(player, roleName)
	end
end)

-- Wire Workspace.Interactables.PoliceDutyDesk ProximityPrompt asynchronously
task.spawn(function()
	local interactables = Workspace:WaitForChild("Interactables", 30)
	if not interactables then
		return
	end
	local desk = interactables:WaitForChild("PoliceDutyDesk", 30)
	if not desk then
		return
	end

	local prompt = desk:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		local parentPart: Instance = desk
		if desk:IsA("Model") then
			parentPart = desk.PrimaryPart or desk:FindFirstChildWhichIsA("BasePart") or desk
		end
		local newPrompt = Instance.new("ProximityPrompt")
		newPrompt.Name = "PoliceDutyPrompt"
		newPrompt.ActionText = "Clock In / Off LBPD"
		newPrompt.ObjectText = "Police Duty Desk"
		newPrompt.HoldDuration = 0.5
		newPrompt.MaxActivationDistance = 10
		newPrompt.RequiresLineOfSight = false
		newPrompt.Parent = parentPart
		prompt = newPrompt
	end

	if prompt then
		prompt.Triggered:Connect(function(player: Player)
			local profile = PlayerStore.GetProfile(player)
			if profile.Role == GameConfig.Roles.Police then
				switchRole(player, GameConfig.Roles.Citizen)
			else
				switchRole(player, GameConfig.Roles.Police)
			end
		end)
	end
end)

----------------------------------------------------------------------
-- 3. Surrender System (Remotes.ToggleSurrender)
----------------------------------------------------------------------

Remotes[GameConfig.Remotes.ToggleSurrender].OnServerEvent:Connect(function(player: Player)
	if isJailed(player) or isCuffedInBribe(player) or not isAlive(player) then
		return
	end

	local profile = PlayerStore.GetProfile(player)
	if profile.Role == GameConfig.Roles.Police then
		PlayerStore.Notify(player, "On Duty", "Police officers cannot surrender.", "info")
		return
	end

	if profile.Role ~= GameConfig.Roles.Criminal and profile.WantedLevel == 0 and not profile.MaskOn then
		PlayerStore.Notify(player, "Citizen", "You are not wanted — no need to surrender.", "info")
		return
	end

	profile.Surrendered = not profile.Surrendered
	updateSurrenderVisual(player)
	applyMovementState(player)
	PlayerStore.SyncClient(player)

	if profile.Surrendered then
		PlayerStore.Notify(
			player,
			"Hands Up!",
			"Surrendered: if arrested, you keep Pocket Cash and serve a shorter 8s sentence.",
			"warning"
		)
	else
		PlayerStore.Notify(player, "Hands Down", "You are no longer surrendering.", "info")
	end
end)

----------------------------------------------------------------------
-- 4. Arrest & Bribe System
----------------------------------------------------------------------

local function completeArrest(cop: Player?, criminal: Player, aiArrestLabel: string?)
	-- Clean up any active bribe session
	local existingSession = activeBribes[criminal.UserId]
	if existingSession then
		existingSession.resolved = true
		activeBribes[criminal.UserId] = nil
	end

	local crimProfile = PlayerStore.GetProfile(criminal)
	local wasSurrendered = crimProfile.Surrendered == true
	local stolenLoot = math.floor(crimProfile.BagValue)

	local pocketFine = 0
	if not wasSurrendered and crimProfile.PocketCash > 0 then
		pocketFine = math.floor(crimProfile.PocketCash * 0.25)
		crimProfile.PocketCash = math.max(0, crimProfile.PocketCash - pocketFine)
	end

	-- Reset criminal state
	crimProfile.BagValue = 0
	crimProfile.BagItems = {}
	crimProfile.WantedLevel = 0
	crimProfile.MaskOn = false
	crimProfile.Surrendered = false
	crimProfile.Role = GameConfig.Roles.Citizen
	lastSeenWanted[criminal.UserId] = 0
	wantedHiddenSince[criminal.UserId] = nil

	PlayerStore.UpdateBagVisual(criminal)
	PlayerStore.UpdateMaskVisual(criminal)
	updateSurrenderVisual(criminal)
	updateArrestPrompt(criminal)
	applyMovementState(criminal)

	-- Reward arresting human officer
	if cop and cop.Parent == Players then
		local copProfile = PlayerStore.GetProfile(cop)
		local bounty = 400 + math.floor(stolenLoot * 0.5)
		copProfile.BankCash += bounty
		copProfile.Arrests += 1
		PlayerStore.SyncClient(cop)
		PlayerStore.Notify(
			cop,
			"Suspect Arrested!",
			string.format("Booked %s! Earned $%d bounty ($400 + 50%% of $%d loot).", criminal.DisplayName, bounty, stolenLoot),
			"success"
		)
	end

	-- Determine jail sentence
	local jailDuration = if aiArrestLabel then 8 elseif wasSurrendered then 8 else 10
	local token = (jailToken[criminal.UserId] or 0) + 1
	jailToken[criminal.UserId] = token
	jailedUntil[criminal.UserId] = os.clock() + jailDuration

	PlayerStore.SyncClient(criminal)
	teleportPlayer(criminal, "JailSpawn")

	local arrestingName = if cop then ("Officer " .. cop.DisplayName) else (aiArrestLabel or "LBPD")
	if wasSurrendered then
		PlayerStore.Notify(
			criminal,
			"Arrested (Surrendered)",
			string.format(
				"Booked by %s. Lost $%d bag loot, kept Pocket Cash! Serving %ds in jail.",
				arrestingName,
				stolenLoot,
				jailDuration
			),
			"warning"
		)
	else
		local fineMsg = if pocketFine > 0 then string.format(" and $%d fine", pocketFine) else ""
		PlayerStore.Notify(
			criminal,
			"Arrested!",
			string.format(
				"Booked by %s! Lost $%d bag loot%s. Serving %ds in jail.",
				arrestingName,
				stolenLoot,
				fineMsg,
				jailDuration
			),
			"error"
		)
	end

	-- Release after jail duration
	task.delay(jailDuration, function()
		if criminal.Parent ~= Players then
			return
		end
		if jailToken[criminal.UserId] ~= token then
			return
		end
		jailedUntil[criminal.UserId] = nil
		if isAlive(criminal) then
			teleportPlayer(criminal, "MotelSpawn")
		end
		PlayerStore.Notify(criminal, "Released", "Your jail sentence is over. Back at Lenny's Motel!", "info")
	end)
end

attemptArrest = function(cop: Player, criminal: Player)
	if cop == criminal then
		return
	end
	if not isAlive(cop) or not isAlive(criminal) then
		return
	end

	local copProfile = PlayerStore.GetProfile(cop)
	if copProfile.Role ~= GameConfig.Roles.Police then
		return
	end

	if not isArrestable(criminal) then
		return
	end

	local _, _, copRoot = getCharacterParts(cop)
	local _, _, crimRoot = getCharacterParts(criminal)
	if not copRoot or not crimRoot then
		return
	end
	if GameConfig.IsInSafeZone(crimRoot.Position) then
		PlayerStore.Notify(cop, "Safe Zone", "Suspect is inside Lenny's Motel Safe Zone!", "warning")
		return
	end
	if (copRoot.Position - crimRoot.Position).Magnitude > 14.5 then
		return
	end

	local crimProfile = PlayerStore.GetProfile(criminal)
	local now = os.clock()
	local lastPrompt = lastBribePromptTime[criminal.UserId] or 0

	-- Open 6-second Bribe Window if criminal has >= $200 BankCash and wasn't prompted in last 10s
	if crimProfile.BankCash >= 200 and (now - lastPrompt) >= 10 then
		local session: BribeSession = {
			copUserId = cop.UserId,
			cop = cop,
			criminal = criminal,
			offerAmount = nil,
			resolved = false,
			startedAt = now,
		}
		activeBribes[criminal.UserId] = session
		lastBribePromptTime[criminal.UserId] = now

		applyMovementState(criminal)
		updateArrestPrompt(criminal)

		Remotes[GameConfig.Remotes.PromptBribe]:FireClient(
			criminal,
			cop.UserId,
			cop.DisplayName,
			math.floor(crimProfile.BankCash)
		)
		PlayerStore.Notify(
			cop,
			"Suspect Cuffed",
			"Suspect cuffed — waiting 6s for possible bribe or auto-jail...",
			"info"
		)

		task.delay(6, function()
			if session.resolved then
				return
			end
			-- If criminal already sent an offer, give the cop a brief extra window to respond
			if session.offerAmount ~= nil then
				task.delay(4, function()
					if not session.resolved then
						session.resolved = true
						activeBribes[criminal.UserId] = nil
						if criminal.Parent == Players then
							completeArrest(if cop.Parent == Players then cop else nil, criminal)
						end
					end
				end)
				return
			end

			session.resolved = true
			activeBribes[criminal.UserId] = nil
			if criminal.Parent == Players then
				completeArrest(if cop.Parent == Players then cop else nil, criminal)
			end
		end)
	else
		completeArrest(cop, criminal)
	end
end

Remotes[GameConfig.Remotes.ArrestTarget].OnServerEvent:Connect(function(cop: Player, targetUserId: any)
	if not AntiCheat.CheckRateLimit(cop, "ArrestTarget", 5, 5) then
		return
	end
	if not AntiCheat.IsFiniteNumber(targetUserId) then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		return
	end
	attemptArrest(cop, target)
end)

Remotes[GameConfig.Remotes.SendBribe].OnServerEvent:Connect(function(criminal: Player, copUserId: any, amount: any)
	if not AntiCheat.CheckRateLimit(criminal, "SendBribe", 4, 5) then
		return
	end
	if not AntiCheat.IsFiniteNumber(copUserId) or not AntiCheat.IsFiniteNumber(amount) then
		return
	end

	local session = activeBribes[criminal.UserId]
	if not session or session.resolved or session.copUserId ~= copUserId or session.offerAmount ~= nil then
		return
	end

	local crimProfile = PlayerStore.GetProfile(criminal)
	local cleanAmount = math.floor(amount)
	if cleanAmount < 100 or cleanAmount > crimProfile.BankCash then
		PlayerStore.Notify(criminal, "Invalid Bribe", "Bribe must be at least $100 and within your Bank Cash.", "warning")
		return
	end

	if session.cop.Parent ~= Players then
		session.resolved = true
		activeBribes[criminal.UserId] = nil
		applyMovementState(criminal)
		updateArrestPrompt(criminal)
		return
	end

	session.offerAmount = cleanAmount
	Remotes[GameConfig.Remotes.BribeOffer]:FireClient(session.cop, criminal.UserId, criminal.DisplayName, cleanAmount)
	PlayerStore.Notify(
		criminal,
		"Bribe Sent",
		string.format("Offered $%d to Officer %s. Waiting for response...", cleanAmount, session.cop.DisplayName),
		"info"
	)
end)

Remotes[GameConfig.Remotes.RespondBribe].OnServerEvent:Connect(function(cop: Player, criminalUserId: any, accepted: any)
	if not AntiCheat.CheckRateLimit(cop, "RespondBribe", 4, 5) then
		return
	end
	if not AntiCheat.IsFiniteNumber(criminalUserId) or type(accepted) ~= "boolean" then
		return
	end

	local session = activeBribes[criminalUserId]
	if not session or session.resolved or session.copUserId ~= cop.UserId or session.offerAmount == nil then
		return
	end

	local criminal = session.criminal
	local offerAmount = session.offerAmount
	session.resolved = true
	activeBribes[criminalUserId] = nil

	if criminal.Parent ~= Players then
		return
	end

	if accepted then
		local crimProfile = PlayerStore.GetProfile(criminal)
		local copProfile = PlayerStore.GetProfile(cop)

		if crimProfile.BankCash >= offerAmount then
			crimProfile.BankCash -= offerAmount
			copProfile.BankCash += offerAmount
			crimProfile.WantedLevel = 0
			crimProfile.Surrendered = false
			lastSeenWanted[criminal.UserId] = 0
			wantedHiddenSince[criminal.UserId] = nil

			updateSurrenderVisual(criminal)
			applyMovementState(criminal)
			updateArrestPrompt(criminal)
			PlayerStore.SyncClient(criminal)
			PlayerStore.SyncClient(cop)

			PlayerStore.Notify(
				criminal,
				"Bribe Accepted!",
				string.format("Paid $%d to Officer %s. Wanted cleared — run with your loot!", offerAmount, cop.DisplayName),
				"success"
			)
			PlayerStore.Notify(
				cop,
				"Bribe Accepted",
				string.format("Pocketed $%d from %s and looked the other way...", offerAmount, criminal.DisplayName),
				"success"
			)
		else
			PlayerStore.Notify(cop, "Bribe Failed", "Suspect no longer has the funds — completing arrest!", "warning")
			completeArrest(cop, criminal)
		end
	else
		PlayerStore.Notify(criminal, "Bribe Rejected!", "Officer declined your bribe — going to jail!", "error")
		completeArrest(cop, criminal)
	end
end)

----------------------------------------------------------------------
-- 5. Server-Validated Raycast Combat (Remotes.FireWeapon)
----------------------------------------------------------------------

local function getWeaponConfig(player: Player, weaponId: string): any?
	local profile = PlayerStore.GetProfile(player)
	if weaponId == "PolicePistol" or weaponId == "Taser" then
		if profile.Role ~= GameConfig.Roles.Police then
			return nil
		end
		return GameConfig.PoliceWeapons[weaponId]
	elseif weaponId == "Pistol" or weaponId == "TacticalRifle" then
		if not profile.OwnedItems[weaponId] then
			return nil
		end
		return GameConfig.GetShopItem(weaponId)
	end
	return nil
end

-- 3D Held Weapon Sync (Remotes.EquipWeapon)
Remotes[GameConfig.Remotes.EquipWeapon].OnServerEvent:Connect(function(player: Player, weaponId: any)
	local profile = PlayerStore.GetProfile(player)

	-- Holster when nil or empty string
	if weaponId == nil or weaponId == "" then
		profile.EquippedWeapon = ""
		PlayerStore.EquipWeaponVisual(player, "")
		PlayerStore.SyncClient(player)
		return
	end

	if type(weaponId) ~= "string" then
		return
	end

	-- Validate weapon ownership / Police duty authorization
	if not getWeaponConfig(player, weaponId) then
		return
	end

	profile.EquippedWeapon = weaponId
	PlayerStore.EquipWeaponVisual(player, weaponId)
	PlayerStore.SyncClient(player)
end)

local function applyTaserStun(target: Player, duration: number, sourceName: string)
	local now = os.clock()
	stunnedUntil[target.UserId] = math.max(stunnedUntil[target.UserId] or 0, now + duration)
	applyMovementState(target)

	local char = target.Character
	if char then
		local oldHl = char:FindFirstChild("TaserStunHighlight")
		if oldHl then
			oldHl:Destroy()
		end
		local hl = Instance.new("Highlight")
		hl.Name = "TaserStunHighlight"
		hl.FillColor = Color3.fromRGB(0, 225, 255)
		hl.OutlineColor = Color3.fromRGB(255, 255, 255)
		hl.FillTransparency = 0.45
		hl.Parent = char
		Debris:AddItem(hl, duration)
	end

	PlayerStore.Notify(target, "Tased!", "Stunned by " .. sourceName .. " for " .. tostring(duration) .. "s!", "warning")

	task.delay(duration, function()
		if target.Parent ~= Players then
			return
		end
		if not isStunned(target) then
			applyMovementState(target)
		end
	end)
end

local function getAIPoliceFolder(): Folder
	local folder = Workspace:FindFirstChild("AIPolice")
	if folder and folder:IsA("Folder") then
		return folder
	end
	local newFolder = Instance.new("Folder")
	newFolder.Name = "AIPolice"
	newFolder.Parent = Workspace
	return newFolder
end

local function findAIOfficerFromPart(part: Instance): Model?
	local folder = Workspace:FindFirstChild("AIPolice")
	if not folder then
		return nil
	end
	local current: Instance? = part
	while current and current.Parent do
		if current.Parent == folder and current:IsA("Model") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function handleAIOfficerKilled(aiModel: Model, killer: Player)
	local officerId = aiModel:GetAttribute("OfficerId")
	if type(officerId) == "number" then
		for _, state in ipairs(aiOfficers) do
			if state.id == officerId then
				state.model = nil
				state.respawnAt = os.clock() + AI_RESPAWN_DELAY
				break
			end
		end
	end

	local killerProfile = PlayerStore.GetProfile(killer)
	killerProfile.PocketCash += 250
	killerProfile.WantedLevel = math.min(5, killerProfile.WantedLevel + 1)
	if killerProfile.Role ~= GameConfig.Roles.Police then
		killerProfile.Role = GameConfig.Roles.Criminal
	end
	lastSeenWanted[killer.UserId] = killerProfile.WantedLevel
	wantedHiddenSince[killer.UserId] = os.clock()

	PlayerStore.SyncClient(killer)
	updateArrestPrompt(killer)
	PlayerStore.Notify(
		killer,
		"Officer Down!",
		"Defeated LBPD Patrol Officer! +$250 Pocket Cash (+1 Wanted Star).",
		"warning"
	)

	local root = aiModel:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		PlayerStore.BroadcastCrimeAlert("ai_cop_" .. tostring(os.clock()), "LBPD Officer Down!", root.Position, 20)
	end

	Debris:AddItem(aiModel, 2.0)
end

Remotes[GameConfig.Remotes.FireWeapon].OnServerEvent:Connect(function(
	shooter: Player,
	weaponId: any,
	origin: any,
	hitPos: any,
	_hitPart: any
)
	if not AntiCheat.CheckRateLimit(shooter, "FireWeapon", 12, 2) then
		return
	end
	if type(weaponId) ~= "string" or typeof(origin) ~= "Vector3" or typeof(hitPos) ~= "Vector3" then
		return
	end
	if isJailed(shooter) or isStunned(shooter) or isCuffedInBribe(shooter) or not isAlive(shooter) then
		return
	end

	local shooterProfile = PlayerStore.GetProfile(shooter)
	if shooterProfile.Surrendered then
		return
	end

	local weapon = getWeaponConfig(shooter, weaponId)
	if not weapon then
		return
	end

	-- Rate-limit shots per player
	local now = os.clock()
	local lastShot = lastShotTime[shooter.UserId] or 0
	if (now - lastShot) < (weapon.FireRate * 0.85) then
		return
	end
	lastShotTime[shooter.UserId] = now

	local shooterChar, _, shooterRoot, shooterHead = getCharacterParts(shooter)
	if not shooterChar or not shooterRoot then
		return
	end

	-- Lenny's Motel Safe Zone protection (block shooting from inside Safe Zone)
	if GameConfig.IsInSafeZone(shooterRoot.Position) then
		PlayerStore.Notify(shooter, "Safe Zone", "SAFE ZONE: No combat inside Lenny's Motel!", "warning")
		return
	end

	-- Validate origin near player head/root
	local anchorPos = if shooterHead then shooterHead.Position else shooterRoot.Position
	local rayOrigin = origin
	if (origin - anchorPos).Magnitude > 10 then
		rayOrigin = anchorPos
	end

	local delta = hitPos - rayOrigin
	if delta.Magnitude < 0.01 then
		return
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { shooterChar }

	local range: number = weapon.Range or 150
	local direction = delta.Unit * range
	local result = Workspace:Raycast(rayOrigin, direction, rayParams)
	local finalHitPos = if result then result.Position else (rayOrigin + direction)

	local tracerColor = if weaponId == "Taser"
		then Color3.fromRGB(0, 235, 255)
		elseif weaponId == "PolicePistol" then Color3.fromRGB(255, 220, 90)
		else Color3.fromRGB(255, 165, 40)

	Remotes[GameConfig.Remotes.WeaponFX]:FireAllClients(rayOrigin, finalHitPos, tracerColor)

	if not result or not result.Instance then
		return
	end

	-- Check if we hit another Player
	local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
	local targetPlayer = if hitModel then Players:GetPlayerFromCharacter(hitModel) else nil

	if targetPlayer and targetPlayer ~= shooter then
		local targetHum = hitModel and hitModel:FindFirstChildOfClass("Humanoid")
		if not targetHum or targetHum.Health <= 0 then
			return
		end

		-- Lenny's Motel Safe Zone protection (block hitting targets inside Safe Zone)
		local _, _, targetRoot = getCharacterParts(targetPlayer)
		if (targetRoot and GameConfig.IsInSafeZone(targetRoot.Position)) or GameConfig.IsInSafeZone(finalHitPos) then
			PlayerStore.Notify(shooter, "Safe Zone", "SAFE ZONE: No combat inside Lenny's Motel!", "warning")
			return
		end

		local targetProfile = PlayerStore.GetProfile(targetPlayer)
		local sRole = shooterProfile.Role
		local tRole = targetProfile.Role

		-- Friendly fire & RDM protection
		if sRole == GameConfig.Roles.Police and tRole == GameConfig.Roles.Police then
			return
		end
		if sRole == GameConfig.Roles.Citizen and tRole == GameConfig.Roles.Citizen then
			return
		end
		if
			sRole == GameConfig.Roles.Police
			and tRole == GameConfig.Roles.Citizen
			and targetProfile.WantedLevel == 0
			and not targetProfile.MaskOn
		then
			return
		end

		local prevHealth = targetHum.Health
		targetHum:TakeDamage(weapon.Damage or 15)

		if weaponId == "Taser" and targetHum.Health > 0 then
			applyTaserStun(targetPlayer, weapon.StunDuration or 3.0, "Officer " .. shooter.DisplayName)
		end

		-- Kill rewards / penalties
		if prevHealth > 0 and targetHum.Health <= 0 then
			if sRole ~= GameConfig.Roles.Police and tRole == GameConfig.Roles.Police then
				shooterProfile.WantedLevel = math.min(5, shooterProfile.WantedLevel + 2)
				shooterProfile.Role = GameConfig.Roles.Criminal
				lastSeenWanted[shooter.UserId] = shooterProfile.WantedLevel
				wantedHiddenSince[shooter.UserId] = now
				PlayerStore.SyncClient(shooter)
				updateArrestPrompt(shooter)
				PlayerStore.Notify(shooter, "Officer Down!", "Wanted Level +2! LBPD is converging!", "warning")
				PlayerStore.BroadcastCrimeAlert(
					"cop_down_" .. tostring(now),
					"Officer Down!",
					finalHitPos,
					25
				)
			elseif
				sRole == GameConfig.Roles.Police
				and (tRole == GameConfig.Roles.Criminal or targetProfile.WantedLevel > 0)
			then
				shooterProfile.BankCash += 250
				PlayerStore.SyncClient(shooter)
				PlayerStore.Notify(
					shooter,
					"Suspect Neutralized",
					"Earned $250 takedown bonus (arresting pays much more!).",
					"success"
				)
			end
		end
		return
	end

	-- Check if we hit an AI Patrol Officer
	local aiModel = findAIOfficerFromPart(result.Instance)
	if aiModel then
		if shooterProfile.Role == GameConfig.Roles.Police then
			return -- No Police-on-AI-Police friendly fire
		end
		local aiHum = aiModel:FindFirstChildOfClass("Humanoid")
		if not aiHum or aiHum.Health <= 0 then
			return
		end
		local prevHealth = aiHum.Health
		aiHum:TakeDamage(weapon.Damage or 15)
		if prevHealth > 0 and aiHum.Health <= 0 then
			handleAIOfficerKilled(aiModel, shooter)
		end
	end
end)

----------------------------------------------------------------------
-- 6. Smart AI Patrol Police & Wanted Level Decay
----------------------------------------------------------------------

local function getPatrolWaypoints(): { Vector3 }
	local points: { Vector3 } = {}
	local wpFolder = Workspace:FindFirstChild("PatrolWaypoints")
	if wpFolder then
		for i = 1, 8 do
			local wp = wpFolder:FindFirstChild("WP" .. tostring(i))
			if wp and wp:IsA("BasePart") and wp.Position.X >= -210 and not GameConfig.IsInSafeZone(wp.Position) then
				table.insert(points, wp.Position)
			end
		end
		if #points == 0 then
			for _, child in ipairs(wpFolder:GetChildren()) do
				if child:IsA("BasePart") and child.Position.X >= -210 and not GameConfig.IsInSafeZone(child.Position) then
					table.insert(points, child.Position)
				end
			end
		end
	end
	if #points == 0 then
		local base = getSpawnCFrame("PoliceSpawn").Position
		points = {
			base + Vector3.new(25, 0, 0),
			base + Vector3.new(25, 0, 40),
			base + Vector3.new(-25, 0, 40),
			base + Vector3.new(-25, 0, 0),
		}
	end
	return points
end

local function createMotor(
	name: string,
	part0: BasePart,
	part1: BasePart,
	c0: CFrame,
	c1: CFrame
): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1
	m.Parent = part0
	return m
end

local function buildAIOfficerModel(officerId: number, spawnPos: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "LBPD_Officer_" .. tostring(officerId)
	model:SetAttribute("OfficerId", officerId)

	local uniformBlue = Color3.fromRGB(24, 52, 108)
	local pantsNavy = Color3.fromRGB(16, 30, 60)
	local skinTone = Color3.fromRGB(232, 190, 152)
	local goldColor = Color3.fromRGB(250, 204, 21)

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.CanCollide = true
	root.Position = spawnPos + Vector3.new(0, 3.5, 0)
	root.Parent = model

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 2, 1)
	torso.Color = uniformBlue
	torso.Material = Enum.Material.SmoothPlastic
	torso.CanCollide = true
	torso.CFrame = root.CFrame
	torso.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.Color = skinTone
	head.Material = Enum.Material.SmoothPlastic
	head.CanCollide = false
	head.CFrame = torso.CFrame * CFrame.new(0, 1.6, 0)
	head.Parent = model

	local leftArm = Instance.new("Part")
	leftArm.Name = "Left Arm"
	leftArm.Size = Vector3.new(1, 2, 1)
	leftArm.Color = uniformBlue
	leftArm.Material = Enum.Material.SmoothPlastic
	leftArm.CanCollide = false
	leftArm.CFrame = torso.CFrame * CFrame.new(-1.5, 0, 0)
	leftArm.Parent = model

	local rightArm = Instance.new("Part")
	rightArm.Name = "Right Arm"
	rightArm.Size = Vector3.new(1, 2, 1)
	rightArm.Color = uniformBlue
	rightArm.Material = Enum.Material.SmoothPlastic
	rightArm.CanCollide = false
	rightArm.CFrame = torso.CFrame * CFrame.new(1.5, 0, 0)
	rightArm.Parent = model

	local leftLeg = Instance.new("Part")
	leftLeg.Name = "Left Leg"
	leftLeg.Size = Vector3.new(1, 2, 1)
	leftLeg.Color = pantsNavy
	leftLeg.Material = Enum.Material.SmoothPlastic
	leftLeg.CanCollide = false
	leftLeg.CFrame = torso.CFrame * CFrame.new(-0.5, -2, 0)
	leftLeg.Parent = model

	local rightLeg = Instance.new("Part")
	rightLeg.Name = "Right Leg"
	rightLeg.Size = Vector3.new(1, 2, 1)
	rightLeg.Color = pantsNavy
	rightLeg.Material = Enum.Material.SmoothPlastic
	rightLeg.CanCollide = false
	rightLeg.CFrame = torso.CFrame * CFrame.new(0.5, -2, 0)
	rightLeg.Parent = model

	-- Standard R6 Motor6D rig so Humanoid:MoveTo works reliably
	createMotor("RootJoint", root, torso, CFrame.new(0, 0, 0), CFrame.new(0, 0, 0))
	createMotor("Neck", torso, head, CFrame.new(0, 1.0, 0), CFrame.new(0, -0.6, 0))
	createMotor("Left Shoulder", torso, leftArm, CFrame.new(-1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	createMotor("Right Shoulder", torso, rightArm, CFrame.new(1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	createMotor("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1.0, 0), CFrame.new(0, 1.0, 0))
	createMotor("Right Hip", torso, rightLeg, CFrame.new(0.5, -1.0, 0), CFrame.new(0, 1.0, 0))

	-- Gold chest badge
	local badge = Instance.new("Part")
	badge.Name = "Badge"
	badge.Size = Vector3.new(0.32, 0.36, 0.08)
	badge.Color = goldColor
	badge.Material = Enum.Material.Metal
	badge.CanCollide = false
	badge.Massless = true
	badge.CFrame = torso.CFrame * CFrame.new(0.45, 0.35, -0.52)
	badge.Parent = model
	local badgeWeld = Instance.new("WeldConstraint")
	badgeWeld.Part0 = torso
	badgeWeld.Part1 = badge
	badgeWeld.Parent = badge

	-- Police cap & visor
	local cap = Instance.new("Part")
	cap.Name = "PoliceCap"
	cap.Size = Vector3.new(1.32, 0.42, 1.38)
	cap.Color = pantsNavy
	cap.Material = Enum.Material.Fabric
	cap.CanCollide = false
	cap.Massless = true
	cap.CFrame = head.CFrame * CFrame.new(0, 0.65, 0)
	cap.Parent = model
	local capWeld = Instance.new("WeldConstraint")
	capWeld.Part0 = head
	capWeld.Part1 = cap
	capWeld.Parent = cap

	local brim = Instance.new("Part")
	brim.Name = "CapBrim"
	brim.Size = Vector3.new(1.24, 0.1, 0.55)
	brim.Color = Color3.fromRGB(15, 23, 42)
	brim.Material = Enum.Material.SmoothPlastic
	brim.CanCollide = false
	brim.Massless = true
	brim.CFrame = head.CFrame * CFrame.new(0, 0.48, -0.78)
	brim.Parent = model
	local brimWeld = Instance.new("WeldConstraint")
	brimWeld.Part0 = cap
	brimWeld.Part1 = brim
	brimWeld.Parent = brim

	-- 3D LBPD Service Pistol welded to right arm
	local pistolModel = Instance.new("Model")
	pistolModel.Name = "AIOfficerPistol"
	pistolModel.Parent = model

	local function addPistolPiece(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.Massless = true
		p.CFrame = rightArm.CFrame * offset
		p.Parent = pistolModel

		local w = Instance.new("WeldConstraint")
		w.Part0 = rightArm
		w.Part1 = p
		w.Parent = p
	end

	addPistolPiece("Grip", Vector3.new(0.20, 0.55, 0.26), CFrame.new(0, -1.02, -0.18) * CFrame.Angles(math.rad(-15), 0, 0), Color3.fromRGB(22, 24, 28), Enum.Material.Plastic)
	addPistolPiece("Slide", Vector3.new(0.22, 0.28, 1.05), CFrame.new(0, -0.78, -0.58), Color3.fromRGB(35, 45, 62), Enum.Material.Metal)
	addPistolPiece("BarrelTip", Vector3.new(0.12, 0.12, 0.25), CFrame.new(0, -0.78, -1.15), Color3.fromRGB(16, 18, 22), Enum.Material.Metal)

	-- Overhead BillboardGui
	local bill = Instance.new("BillboardGui")
	bill.Name = "OfficerTag"
	bill.Size = UDim2.new(0, 130, 0, 28)
	bill.StudsOffset = Vector3.new(0, 2.3, 0)
	bill.AlwaysOnTop = false
	bill.MaxDistance = 75
	bill.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	lbl.BackgroundTransparency = 0.2
	lbl.TextColor3 = Color3.fromRGB(96, 165, 250)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = "LBPD Officer"
	lbl.Parent = bill

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = lbl

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.MaxHealth = 100
	hum.Health = 100
	hum.WalkSpeed = 14
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model

	model.PrimaryPart = root
	model.Parent = getAIPoliceFolder()
	return model
end

local function despawnAllAIOfficers()
	for _, state in ipairs(aiOfficers) do
		if state.model then
			state.model:Destroy()
			state.model = nil
		end
	end
end

local function isCopNearPlayer(player: Player, radius: number): boolean
	local _, _, pRoot = getCharacterParts(player)
	if not pRoot then
		return false
	end

	-- Check human Police
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local prof = PlayerStore.GetProfile(other)
			if prof.Role == GameConfig.Roles.Police and isAlive(other) then
				local _, _, oRoot = getCharacterParts(other)
				if oRoot and (oRoot.Position - pRoot.Position).Magnitude <= radius then
					return true
				end
			end
		end
	end

	-- Check AI Police
	for _, state in ipairs(aiOfficers) do
		if state.model and state.model.Parent then
			local aiRoot = state.model:FindFirstChild("HumanoidRootPart")
			local aiHum = state.model:FindFirstChildOfClass("Humanoid")
			if aiRoot and aiRoot:IsA("BasePart") and aiHum and aiHum.Health > 0 then
				if (aiRoot.Position - pRoot.Position).Magnitude <= radius then
					return true
				end
			end
		end
	end

	return false
end

local function updateWantedDecay(now: number)
	for _, player in ipairs(Players:GetPlayers()) do
		local profile = PlayerStore.GetProfile(player)
		local uid = player.UserId

		-- Keep arrest prompt synced whenever WantedLevel/BagValue changes from other scripts
		updateArrestPrompt(player)

		if profile.WantedLevel <= 0 then
			lastSeenWanted[uid] = 0
			wantedHiddenSince[uid] = nil
			continue
		end

		local prevWanted = lastSeenWanted[uid] or 0
		if profile.WantedLevel > prevWanted then
			-- Committed a new crime; reset hidden timer
			wantedHiddenSince[uid] = now
		end
		lastSeenWanted[uid] = profile.WantedLevel

		if isCopNearPlayer(player, AI_DETECT_RANGE) then
			wantedHiddenSince[uid] = now
		else
			local hiddenSince = wantedHiddenSince[uid]
			if not hiddenSince then
				wantedHiddenSince[uid] = now
			elseif (now - hiddenSince) >= WANTED_DECAY_SECONDS then
				profile.WantedLevel = math.max(0, profile.WantedLevel - 1)
				lastSeenWanted[uid] = profile.WantedLevel
				wantedHiddenSince[uid] = now

				if profile.WantedLevel == 0 and not profile.MaskOn and profile.BagValue == 0 then
					profile.Role = GameConfig.Roles.Citizen
					if profile.Surrendered then
						profile.Surrendered = false
						updateSurrenderVisual(player)
						applyMovementState(player)
					end
				end

				PlayerStore.SyncClient(player)
				updateArrestPrompt(player)
				PlayerStore.Notify(
					player,
					"Heat Cooled Down",
					string.format("You stayed hidden! Wanted Level is now %d.", profile.WantedLevel),
					"info"
				)
			end
		end
	end
end

-- Main lightweight AI Patrol + Wanted Decay Loop
task.spawn(function()
	task.wait(2)
	while true do
		task.wait(AI_LOOP_INTERVAL)
		local now = os.clock()

		local humanCopCount = PlayerStore.GetPlayerCountByRole(GameConfig.Roles.Police)
		if humanCopCount >= MAX_AI_OFFICERS then
			despawnAllAIOfficers()
		else
			local waypoints = getPatrolWaypoints()
			local desiredAI = MAX_AI_OFFICERS - humanCopCount

			for idx, state in ipairs(aiOfficers) do
				if idx > desiredAI then
					if state.model then
						state.model:Destroy()
						state.model = nil
					end
					continue
				end

				-- Check if AI model needs spawning
				local model = state.model
				local aiHum = if model then model:FindFirstChildOfClass("Humanoid") else nil
				local aiRoot = if model then model:FindFirstChild("HumanoidRootPart") else nil

				if not model or not model.Parent or not aiHum or aiHum.Health <= 0 or not aiRoot or not aiRoot:IsA("BasePart") then
					if model and model.Parent and aiHum and aiHum.Health <= 0 then
						-- Waiting for Debris cleanup
						state.model = nil
						if state.respawnAt < now then
							state.respawnAt = now + AI_RESPAWN_DELAY
						end
					elseif now >= state.respawnAt then
						local wpIndex = ((state.waypointIndex - 1) % #waypoints) + 1
						state.model = buildAIOfficerModel(state.id, waypoints[wpIndex])
						state.lastPos = waypoints[wpIndex]
						state.stuckTimer = 0
					end
					continue
				end

				-- Find closest Wanted Criminal within AI_DETECT_RANGE (ignore Safe Zone and X < -210)
				local targetPlayer: Player? = nil
				local targetRoot: BasePart? = nil
				local targetHum: Humanoid? = nil
				local closestDist = AI_DETECT_RANGE

				for _, p in ipairs(Players:GetPlayers()) do
					local prof = PlayerStore.GetProfile(p)
					if prof.WantedLevel > 0 and not isJailed(p) and not isCuffedInBribe(p) and isAlive(p) then
						local _, pHum, pRoot = getCharacterParts(p)
						if pHum and pRoot and pRoot.Position.X >= -210 and not GameConfig.IsInSafeZone(pRoot.Position) then
							local dist = (pRoot.Position - aiRoot.Position).Magnitude
							if dist < closestDist then
								closestDist = dist
								targetPlayer = p
								targetRoot = pRoot
								targetHum = pHum
							end
						end
					end
				end

				-- Never allow AI Patrol Police to chase or wander into X < -210 (Lenny's Motel Safe Zone side)
				if aiRoot.Position.X < -210 then
					targetPlayer = nil
					targetRoot = nil
					targetHum = nil
				end

				if targetPlayer and targetRoot and targetHum and targetRoot.Position.X >= -210 and not GameConfig.IsInSafeZone(targetRoot.Position) then
					-- Chase suspect
					aiHum.WalkSpeed = 17.5
					aiHum:MoveTo(targetRoot.Position)

					if closestDist <= AI_ARREST_RANGE and (now - state.lastArrestAt) >= 3.0 then
						state.lastArrestAt = now
						completeArrest(nil, targetPlayer, "LBPD Patrol Officer")
					elseif closestDist <= AI_SHOOT_RANGE and (now - state.lastShotAt) >= 1.6 then
						-- Line-of-sight check before firing
						local aiHead = model:FindFirstChild("Head")
						local originPos = if aiHead and aiHead:IsA("BasePart")
							then aiHead.Position
							else (aiRoot.Position + Vector3.new(0, 1.5, 0))
						local aimPos = targetRoot.Position
						local rayParams = RaycastParams.new()
						rayParams.FilterType = Enum.RaycastFilterType.Exclude
						rayParams.FilterDescendantsInstances = { model }

						local rayResult = Workspace:Raycast(originPos, (aimPos - originPos), rayParams)
						local targetChar = targetPlayer.Character
						if rayResult and targetChar and rayResult.Instance:IsDescendantOf(targetChar) then
							state.lastShotAt = now
							local useTaser = closestDist <= 38
							local color = if useTaser
								then Color3.fromRGB(0, 235, 255)
								else Color3.fromRGB(255, 215, 75)
							Remotes[GameConfig.Remotes.WeaponFX]:FireAllClients(originPos, rayResult.Position, color)

							if useTaser then
								targetHum:TakeDamage(5)
								if targetHum.Health > 0 then
									applyTaserStun(targetPlayer, 1.8, "LBPD Patrol Officer")
								end
							else
								targetHum:TakeDamage(10)
							end
						end
					end
				else
					-- Patrol waypoints
					aiHum.WalkSpeed = 13.5
					local wpIndex = ((state.waypointIndex - 1) % #waypoints) + 1
					local dest = waypoints[wpIndex]
					local distToWp = (Vector3.new(dest.X, aiRoot.Position.Y, dest.Z) - aiRoot.Position).Magnitude

					if distToWp <= 8 then
						state.waypointIndex = (wpIndex % #waypoints) + 1
						state.stuckTimer = 0
					else
						if (aiRoot.Position - state.lastPos).Magnitude < 1.0 then
							state.stuckTimer += AI_LOOP_INTERVAL
							if state.stuckTimer >= 10 then
								state.waypointIndex = (wpIndex % #waypoints) + 1
								state.stuckTimer = 0
							end
						else
							state.stuckTimer = 0
						end
						state.lastPos = aiRoot.Position
						aiHum:MoveTo(dest)
					end
				end
			end
		end

		updateWantedDecay(now)
	end
end)

----------------------------------------------------------------------
-- Player Lifecycle Hooks
----------------------------------------------------------------------

local function onCharacterAdded(player: Player, char: Model)
	task.defer(function()
		local hum = char:WaitForChild("Humanoid", 10)
		if not hum or not hum:IsA("Humanoid") then
			return
		end

		local profile = PlayerStore.GetProfile(player)
		profile.Surrendered = false

		PlayerStore.ApplyArmor(player)
		PlayerStore.UpdateMaskVisual(player)
		PlayerStore.UpdateBagVisual(player)
		if
			profile.EquippedWeapon
			and profile.EquippedWeapon ~= ""
			and not getWeaponConfig(player, profile.EquippedWeapon)
		then
			profile.EquippedWeapon = ""
		end
		PlayerStore.EquipWeaponVisual(player, profile.EquippedWeapon)
		updateSurrenderVisual(player)
		applyMovementState(player)
		updateArrestPrompt(player)

		-- Keep jailed players in jail if they respawn mid-sentence
		if isJailed(player) then
			task.wait(0.15)
			teleportPlayer(player, "JailSpawn")
		end

		hum.Died:Connect(function()
			local session = activeBribes[player.UserId]
			if session and not session.resolved then
				session.resolved = true
				activeBribes[player.UserId] = nil
			end
			stunnedUntil[player.UserId] = nil
		end)
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(char: Model)
		onCharacterAdded(player, char)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	onPlayerAdded(existingPlayer)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local uid = player.UserId
	lastBribePromptTime[uid] = nil
	jailedUntil[uid] = nil
	jailToken[uid] = nil
	stunnedUntil[uid] = nil
	lastShotTime[uid] = nil
	lastSeenWanted[uid] = nil
	wantedHiddenSince[uid] = nil

	-- Clean up bribe session if leaving player was the criminal
	if activeBribes[uid] then
		activeBribes[uid].resolved = true
		activeBribes[uid] = nil
	end

	-- Clean up any bribe session where leaving player was the arresting cop
	for crimId, session in pairs(activeBribes) do
		if session.copUserId == uid then
			session.resolved = true
			activeBribes[crimId] = nil
			if session.criminal.Parent == Players then
				applyMovementState(session.criminal)
				updateArrestPrompt(session.criminal)
				PlayerStore.Notify(session.criminal, "Officer Disconnected", "The arresting officer left — you are free!", "info")
			end
		end
	end
end)
