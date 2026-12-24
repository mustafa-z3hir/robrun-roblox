--!strict
-- PlayerStore.luau (v2 — ModuleScript in ServerScriptService)
-- Central runtime state store, Remote bootstrapper, Attribute hydrator,
-- 3D Duffel Bag, 3D Ski Mask, and Multi-Part 3D Held Weapon Welder!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local PlayerStore = {}
PlayerStore.Profiles = {} :: { [number]: any }
PlayerStore.Remotes = {} :: { [string]: RemoteEvent }

local function initRemotes()
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, remoteName in pairs(GameConfig.Remotes) do
		local ev = folder:FindFirstChild(remoteName)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = remoteName
			ev.Parent = folder
		end
		PlayerStore.Remotes[remoteName] = ev :: RemoteEvent
	end
end

initRemotes()

-- Hydrate StringValue config tags into native Roblox Attributes
local function hydrateAttributes()
	for _, folderName in ipairs({ "RobberyTargets", "Interactables" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, obj in ipairs(folder:GetChildren()) do
				for _, child in ipairs(obj:GetChildren()) do
					if child:IsA("StringValue") then
						obj:SetAttribute(child.Name, child.Value)
					end
				end
			end
		end
	end
end

hydrateAttributes()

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

function PlayerStore.GetProfile(player: Player)
	local profile = PlayerStore.Profiles[player.UserId]
	if not profile then
		profile = deepCopy(GameConfig.StartingData)
		PlayerStore.Profiles[player.UserId] = profile
	end
	return profile
end

function PlayerStore.UpdateLeaderstats(player: Player)
	local profile = PlayerStore.GetProfile(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local cash = Instance.new("IntValue")
		cash.Name = "Bank $"
		cash.Parent = ls

		local bag = Instance.new("IntValue")
		bag.Name = "Bag $"
		bag.Parent = ls

		local role = Instance.new("StringValue")
		role.Name = "Role"
		role.Parent = ls
	end

	local cashVal = ls:FindFirstChild("Bank $") :: IntValue?
	if cashVal then
		cashVal.Value = math.floor(profile.BankCash)
	end
	local bagVal = ls:FindFirstChild("Bag $") :: IntValue?
	if bagVal then
		bagVal.Value = math.floor(profile.BagValue)
	end
	local roleVal = ls:FindFirstChild("Role") :: StringValue?
	if roleVal then
		roleVal.Value = profile.Role
	end

	local teamObj = Teams:FindFirstChild(profile.Role)
	if teamObj and teamObj:IsA("Team") then
		player.Team = teamObj
	end
end

function PlayerStore.SyncClient(player: Player)
	local profile = PlayerStore.GetProfile(player)
	PlayerStore.UpdateLeaderstats(player)
	local ev = PlayerStore.Remotes[GameConfig.Remotes.StateSync]
	if ev then
		ev:FireClient(player, profile)
	end
end

function PlayerStore.Notify(player: Player, title: string, message: string, kind: string?)
	local ev = PlayerStore.Remotes[GameConfig.Remotes.Notify]
	if ev then
		ev:FireClient(player, title, message, kind or "info")
	end
end

function PlayerStore.BroadcastCrimeAlert(alertId: string, title: string, position: Vector3, duration: number?)
	local ev = PlayerStore.Remotes[GameConfig.Remotes.CrimeAlert]
	if not ev then
		return
	end
	local payload = {
		Id = alertId,
		Title = title,
		Position = position,
		Duration = duration or 25,
	}
	for _, p in ipairs(Players:GetPlayers()) do
		local prof = PlayerStore.GetProfile(p)
		if prof.Role == GameConfig.Roles.Police or prof.Role == GameConfig.Roles.Criminal then
			ev:FireClient(p, payload)
		end
	end
end

-- Detailed 3D Duffel Bag strapped to player's back
function PlayerStore.UpdateBagVisual(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end

	local existing = char:FindFirstChild("RobRunDuffelBag")
	local profile = PlayerStore.GetProfile(player)

	if profile.BagValue <= 0 then
		if existing then
			existing:Destroy()
		end
		return
	end

	local fillRatio = math.clamp(profile.BagValue / math.max(1, profile.BagCapacity), 0.15, 1)
	local bagModel: Model
	local mainBody: Part
	if existing and existing:IsA("Model") then
		bagModel = existing
		mainBody = bagModel:FindFirstChild("MainBody") :: Part
	else
		bagModel = Instance.new("Model")
		bagModel.Name = "RobRunDuffelBag"
		bagModel.Parent = char

		mainBody = Instance.new("Part")
		mainBody.Name = "MainBody"
		mainBody.Material = Enum.Material.Fabric
		mainBody.CanCollide = false
		mainBody.Massless = true
		mainBody.Parent = bagModel

		local strap = Instance.new("Part")
		strap.Name = "Strap"
		strap.Size = Vector3.new(1.7, 0.25, 1.1)
		strap.Color = Color3.fromRGB(15, 18, 24)
		strap.Material = Enum.Material.Fabric
		strap.CanCollide = false
		strap.Massless = true
		strap.CFrame = torso.CFrame * CFrame.new(0, 0.35, 0.55)
		strap.Parent = bagModel

		local zip = Instance.new("Part")
		zip.Name = "Zipper"
		zip.Size = Vector3.new(1.4, 0.12, 0.12)
		zip.Color = Color3.fromRGB(234, 179, 8)
		zip.Material = Enum.Material.Metal
		zip.CanCollide = false
		zip.Massless = true
		zip.CFrame = torso.CFrame * CFrame.new(0, 0.55, 0.95)
		zip.Parent = bagModel

		for _, part in ipairs({ mainBody, strap, zip }) do
			local w = Instance.new("WeldConstraint")
			w.Part0 = torso
			w.Part1 = part
			w.Parent = part
		end
	end

	if mainBody then
		mainBody.Size = Vector3.new(1.55 + fillRatio * 0.45, 1.15 + fillRatio * 0.35, 0.95 + fillRatio * 0.35)
		if fillRatio >= 0.9 then
			mainBody.Color = Color3.fromRGB(202, 138, 4)
		elseif fillRatio >= 0.45 then
			mainBody.Color = Color3.fromRGB(22, 101, 52)
		else
			mainBody.Color = Color3.fromRGB(30, 41, 59)
		end
		mainBody.CFrame = torso.CFrame * CFrame.new(0, -0.1, 0.92)
	end
end

-- Detailed 3D Ski Mask welded to head
function PlayerStore.UpdateMaskVisual(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	local existing = char:FindFirstChild("RobRunSkiMask")
	local profile = PlayerStore.GetProfile(player)

	if not profile.MaskOn then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end

	local mask = Instance.new("Part")
	mask.Name = "RobRunSkiMask"
	mask.Size = head.Size + Vector3.new(0.14, 0.14, 0.14)
	mask.Color = Color3.fromRGB(18, 20, 26)
	mask.Material = Enum.Material.Fabric
	mask.CanCollide = false
	mask.Massless = true
	mask.CFrame = head.CFrame
	mask.Parent = char

	local visor = Instance.new("Part")
	visor.Name = "EyeStrip"
	visor.Size = Vector3.new(head.Size.X * 0.72, 0.24, 0.08)
	visor.Color = Color3.fromRGB(220, 38, 38)
	visor.Material = Enum.Material.Neon
	visor.CanCollide = false
	visor.Massless = true
	visor.CFrame = head.CFrame * CFrame.new(0, 0.12, -(head.Size.Z * 0.5 + 0.08))
	visor.Parent = mask

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = head
	w1.Part1 = mask
	w1.Parent = mask

	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = mask
	w2.Part1 = visor
	w2.Parent = visor
end

-- Multi-Part 3D Held Weapon Model welded to RightHand / Right Arm!
function PlayerStore.EquipWeaponVisual(player: Player, weaponId: string?)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("RobRunHeldWeapon")
	if old then
		old:Destroy()
	end
	if not weaponId or weaponId == "" then
		return
	end

	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local model = Instance.new("Model")
	model.Name = "RobRunHeldWeapon"
	model.Parent = char

	local function addPiece(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.Massless = true
		p.CFrame = hand.CFrame * offset
		p.Parent = model

		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = p
		w.Parent = p
		return p
	end

	if weaponId == "TacticalRifle" then
		-- AK-74 Tactical: wood stock, dark steel receiver, curved mag, barrel, sight
		addPiece("Receiver", Vector3.new(0.28, 0.36, 1.5), CFrame.new(0, -0.25, -0.85), Color3.fromRGB(28, 32, 38), Enum.Material.Metal)
		addPiece("Stock", Vector3.new(0.24, 0.32, 0.85), CFrame.new(0, -0.28, 0.25), Color3.fromRGB(122, 72, 36), Enum.Material.Wood)
		addPiece("Handguard", Vector3.new(0.26, 0.30, 0.75), CFrame.new(0, -0.25, -1.85), Color3.fromRGB(122, 72, 36), Enum.Material.Wood)
		addPiece("Barrel", Vector3.new(0.14, 0.14, 1.15), CFrame.new(0, -0.20, -2.55), Color3.fromRGB(20, 22, 26), Enum.Material.Metal)
		addPiece("Magazine", Vector3.new(0.20, 0.75, 0.28), CFrame.new(0, -0.72, -1.05) * CFrame.Angles(math.rad(16), 0, 0), Color3.fromRGB(40, 44, 52), Enum.Material.Metal)
	elseif weaponId == "Taser" then
		-- LBPD Yellow/Black Taser with cyan emitter tip
		addPiece("Grip", Vector3.new(0.22, 0.50, 0.24), CFrame.new(0, -0.35, -0.15) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(20, 22, 26), Enum.Material.Plastic)
		addPiece("Body", Vector3.new(0.28, 0.32, 0.90), CFrame.new(0, -0.12, -0.50), Color3.fromRGB(250, 204, 21), Enum.Material.SmoothPlastic)
		addPiece("Prongs", Vector3.new(0.20, 0.16, 0.16), CFrame.new(0, -0.12, -1.00), Color3.fromRGB(56, 189, 248), Enum.Material.Neon)
	else
		-- 9mm Street Pistol / LBPD Service Pistol
		local slideColor = if weaponId == "PolicePistol" then Color3.fromRGB(35, 45, 62) else Color3.fromRGB(48, 52, 60)
		addPiece("Grip", Vector3.new(0.20, 0.55, 0.26), CFrame.new(0, -0.35, -0.15) * CFrame.Angles(math.rad(-15), 0, 0), Color3.fromRGB(22, 24, 28), Enum.Material.Plastic)
		addPiece("Slide", Vector3.new(0.22, 0.28, 1.05), CFrame.new(0, -0.10, -0.55), slideColor, Enum.Material.Metal)
		addPiece("BarrelTip", Vector3.new(0.12, 0.12, 0.25), CFrame.new(0, -0.10, -1.12), Color3.fromRGB(16, 18, 22), Enum.Material.Metal)
	end
end

function PlayerStore.ApplyArmor(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local profile = PlayerStore.GetProfile(player)
	if profile.OwnedItems.KevlarVest then
		hum.MaxHealth = 160
		hum.Health = math.min(hum.MaxHealth, math.max(hum.Health, 160))
	else
		hum.MaxHealth = 100
	end
end

function PlayerStore.GetPlayerCountByRole(roleName: string): number
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		local prof = PlayerStore.Profiles[p.UserId]
		if prof and prof.Role == roleName then
			count += 1
		end
	end
	return count
end

return PlayerStore
