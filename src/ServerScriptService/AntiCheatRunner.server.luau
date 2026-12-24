--!strict
-- AntiCheatRunner.server.luau (Script in ServerScriptService)
-- Lightweight 0.5s movement, fly/hover, and WalkSpeed/JumpPower tamper monitor.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local AntiCheat = require(ServerScriptService:WaitForChild("AntiCheat"))

local SAMPLE_INTERVAL = 0.5
local MAX_FOOT_SPEED = 40 -- studs/s (generous lag margin over 24 sprint)
local MAX_VEHICLE_SPEED = 135 -- studs/s
local MAX_AIRBORNE_SECONDS = 4.5
local MAX_WALKSPEED = 32
local MAX_JUMPPOWER = 75
local SAFE_WALKSPEED = 16
local SAFE_JUMPPOWER = 50

type MovementState = {
	lastValidCFrame: CFrame?,
	lastGroundedCFrame: CFrame?,
	airborneTime: number,
	lastSampleTime: number,
}

local movementStates: { [number]: MovementState } = {}

local function resetMovementState(player: Player)
	movementStates[player.UserId] = {
		lastValidCFrame = nil,
		lastGroundedCFrame = nil,
		airborneTime = 0,
		lastSampleTime = os.clock(),
	}
end

local function onPlayerAdded(player: Player)
	resetMovementState(player)

	player.CharacterAdded:Connect(function()
		AntiCheat.GrantTeleport(player, 3.0)
		resetMovementState(player)
	end)

	if player.Character then
		AntiCheat.GrantTeleport(player, 3.0)
	end
end

local function onPlayerRemoving(player: Player)
	movementStates[player.UserId] = nil
	AntiCheat.CleanupPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

local accumulator = 0

RunService.Heartbeat:Connect(function(stepDt: number)
	accumulator += stepDt
	if accumulator < SAMPLE_INTERVAL then
		return
	end
	accumulator = 0

	local now = os.clock()

	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if not char then
			continue
		end

		local hum = char:FindFirstChildOfClass("Humanoid")
		local hrpInst = char:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not hrpInst or not hrpInst:IsA("BasePart") then
			continue
		end
		local hrp: BasePart = hrpInst

		-- 1. WalkSpeed / JumpPower Tamper Guard
		if hum.WalkSpeed > MAX_WALKSPEED then
			hum.WalkSpeed = SAFE_WALKSPEED
		end
		if hum.JumpPower > MAX_JUMPPOWER then
			hum.JumpPower = SAFE_JUMPPOWER
		end

		local state = movementStates[player.UserId]
		if not state then
			resetMovementState(player)
			state = movementStates[player.UserId]
		end

		local dt = math.max(now - state.lastSampleTime, 0.1)
		state.lastSampleTime = now

		local currentCF = hrp.CFrame
		local isSeated = hum.SeatPart ~= nil
		local humState = hum:GetState()

		-- If in server-granted teleport window or first sample, accept current position
		if AntiCheat.IsTeleportExempt(player) or state.lastValidCFrame == nil then
			state.lastValidCFrame = currentCF
			state.airborneTime = 0
			if not isSeated and hum.FloorMaterial ~= Enum.Material.Air then
				state.lastGroundedCFrame = currentCF
			end
			continue
		end

		-- 2. Speedhack / Teleport Guard (horizontal distance over sample window)
		local prevCF = state.lastValidCFrame :: CFrame
		local delta = currentCF.Position - prevCF.Position
		local horizDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
		local horizSpeed = horizDist / dt
		local maxAllowedSpeed = if isSeated then MAX_VEHICLE_SPEED else MAX_FOOT_SPEED

		if horizSpeed > maxAllowedSpeed then
			if isSeated then
				hum.Sit = false
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(prevCF)
			AntiCheat.Flag(player, "Speed/Teleport", 2)
			continue
		else
			state.lastValidCFrame = currentCF
		end

		-- 3. Fly / Air-Hover Guard
		local isSwimmingOrClimbing = humState == Enum.HumanoidStateType.Swimming
			or humState == Enum.HumanoidStateType.Climbing

		if
			hum.FloorMaterial == Enum.Material.Air
			and not isSeated
			and not isSwimmingOrClimbing
			and hrp.AssemblyLinearVelocity.Y >= -2
		then
			state.airborneTime += dt
			if state.airborneTime > MAX_AIRBORNE_SECONDS then
				state.airborneTime = 0
				if state.lastGroundedCFrame then
					hrp.AssemblyLinearVelocity = Vector3.zero
					char:PivotTo(state.lastGroundedCFrame)
					state.lastValidCFrame = state.lastGroundedCFrame
				end
				AntiCheat.Flag(player, "Fly/Hover", 2)
			end
		else
			state.airborneTime = 0
			if hum.FloorMaterial ~= Enum.Material.Air and not isSeated then
				state.lastGroundedCFrame = currentCF
			end
		end
	end
end)
