--!strict
-- GameConfig.luau (v2 — Authentic ROB RUN: Looty Bay)
-- Shared configuration for Desert State (Lenny's Motel Safe Zone) & Looty Bay City.

local GameConfig = {}

GameConfig.Remotes = {
	-- Client -> Server
	ToggleMask = "ToggleMask",
	ToggleSurrender = "ToggleSurrender",
	BuyItem = "BuyItem",
	SellLoot = "SellLoot",
	BankDeposit = "BankDeposit",
	SwitchRole = "SwitchRole",
	EquipWeapon = "EquipWeapon",         -- (weaponId: string?) -> welds 3D weapon model to character hand
	FireWeapon = "FireWeapon",
	ArrestTarget = "ArrestTarget",
	SendBribe = "SendBribe",
	RespondBribe = "RespondBribe",
	ToggleSiren = "ToggleSiren",
	SpawnVehicle = "SpawnVehicle",
	BuyHideout = "BuyHideout",
	PlayRoulette = "PlayRoulette",       -- (betColor: "Red" | "Black" | "Green", amount: number)
	PayDebt = "PayDebt",                 -- (amount: number)
	RequestSync = "RequestSync",

	-- Server -> Client
	StateSync = "StateSync",
	Notify = "Notify",
	CrimeAlert = "CrimeAlert",
	WeaponFX = "WeaponFX",
	BribeOffer = "BribeOffer",
	PromptBribe = "PromptBribe",
	RouletteResult = "RouletteResult",   -- ({number: number, color: string, won: boolean, payout: number})
	OpenRoulette = "OpenRoulette",       -- ()
}

GameConfig.Roles = {
	Citizen = "Citizen",
	Criminal = "Criminal",
	Police = "Police",
}

-- Safe Zone bounds: Desert State — Lenny's Motel (X: -395..-215, Z: -115..115)
GameConfig.SafeZone = {
	MinX = -395,
	MaxX = -215,
	MinZ = -115,
	MaxZ = 115,
}

function GameConfig.IsInSafeZone(pos: Vector3): boolean
	local s = GameConfig.SafeZone
	return pos.X >= s.MinX and pos.X <= s.MaxX and pos.Z >= s.MinZ and pos.Z <= s.MaxZ
end

function GameConfig.GetDistrictName(pos: Vector3): (string, boolean)
	if GameConfig.IsInSafeZone(pos) then
		return "DESERT // LENNY'S MOTEL", true
	elseif pos.X < -180 then
		return "DESERT HIGHWAY BRIDGE", false
	elseif pos.Z > 85 and pos.X > 65 then
		return "LOOTY BAY // DOCKS", false
	elseif pos.X > 65 then
		return "LOOTY BAY // PARKSIDE", false
	elseif pos.Z > 60 then
		return "LOOTY BAY // SUNNY BEACH", false
	else
		return "LOOTY BAY // DOWNTOWN", false
	end
end

GameConfig.StartingData = {
	BankCash = 600,
	PocketCash = 200,
	Debt = 1000000, -- Authentic ROB RUN $1,000,000 Lenny's Debt!
	BagValue = 0,
	BagItems = {}, -- Array of { Name = string, Value = number }
	BagCapacity = 2500,
	BagTier = "StarterBag",
	WantedLevel = 0,
	Role = "Citizen",
	MaskOn = false,
	Surrendered = false,
	EquippedWeapon = "",
	OwnedItems = {
		StarterBag = true,
		RentalCar = true,
	},
	OwnedHideout = "",
	Arrests = 0,
	HeistsCompleted = 0,
}

-- Black Market & Suspicious Door Catalog
GameConfig.ShopItems = {
	{
		Id = "Lockpick",
		Name = "Pro Lockpick",
		Category = "Tools",
		Price = 350,
		Description = "Cracks safes & ATMs 45% faster and lowers alarm chance.",
		Icon = "LP",
	},
	{
		Id = "BankDrill",
		Name = "Thermal Vault Drill",
		Category = "Tools",
		Price = 1800,
		Description = "Breaches Central Bank Vault 50% faster with +25% gold value.",
		Icon = "DRL",
	},
	{
		Id = "ProDuffel",
		Name = "Pro Duffel Bag",
		Category = "Bags",
		Price = 1200,
		Capacity = 6500,
		Description = "Increases loot carry capacity to $6,500.",
		Icon = "BG2",
	},
	{
		Id = "HeavyHauler",
		Name = "Heavy Hauler Bag",
		Category = "Bags",
		Price = 3500,
		Capacity = 16000,
		Description = "Max loot carry capacity ($16,000) for Bank Vault & Art runs.",
		Icon = "BG3",
	},
	{
		Id = "Pistol",
		Name = "9mm Street Pistol",
		Category = "Weapons",
		Price = 900,
		Damage = 22,
		FireRate = 0.28,
		MagSize = 12,
		Range = 145,
		Description = "Reliable semi-auto sidearm (3D held model).",
		Icon = "P9",
	},
	{
		Id = "TacticalRifle",
		Name = "AK-74 Tactical",
		Category = "Weapons",
		Price = 3200,
		Damage = 28,
		FireRate = 0.13,
		MagSize = 30,
		Range = 220,
		Description = "High-power automatic rifle from the Black Market.",
		Icon = "AK",
	},
	{
		Id = "KevlarVest",
		Name = "Kevlar Armor Vest",
		Category = "Gear",
		Price = 1500,
		BonusHealth = 60,
		Description = "Boosts Max Health to 160 for tough shootouts.",
		Icon = "ARM",
	},
	{
		Id = "GetawayCar",
		Name = "Turbo Getaway Coupe",
		Category = "Vehicles",
		Price = 4000,
		Description = "Fast sports coupe spawnable at Lenny's Motel & Hideout.",
		Icon = "CAR",
	},
}

GameConfig.PoliceWeapons = {
	PolicePistol = {
		Id = "PolicePistol",
		Name = "LBPD Service Pistol",
		Damage = 24,
		FireRate = 0.25,
		MagSize = 15,
		Range = 160,
	},
	Taser = {
		Id = "Taser",
		Name = "LBPD Taser",
		Damage = 8,
		StunDuration = 3.0,
		FireRate = 1.2,
		MagSize = 4,
		Range = 48,
	},
}

GameConfig.Robberies = {
	ATM = {
		DisplayName = "Street ATM",
		MinLoot = 350,
		MaxLoot = 680,
		BaseHoldTime = 3.0,
		Cooldown = 35,
		WantedGain = 1,
		AlarmChance = 0.45,
		ItemName = "ATM Cash Bundle",
	},
	ConvenienceRegister = {
		DisplayName = "24/7 Register",
		MinLoot = 550,
		MaxLoot = 980,
		BaseHoldTime = 3.5,
		Cooldown = 45,
		WantedGain = 1,
		AlarmChance = 0.60,
		ItemName = "Register Cash",
	},
	JewelryCase = {
		DisplayName = "Jewelry Display",
		MinLoot = 1250,
		MaxLoot = 2200,
		BaseHoldTime = 4.2,
		Cooldown = 60,
		WantedGain = 2,
		AlarmChance = 0.75,
		ItemName = "Diamond Watch",
	},
	TechCrate = {
		DisplayName = "Tech Vault Crate",
		MinLoot = 1100,
		MaxLoot = 1850,
		BaseHoldTime = 3.8,
		Cooldown = 55,
		WantedGain = 2,
		AlarmChance = 0.65,
		ItemName = "Encrypted Laptop",
	},
	HotelSafe = {
		DisplayName = "Grand Hotel Safe",
		MinLoot = 1600,
		MaxLoot = 2600,
		BaseHoldTime = 4.5,
		Cooldown = 65,
		WantedGain = 2,
		AlarmChance = 0.70,
		ItemName = "VIP Bearer Bonds",
	},
	ArtArtifact = {
		DisplayName = "Gallery Masterpiece",
		MinLoot = 2200,
		MaxLoot = 3600,
		BaseHoldTime = 5.0,
		Cooldown = 75,
		WantedGain = 3,
		AlarmChance = 0.85,
		ItemName = "Stolen Masterpiece",
	},
	BankVaultGold = {
		DisplayName = "Central Bank Gold",
		MinLoot = 3200,
		MaxLoot = 5200,
		BaseHoldTime = 5.5,
		Cooldown = 90,
		WantedGain = 3,
		AlarmChance = 1.0,
		ItemName = "24K Gold Bars",
	},
}

GameConfig.Hideouts = {
	MotelGarage = {
		Id = "MotelGarage",
		Name = "Lenny's Desert Garage",
		Price = 2500,
	},
	DocksWarehouse = {
		Id = "DocksWarehouse",
		Name = "Docks Safe House",
		Price = 6000,
	},
}

function GameConfig.GetShopItem(itemId: string)
	for _, item in ipairs(GameConfig.ShopItems) do
		if item.Id == itemId then
			return item
		end
	end
	return nil
end

return GameConfig
