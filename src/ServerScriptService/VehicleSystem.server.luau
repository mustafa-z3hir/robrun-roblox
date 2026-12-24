--!strict
-- VehicleSystem.server.luau (v2 — ROB RUN: Looty Bay)
-- Stylized low-poly 3D arcade vehicles (RentalCar, GetawayCar, PoliceCruiser)
-- built on a rock-solid glitch-free chassis (VehicleSeat + AlignOrientation upright stabilizer
-- + Heartbeat arcade velocity/steering).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PlayerStore = require(ServerScriptService:WaitForChild("PlayerStore"))

type VehicleSpec = {
	DisplayName: string,
	MaxSpeed: number,
	ReverseSpeed: number,
	Acceleration: number,
	BrakeRate: number,
	TurnRate: number,
	BodyColor: Color3,
	AccentColor: Color3,
	BumperColor: Color3,
	Length: number,
	Width: number,
	BodyHeight: number,
	CabinHeight: number,
	WheelDiameter: number,
	HasSpoiler: boolean,
	HasDualExhaust: boolean,
	HasUnderglow: boolean,
	IsPolice: boolean,
	HasTwoToneTrim: boolean,
}

type VehicleRecord = {
	model: Model,
	chassis: Part,
	seat: VehicleSeat,
	spec: VehicleSpec,
	vehicleId: string,
	ownerUserId: number?,
	currentSpeed: number,
	sirenOn: boolean,
	redLight: Part?,
	blueLight: Part?,
	sirenGlow: PointLight?,
}

local VEHICLE_SPECS: { [string]: VehicleSpec } = {
	RentalCar = {
		DisplayName = "Desert Retro Sedan",
		MaxSpeed = 64,
		ReverseSpeed = 28,
		Acceleration = 50,
		BrakeRate = 72,
		TurnRate = 2.35,
		BodyColor = Color3.fromRGB(214, 190, 142), -- Desert Sand
		AccentColor = Color3.fromRGB(20, 134, 140), -- Retro Teal two-tone
		BumperColor = Color3.fromRGB(203, 213, 225), -- Chrome silver
		Length = 13.2,
		Width = 6.4,
		BodyHeight = 1.18,
		CabinHeight = 1.88,
		WheelDiameter = 2.1,
		HasSpoiler = false,
		HasDualExhaust = false,
		HasUnderglow = false,
		IsPolice = false,
		HasTwoToneTrim = true,
	},
	GetawayCar = {
		DisplayName = "Turbo Getaway Coupe",
		MaxSpeed = 98,
		ReverseSpeed = 40,
		Acceleration = 82,
		BrakeRate = 98,
		TurnRate = 2.9,
		BodyColor = Color3.fromRGB(215, 28, 36), -- Aggressive Crimson
		AccentColor = Color3.fromRGB(20, 22, 26), -- Carbon Fiber Black
		BumperColor = Color3.fromRGB(36, 40, 48), -- Dark metallic carbon
		Length = 13.8,
		Width = 6.8,
		BodyHeight = 1.02,
		CabinHeight = 1.52,
		WheelDiameter = 2.0,
		HasSpoiler = true,
		HasDualExhaust = true,
		HasUnderglow = true,
		IsPolice = false,
		HasTwoToneTrim = false,
	},
	PoliceCruiser = {
		DisplayName = "LBPD Interceptor Cruiser",
		MaxSpeed = 90,
		ReverseSpeed = 36,
		Acceleration = 74,
		BrakeRate = 92,
		TurnRate = 2.7,
		BodyColor = Color3.fromRGB(18, 22, 30), -- Tactical Black
		AccentColor = Color3.fromRGB(241, 245, 249), -- Crisp LBPD White
		BumperColor = Color3.fromRGB(55, 62, 74), -- Gunmetal steel
		Length = 13.8,
		Width = 6.6,
		BodyHeight = 1.2,
		CabinHeight = 1.85,
		WheelDiameter = 2.15,
		HasSpoiler = false,
		HasDualExhaust = false,
		HasUnderglow = false,
		IsPolice = true,
		HasTwoToneTrim = false,
	},
}

-- Folder to keep all vehicles organized in Workspace
local vehiclesFolder = Workspace:FindFirstChild("RobRunVehicles")
if not vehiclesFolder then
	local f = Instance.new("Folder")
	f.Name = "RobRunVehicles"
	f.Parent = Workspace
	vehiclesFolder = f
end

-- Active vehicle tracking
local activeVehicles: { [Model]: VehicleRecord } = {}
local playerVehicles: { [number]: Model } = {}

-- ============================================================================
-- Vehicle Construction Helpers
-- ============================================================================

local function weldPart(basePart: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = basePart
	weld.Part1 = part
	weld.Parent = part
end

type PartProps = {
	Name: string?,
	Shape: Enum.PartType?,
	Size: Vector3?,
	Color: Color3?,
	Material: Enum.Material?,
	Transparency: number?,
	Reflectance: number?,
	CanCollide: boolean?,
	Massless: boolean?,
	CFrame: CFrame?,
}

local function makePart(props: PartProps, parent: Instance, weldTo: BasePart?): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	p.Shape = props.Shape or Enum.PartType.Block
	p.Size = props.Size or Vector3.new(1, 1, 1)
	p.Color = props.Color or Color3.fromRGB(200, 200, 200)
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Reflectance = props.Reflectance or 0
	p.CanCollide = props.CanCollide == true
	p.Massless = props.Massless ~= false
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = props.CFrame or CFrame.new()
	p.Parent = parent
	if weldTo then
		weldPart(weldTo, p)
	end
	return p
end

local function buildVehicle(vehicleId: string, spawnCFrame: CFrame, ownerUserId: number?): (Model?, VehicleRecord?)
	local spec = VEHICLE_SPECS[vehicleId]
	if not spec then
		return nil, nil
	end

	local model = Instance.new("Model")
	model.Name = vehicleId .. (if ownerUserId then ("_" .. tostring(ownerUserId)) else "_World")
	model:SetAttribute("VehicleType", vehicleId)
	if ownerUserId then
		model:SetAttribute("OwnerUserId", ownerUserId)
	end

	local L = spec.Length
	local W = spec.Width
	local bodyH = spec.BodyHeight
	local cabinH = spec.CabinHeight
	local wheelD = spec.WheelDiameter
	local wheelR = wheelD * 0.5

	-- Invisible low-friction physics chassis (only collidable part for snag-free driving).
	-- Bottom sits at local Y = -0.75; tires align flush to Y = -0.75.
	local chassisH = 1.5
	local chassis = makePart({
		Name = "Chassis",
		Size = Vector3.new(W - 0.15, chassisH, L - 0.15),
		Color = spec.BodyColor,
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = true,
		Massless = false,
		CFrame = spawnCFrame,
	}, model, nil)
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.04, 0.0, 1.0, 1.0)
	model.PrimaryPart = chassis

	-- Upright stabilizer (keeps local +Y aligned to world +Y, leaving Yaw 100% free)
	local uprightAtt = Instance.new("Attachment")
	uprightAtt.Name = "UprightAttachment"
	uprightAtt.CFrame = CFrame.Angles(0, 0, math.rad(90))
	uprightAtt.Parent = chassis

	local align = Instance.new("AlignOrientation")
	align.Name = "UprightStabilizer"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = uprightAtt
	align.PrimaryAxisOnly = true
	align.CFrame = CFrame.Angles(0, 0, math.rad(90))
	align.RigidityEnabled = false
	align.MaxTorque = 2e6
	align.Responsiveness = 35
	align.Parent = chassis

	local groundY = -chassisH * 0.5 -- -0.75
	local wheelCenterY = groundY + wheelR
	local underbodyY = groundY + 0.52
	local bodyY = underbodyY + 0.14 + bodyH * 0.5
	local bodyTop = bodyY + bodyH * 0.5

	-- Driver VehicleSeat & Passenger Seat
	local seatY = bodyTop - 0.15
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2.1, 0.65, 2.1)
	seat.Color = Color3.fromRGB(28, 30, 36)
	seat.Material = Enum.Material.Fabric
	seat.CanCollide = false
	seat.Massless = true
	seat.HeadsUpDisplay = true
	seat.MaxSpeed = spec.MaxSpeed
	seat.Torque = 0 -- Driven cleanly by Heartbeat arcade physics
	seat.TurnSpeed = spec.TurnRate
	seat.CFrame = spawnCFrame * CFrame.new(-W * 0.21, seatY, 0.15)
	seat.Parent = model
	weldPart(chassis, seat)

	local passSeat = Instance.new("Seat")
	passSeat.Name = "PassengerSeat"
	passSeat.Size = Vector3.new(2.1, 0.65, 2.1)
	passSeat.Color = Color3.fromRGB(28, 30, 36)
	passSeat.Material = Enum.Material.Fabric
	passSeat.CanCollide = false
	passSeat.Massless = true
	passSeat.CFrame = spawnCFrame * CFrame.new(W * 0.21, seatY, 0.15)
	passSeat.Parent = model
	weldPart(chassis, passSeat)

	-- ========================================================================
	-- Stylized Low-Poly 3D Car Body (~24-28 welded massless visual parts)
	-- ========================================================================

	-- 1. Dark underbody pan
	makePart({
		Name = "Underbody",
		Size = Vector3.new(W - 0.7, 0.3, L - 0.9),
		Color = Color3.fromRGB(22, 24, 28),
		Material = Enum.Material.Metal,
		CFrame = spawnCFrame * CFrame.new(0, underbodyY, 0),
	}, model, chassis)

	-- 2. Main sculpted lower body tub
	makePart({
		Name = "LowerBody",
		Size = Vector3.new(W - 0.35, bodyH, L - 0.6),
		Color = spec.BodyColor,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.08,
		CFrame = spawnCFrame * CFrame.new(0, bodyY, 0),
	}, model, chassis)

	-- 3. Sculpted hood (slightly sloped forward)
	local hoodLen = L * 0.32
	local hoodZ = -(L * 0.5 - hoodLen * 0.5 - 0.25)
	makePart({
		Name = "Hood",
		Size = Vector3.new(W - 0.75, 0.34, hoodLen),
		Color = if spec.HasSpoiler then spec.AccentColor else spec.BodyColor,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.1,
		CFrame = spawnCFrame * CFrame.new(0, bodyTop + 0.08, hoodZ) * CFrame.Angles(math.rad(-3.5), 0, 0),
	}, model, chassis)

	-- 4. Sculpted rear trunk decklid
	local trunkLen = L * 0.22
	local trunkZ = L * 0.5 - trunkLen * 0.5 - 0.25
	makePart({
		Name = "Trunk",
		Size = Vector3.new(W - 0.65, 0.32, trunkLen),
		Color = spec.BodyColor,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.08,
		CFrame = spawnCFrame * CFrame.new(0, bodyTop + 0.06, trunkZ) * CFrame.Angles(math.rad(2.5), 0, 0),
	}, model, chassis)

	-- 5-6. Flared wheel-well fenders / side body panels (left & right)
	local fenderColor = if spec.IsPolice
		then spec.AccentColor
		elseif spec.HasTwoToneTrim then spec.AccentColor
		else spec.BodyColor
	local fenderLen = if spec.IsPolice then L * 0.44 else L - 1.1
	local fenderHeight = if spec.HasTwoToneTrim then 0.42 else bodyH * 0.76
	local fenderY = if spec.HasTwoToneTrim then bodyY - 0.18 else bodyY + 0.06
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = if side == -1 then "FenderLeft" else "FenderRight",
			Size = Vector3.new(0.28, fenderHeight, fenderLen),
			Color = fenderColor,
			Material = Enum.Material.SmoothPlastic,
			Reflectance = 0.08,
			CFrame = spawnCFrame * CFrame.new(side * (W * 0.5 - 0.1), fenderY, 0.1),
		}, model, chassis)
	end

	-- 7-10. Sloped tinted cabin, windshield, rear window & roof
	local cabinL = L * 0.34
	local cabinZ = 0.45
	local cabinW = W - 1.05
	local slopeRun = if spec.HasSpoiler then 1.35 else 1.05
	local slopeLen = math.sqrt(cabinH * cabinH + slopeRun * slopeRun)
	local slopeAngle = math.atan2(slopeRun, cabinH)

	makePart({
		Name = "CabinGlass",
		Size = Vector3.new(cabinW, cabinH, cabinL),
		Color = Color3.fromRGB(16, 26, 44),
		Material = Enum.Material.Glass,
		Transparency = 0.4,
		Reflectance = 0.15,
		CFrame = spawnCFrame * CFrame.new(0, bodyTop + cabinH * 0.5, cabinZ),
	}, model, chassis)

	-- Sloped front windshield
	local frontRoofZ = cabinZ - cabinL * 0.5
	makePart({
		Name = "Windshield",
		Size = Vector3.new(cabinW - 0.06, slopeLen, 0.16),
		Color = Color3.fromRGB(18, 30, 50),
		Material = Enum.Material.Glass,
		Transparency = 0.4,
		Reflectance = 0.2,
		CFrame = spawnCFrame
			* CFrame.new(0, bodyTop + cabinH * 0.5, frontRoofZ - slopeRun * 0.5)
			* CFrame.Angles(slopeAngle, 0, 0),
	}, model, chassis)

	-- Sloped rear window
	local rearRoofZ = cabinZ + cabinL * 0.5
	local rearRun = slopeRun * 0.9
	local rearLen = math.sqrt(cabinH * cabinH + rearRun * rearRun)
	local rearAngle = math.atan2(rearRun, cabinH)
	makePart({
		Name = "RearWindow",
		Size = Vector3.new(cabinW - 0.06, rearLen, 0.16),
		Color = Color3.fromRGB(18, 30, 50),
		Material = Enum.Material.Glass,
		Transparency = 0.4,
		Reflectance = 0.2,
		CFrame = spawnCFrame
			* CFrame.new(0, bodyTop + cabinH * 0.5, rearRoofZ + rearRun * 0.5)
			* CFrame.Angles(-rearAngle, 0, 0),
	}, model, chassis)

	-- Roof panel
	makePart({
		Name = "Roof",
		Size = Vector3.new(cabinW + 0.16, 0.26, cabinL + 0.2),
		Color = spec.AccentColor,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.1,
		CFrame = spawnCFrame * CFrame.new(0, bodyTop + cabinH + 0.1, cabinZ),
	}, model, chassis)

	-- 11-13. Front & rear metallic bumpers + radiator grille
	makePart({
		Name = "FrontBumper",
		Size = Vector3.new(W + 0.1, 0.46, 0.52),
		Color = spec.BumperColor,
		Material = Enum.Material.Metal,
		Reflectance = 0.22,
		CFrame = spawnCFrame * CFrame.new(0, underbodyY + 0.34, -(L * 0.5 + 0.02)),
	}, model, chassis)

	makePart({
		Name = "RearBumper",
		Size = Vector3.new(W + 0.1, 0.46, 0.52),
		Color = spec.BumperColor,
		Material = Enum.Material.Metal,
		Reflectance = 0.22,
		CFrame = spawnCFrame * CFrame.new(0, underbodyY + 0.34, L * 0.5 + 0.02),
	}, model, chassis)

	makePart({
		Name = "RadiatorGrille",
		Size = Vector3.new(W * 0.46, 0.48, 0.16),
		Color = Color3.fromRGB(24, 28, 34),
		Material = Enum.Material.Metal,
		CFrame = spawnCFrame * CFrame.new(0, bodyY + 0.06, -(L * 0.5 - 0.18)),
	}, model, chassis)

	-- 14-17. 2 glowing warm-white Neon headlights + 2 glowing crimson Neon taillights
	for _, side in ipairs({ -1, 1 }) do
		local hl = makePart({
			Name = if side == -1 then "Headlight_L" else "Headlight_R",
			Size = Vector3.new(1.15, 0.4, 0.18),
			Color = Color3.fromRGB(255, 248, 220),
			Material = Enum.Material.Neon,
			CFrame = spawnCFrame * CFrame.new(side * (W * 0.34), bodyY + 0.14, -(L * 0.5 - 0.18)),
		}, model, chassis)

		if side == -1 then
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Color = Color3.fromRGB(255, 248, 220)
			spot.Brightness = 2.2
			spot.Range = 46
			spot.Angle = 55
			spot.Parent = hl
		end

		makePart({
			Name = if side == -1 then "Taillight_L" else "Taillight_R",
			Size = Vector3.new(1.25, 0.36, 0.18),
			Color = Color3.fromRGB(220, 38, 38),
			Material = Enum.Material.Neon,
			CFrame = spawnCFrame * CFrame.new(side * (W * 0.34), bodyY + 0.14, L * 0.5 - 0.18),
		}, model, chassis)
	end

	-- 18-25. 4 dark rubber Cylinder tires with metallic silver hubcaps
	local wheelZ = L * 0.31
	local wheelX = W * 0.5 + 0.08
	local wheelOffsets = {
		Vector3.new(-wheelX, wheelCenterY, -wheelZ),
		Vector3.new(wheelX, wheelCenterY, -wheelZ),
		Vector3.new(-wheelX, wheelCenterY, wheelZ),
		Vector3.new(wheelX, wheelCenterY, wheelZ),
	}
	for idx, offset in ipairs(wheelOffsets) do
		local wheelCF = spawnCFrame * CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(90))
		makePart({
			Name = "Tire_" .. tostring(idx),
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.88, wheelD, wheelD),
			Color = Color3.fromRGB(22, 24, 28),
			Material = Enum.Material.Rubber,
			CFrame = wheelCF,
		}, model, chassis)

		makePart({
			Name = "Hubcap_" .. tostring(idx),
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.94, wheelD * 0.54, wheelD * 0.54),
			Color = Color3.fromRGB(210, 218, 228),
			Material = Enum.Material.Metal,
			Reflectance = 0.25,
			CFrame = wheelCF,
		}, model, chassis)
	end

	-- ========================================================================
	-- Model-Specific Signature Details
	-- ========================================================================

	-- GetawayCar: Rear racing spoiler, dual exhausts, subtle neon underglow
	if spec.HasSpoiler then
		local spoilerY = bodyTop + 0.98
		local spoilerZ = L * 0.5 - 0.65
		makePart({
			Name = "SpoilerWing",
			Size = Vector3.new(W + 0.25, 0.2, 1.05),
			Color = spec.AccentColor,
			Material = Enum.Material.SmoothPlastic,
			CFrame = spawnCFrame * CFrame.new(0, spoilerY, spoilerZ) * CFrame.Angles(math.rad(-10), 0, 0),
		}, model, chassis)

		for _, side in ipairs({ -1, 1 }) do
			makePart({
				Name = if side == -1 then "SpoilerStrut_L" else "SpoilerStrut_R",
				Size = Vector3.new(0.22, 0.92, 0.45),
				Color = spec.AccentColor,
				Material = Enum.Material.Metal,
				CFrame = spawnCFrame * CFrame.new(side * (W * 0.34), bodyTop + 0.48, spoilerZ),
			}, model, chassis)
		end
	end

	if spec.HasDualExhaust then
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				Name = if side == -1 then "Exhaust_L" else "Exhaust_R",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.75, 0.34, 0.34),
				Color = Color3.fromRGB(190, 198, 210),
				Material = Enum.Material.Metal,
				Reflectance = 0.3,
				CFrame = spawnCFrame
					* CFrame.new(side * (W * 0.26), underbodyY + 0.14, L * 0.5 + 0.18)
					* CFrame.Angles(0, math.rad(90), 0),
			}, model, chassis)
		end
	end

	if spec.HasUnderglow then
		local glow = makePart({
			Name = "NeonUnderglow",
			Size = Vector3.new(W - 1.2, 0.12, L - 2.2),
			Color = Color3.fromRGB(239, 68, 68),
			Material = Enum.Material.Neon,
			Transparency = 0.15,
			CFrame = spawnCFrame * CFrame.new(0, underbodyY - 0.14, 0),
		}, model, chassis)
		local pLight = Instance.new("PointLight")
		pLight.Color = Color3.fromRGB(239, 68, 68)
		pLight.Brightness = 1.25
		pLight.Range = 13
		pLight.Parent = glow
	end

	-- PoliceCruiser: Front pushbar & Roof Red/Blue Neon lightbar with flashing PointLight
	local redLight: Part? = nil
	local blueLight: Part? = nil
	local sirenGlow: PointLight? = nil
	if spec.IsPolice then
		-- Heavy-duty front pushbar
		makePart({
			Name = "PushbarCross",
			Size = Vector3.new(W * 0.56, 0.22, 0.24),
			Color = Color3.fromRGB(26, 30, 38),
			Material = Enum.Material.Metal,
			CFrame = spawnCFrame * CFrame.new(0, bodyY + 0.12, -(L * 0.5 + 0.38)),
		}, model, chassis)
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				Name = if side == -1 then "PushbarPost_L" else "PushbarPost_R",
				Size = Vector3.new(0.22, 1.05, 0.36),
				Color = Color3.fromRGB(26, 30, 38),
				Material = Enum.Material.Metal,
				CFrame = spawnCFrame * CFrame.new(side * (W * 0.24), bodyY - 0.04, -(L * 0.5 + 0.28)),
			}, model, chassis)
		end

		-- Roof Lightbar
		local barY = bodyTop + cabinH + 0.42
		makePart({
			Name = "LightbarBase",
			Size = Vector3.new(3.8, 0.2, 0.85),
			Color = Color3.fromRGB(20, 22, 28),
			Material = Enum.Material.Metal,
			CFrame = spawnCFrame * CFrame.new(0, barY - 0.12, cabinZ - 0.15),
		}, model, chassis)

		redLight = makePart({
			Name = "SirenRed",
			Size = Vector3.new(1.55, 0.36, 0.78),
			Color = Color3.fromRGB(150, 20, 20),
			Material = Enum.Material.SmoothPlastic,
			CFrame = spawnCFrame * CFrame.new(-1.02, barY + 0.08, cabinZ - 0.15),
		}, model, chassis)

		blueLight = makePart({
			Name = "SirenBlue",
			Size = Vector3.new(1.55, 0.36, 0.78),
			Color = Color3.fromRGB(20, 60, 150),
			Material = Enum.Material.SmoothPlastic,
			CFrame = spawnCFrame * CFrame.new(1.02, barY + 0.08, cabinZ - 0.15),
		}, model, chassis)

		local glow = Instance.new("PointLight")
		glow.Name = "SirenGlow"
		glow.Brightness = 0
		glow.Range = 30
		glow.Color = Color3.fromRGB(239, 68, 68)
		glow.Parent = redLight
		sirenGlow = glow
	end

	model.Parent = vehiclesFolder

	-- Keep server network ownership so server-driven arcade physics stays glitch-free
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)

	local record: VehicleRecord = {
		model = model,
		chassis = chassis,
		seat = seat,
		spec = spec,
		vehicleId = vehicleId,
		ownerUserId = ownerUserId,
		currentSpeed = 0,
		sirenOn = false,
		redLight = redLight,
		blueLight = blueLight,
		sirenGlow = sirenGlow,
	}
	activeVehicles[model] = record

	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			activeVehicles[model] = nil
			if ownerUserId and playerVehicles[ownerUserId] == model then
				playerVehicles[ownerUserId] = nil
			end
		end
	end)

	return model, record
end

local function destroyPlayerVehicle(userId: number)
	local existing = playerVehicles[userId]
	if existing then
		activeVehicles[existing] = nil
		if existing.Parent then
			existing:Destroy()
		end
		playerVehicles[userId] = nil
	end
end

local function spawnVehicleForPlayer(player: Player, vehicleId: string, overrideCFrame: CFrame?)
	local spec = VEHICLE_SPECS[vehicleId]
	if not spec then
		PlayerStore.Notify(player, "Vehicle Error", "Unknown vehicle type.", "error")
		return
	end

	local profile = PlayerStore.GetProfile(player)
	if vehicleId == "GetawayCar" and not profile.OwnedItems.GetawayCar then
		PlayerStore.Notify(
			player,
			"Locked Vehicle",
			"Buy the Turbo Getaway Coupe at the Black Market first!",
			"warning"
		)
		return
	elseif vehicleId == "PoliceCruiser" and profile.Role ~= GameConfig.Roles.Police then
		PlayerStore.Notify(
			player,
			"LBPD Only",
			"Switch to the Police role to spawn a Police Cruiser!",
			"warning"
		)
		return
	end

	local spawnCF = overrideCFrame
	if not spawnCF then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
			if look.Magnitude < 0.01 then
				look = Vector3.new(0, 0, -1)
			else
				look = look.Unit
			end
			local pos = hrp.Position + look * 12 + Vector3.new(0, 3.0, 0)
			spawnCF = CFrame.lookAt(pos, pos + look)
		else
			spawnCF = CFrame.new(0, 6, 0)
		end
	end

	destroyPlayerVehicle(player.UserId)

	local model = buildVehicle(vehicleId, spawnCF :: CFrame, player.UserId)
	if model then
		playerVehicles[player.UserId] = model
		PlayerStore.Notify(player, "Vehicle Spawned", spec.DisplayName .. " is ready!", "success")
	end
end

-- ============================================================================
-- Heartbeat Arcade Driving Physics & Police Siren Flasher
-- ============================================================================

local sirenTimer = 0
local sirenPhase = false

RunService.Heartbeat:Connect(function(dt: number)
	sirenTimer += dt
	if sirenTimer >= 0.22 then
		sirenTimer = 0
		sirenPhase = not sirenPhase
	end

	for model, rec in pairs(activeVehicles) do
		local chassis = rec.chassis
		local seat = rec.seat
		if not model.Parent or not chassis.Parent or not seat.Parent then
			activeVehicles[model] = nil
			continue
		end

		local spec = rec.spec
		local cf = chassis.CFrame
		local forward = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if forward.Magnitude > 0.001 then
			forward = forward.Unit
		else
			forward = Vector3.new(0, 0, -1)
		end

		local vel = chassis.AssemblyLinearVelocity
		local horizVel = Vector3.new(vel.X, 0, vel.Z)
		local forwardSpeed = horizVel:Dot(forward)

		if seat.Occupant then
			local throttle = seat.ThrottleFloat
			local steer = seat.SteerFloat

			if throttle > 0.05 then
				local target = throttle * spec.MaxSpeed
				if forwardSpeed < target then
					forwardSpeed = math.min(target, forwardSpeed + spec.Acceleration * dt)
				else
					forwardSpeed = math.max(target, forwardSpeed - spec.BrakeRate * 0.5 * dt)
				end
			elseif throttle < -0.05 then
				local target = throttle * spec.ReverseSpeed
				if forwardSpeed > 0 then
					forwardSpeed = math.max(0, forwardSpeed - spec.BrakeRate * dt)
				else
					forwardSpeed = math.max(target, forwardSpeed - spec.Acceleration * 0.7 * dt)
				end
			else
				-- Natural coasting drag
				local drag = 26 * dt
				if math.abs(forwardSpeed) <= drag then
					forwardSpeed = 0
				elseif forwardSpeed > 0 then
					forwardSpeed -= drag
				else
					forwardSpeed += drag
				end
			end

			-- Apply crisp forward velocity while preserving gravity (vel.Y)
			local newHoriz = forward * forwardSpeed
			chassis.AssemblyLinearVelocity = Vector3.new(newHoriz.X, vel.Y, newHoriz.Z)

			-- Smooth arcade steering proportional to movement speed
			local speedRatio = math.clamp(math.abs(forwardSpeed) / 14, 0, 1)
			local steerDir = if forwardSpeed >= -0.5 then 1 else -1
			local yawSpeed = -steer * spec.TurnRate * speedRatio * steerDir
			chassis.AssemblyAngularVelocity = Vector3.new(0, yawSpeed, 0)
		else
			-- Gently brake unoccupied vehicles so parked cars stay put
			local damp = math.max(0, 1 - 6 * dt)
			chassis.AssemblyLinearVelocity = Vector3.new(vel.X * damp, vel.Y, vel.Z * damp)
			chassis.AssemblyAngularVelocity = Vector3.zero
		end

		-- Police Siren Lightbar Flashing
		if spec.IsPolice and rec.redLight and rec.blueLight and rec.sirenGlow then
			if rec.sirenOn then
				if sirenPhase then
					rec.redLight.Material = Enum.Material.Neon
					rec.redLight.Color = Color3.fromRGB(255, 40, 40)
					rec.blueLight.Material = Enum.Material.SmoothPlastic
					rec.blueLight.Color = Color3.fromRGB(20, 40, 100)
					rec.sirenGlow.Color = Color3.fromRGB(255, 40, 40)
					rec.sirenGlow.Brightness = 3.4
				else
					rec.redLight.Material = Enum.Material.SmoothPlastic
					rec.redLight.Color = Color3.fromRGB(100, 20, 20)
					rec.blueLight.Material = Enum.Material.Neon
					rec.blueLight.Color = Color3.fromRGB(59, 130, 246)
					rec.sirenGlow.Color = Color3.fromRGB(59, 130, 246)
					rec.sirenGlow.Brightness = 3.4
				end
			else
				rec.redLight.Material = Enum.Material.SmoothPlastic
				rec.redLight.Color = Color3.fromRGB(140, 25, 25)
				rec.blueLight.Material = Enum.Material.SmoothPlastic
				rec.blueLight.Color = Color3.fromRGB(25, 55, 140)
				rec.sirenGlow.Brightness = 0
			end
		end
	end
end)

-- ============================================================================
-- RemoteEvent Handlers & Player Cleanup
-- ============================================================================

local Remotes = PlayerStore.Remotes

Remotes[GameConfig.Remotes.SpawnVehicle].OnServerEvent:Connect(function(player: Player, vehicleId: any)
	if type(vehicleId) ~= "string" then
		return
	end
	spawnVehicleForPlayer(player, vehicleId, nil)
end)

Remotes[GameConfig.Remotes.ToggleSiren].OnServerEvent:Connect(function(player: Player)
	local targetRec: VehicleRecord? = nil
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		local seatModel = hum.SeatPart:FindFirstAncestorOfClass("Model")
		if seatModel and activeVehicles[seatModel] and activeVehicles[seatModel].spec.IsPolice then
			targetRec = activeVehicles[seatModel]
		end
	end

	if not targetRec then
		local ownedModel = playerVehicles[player.UserId]
		if ownedModel and activeVehicles[ownedModel] and activeVehicles[ownedModel].spec.IsPolice then
			targetRec = activeVehicles[ownedModel]
		end
	end

	if not targetRec then
		return
	end

	targetRec.sirenOn = not targetRec.sirenOn
	targetRec.model:SetAttribute("SirenOn", targetRec.sirenOn)
	PlayerStore.Notify(
		player,
		"LBPD Siren",
		if targetRec.sirenOn then "Siren & Lights ON" else "Siren & Lights OFF",
		"info"
	)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	destroyPlayerVehicle(player.UserId)
end)

-- ============================================================================
-- World Vehicle Pads & Starter Parked Vehicles
-- ============================================================================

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

local function getOrCreatePrompt(target: Instance?, actionText: string, objectText: string): ProximityPrompt?
	if not target then
		return nil
	end
	local existing = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	if existing then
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
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = hostPart
	return prompt
end

task.spawn(function()
	local interactables = Workspace:WaitForChild("Interactables", 15)

	local motelPad = if interactables then interactables:WaitForChild("MotelVehiclePad", 10) else nil
	local policePad = if interactables then interactables:WaitForChild("PoliceVehiclePad", 10) else nil

	if motelPad then
		local prompt = getOrCreatePrompt(motelPad, "Spawn Vehicle", "Lenny's Motel Garage")
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				local profile = PlayerStore.GetProfile(player)
				local padCF = getInstanceCFrame(motelPad)
				local spawnCF = if padCF then (padCF + Vector3.new(0, 3.0, 0)) else nil
				local chosenId = if profile.OwnedItems.GetawayCar then "GetawayCar" else "RentalCar"
				spawnVehicleForPlayer(player, chosenId, spawnCF)
			end)
		end

		-- Pre-spawn 1 parked RentalCar near MotelVehiclePad
		local padCF = getInstanceCFrame(motelPad)
		if padCF then
			buildVehicle("RentalCar", padCF * CFrame.new(10, 3.0, 0), nil)
		end
	else
		buildVehicle("RentalCar", CFrame.new(-30, 5, 30), nil)
	end

	if policePad then
		local prompt = getOrCreatePrompt(policePad, "Spawn Police Cruiser", "LBPD Motor Pool")
		if prompt then
			prompt.Triggered:Connect(function(player: Player)
				local padCF = getInstanceCFrame(policePad)
				local spawnCF = if padCF then (padCF + Vector3.new(0, 3.0, 0)) else nil
				spawnVehicleForPlayer(player, "PoliceCruiser", spawnCF)
			end)
		end

		-- Pre-spawn 1 parked PoliceCruiser near PoliceVehiclePad
		local padCF = getInstanceCFrame(policePad)
		if padCF then
			buildVehicle("PoliceCruiser", padCF * CFrame.new(10, 3.0, 0), nil)
		end
	else
		buildVehicle("PoliceCruiser", CFrame.new(60, 5, -30), nil)
	end
end)
