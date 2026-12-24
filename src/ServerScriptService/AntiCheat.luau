--!strict
-- AntiCheat.luau (ModuleScript in ServerScriptService)
-- Server-authoritative anti-cheat utilities for ROB RUN: Looty Bay v3:
-- finite-number validation, sliding-window rate limiting, teleport exemptions,
-- distance checks, and decaying strike tracking.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerStore = require(ServerScriptService:WaitForChild("PlayerStore"))

local AntiCheat = {}

local STRIKE_DECAY_INTERVAL = 45 -- 1 strike decays every 45 seconds
local WARN_STRIKE_THRESHOLD = 3
local KICK_STRIKE_THRESHOLD = 10
local WARN_NOTIFY_COOLDOWN = 3.0

type StrikeState = {
	strikes: number,
	lastDecay: number,
	lastWarnAt: number,
}

local strikeStates: { [number]: StrikeState } = {}
local rateLimitBuckets: { [number]: { [string]: { number } } } = {}
local teleportExemptUntil: { [number]: number } = {}

local function getStrikeState(player: Player): StrikeState
	local uid = player.UserId
	local state = strikeStates[uid]
	if not state then
		state = {
			strikes = 0,
			lastDecay = os.clock(),
			lastWarnAt = 0,
		}
		strikeStates[uid] = state
	end
	return state
end

local function applyStrikeDecay(state: StrikeState, now: number)
	if state.strikes <= 0 then
		state.strikes = 0
		state.lastDecay = now
		return
	end
	local elapsed = now - state.lastDecay
	if elapsed >= STRIKE_DECAY_INTERVAL then
		local decayed = math.floor(elapsed / STRIKE_DECAY_INTERVAL)
		state.strikes = math.max(0, state.strikes - decayed)
		if state.strikes == 0 then
			state.lastDecay = now
		else
			state.lastDecay += decayed * STRIKE_DECAY_INTERVAL
		end
	end
end

-- Returns true only if val is a finite number (not NaN, not +/-inf)
function AntiCheat.IsFiniteNumber(val: any): boolean
	return type(val) == "number" and val == val and math.abs(val) < math.huge
end

-- Sliding-window per-player rate limiter
function AntiCheat.CheckRateLimit(player: Player, actionKey: string, maxCalls: number, windowSec: number): boolean
	if player.Parent ~= Players then
		return false
	end

	local uid = player.UserId
	local playerBuckets = rateLimitBuckets[uid]
	if not playerBuckets then
		playerBuckets = {}
		rateLimitBuckets[uid] = playerBuckets
	end

	local timestamps = playerBuckets[actionKey]
	if not timestamps then
		timestamps = {}
		playerBuckets[actionKey] = timestamps
	end

	local now = os.clock()
	local cutoff = now - windowSec

	-- Prune expired timestamps
	local writeIdx = 1
	for readIdx = 1, #timestamps do
		if timestamps[readIdx] > cutoff then
			timestamps[writeIdx] = timestamps[readIdx]
			writeIdx += 1
		end
	end
	for i = writeIdx, #timestamps do
		timestamps[i] = nil
	end

	if #timestamps >= maxCalls then
		AntiCheat.Flag(player, "RateLimit:" .. actionKey, 1)
		return false
	end

	table.insert(timestamps, now)
	return true
end

-- Grants temporary immunity from speed/teleport checks during legitimate server teleports
function AntiCheat.GrantTeleport(player: Player, durationSec: number?)
	local dur = durationSec or 2.5
	local uid = player.UserId
	local untilTime = os.clock() + dur
	local existing = teleportExemptUntil[uid] or 0
	if untilTime > existing then
		teleportExemptUntil[uid] = untilTime
	end
end

-- Returns true if player is currently within a server-granted teleport window
function AntiCheat.IsTeleportExempt(player: Player): boolean
	local untilTime = teleportExemptUntil[player.UserId]
	return untilTime ~= nil and os.clock() < untilTime
end

-- Increments player's strike count (decays 1 strike per 45s). Warns at 3+, kicks at 10+.
function AntiCheat.Flag(player: Player, reason: string, weight: number?)
	if player.Parent ~= Players then
		return
	end

	local now = os.clock()
	local state = getStrikeState(player)
	applyStrikeDecay(state, now)

	local addWeight = if type(weight) == "number" and weight > 0 then weight else 1
	state.strikes += addWeight

	warn(string.format("[AntiCheat] Flagged %s (%d): %s (+%d -> %d strikes)", player.Name, player.UserId, reason, addWeight, state.strikes))

	if state.strikes >= KICK_STRIKE_THRESHOLD then
		player:Kick("ROB RUN Anti-Cheat: Repeated exploit detection (" .. reason .. ")")
		return
	end

	if state.strikes >= WARN_STRIKE_THRESHOLD and (now - state.lastWarnAt) >= WARN_NOTIFY_COOLDOWN then
		state.lastWarnAt = now
		PlayerStore.Notify(player, "ANTI-CHEAT", "Suspicious movement/activity detected!", "danger")
	end
end

-- Validates player's HumanoidRootPart is within maxDist studs of targetPos
function AntiCheat.CheckDistance(player: Player, targetPos: Vector3, maxDist: number): boolean
	local char = player.Character
	if not char then
		return false
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	return (hrp.Position - targetPos).Magnitude <= maxDist
end

-- Clears all per-player anti-cheat tracking state
function AntiCheat.CleanupPlayer(player: Player)
	local uid = player.UserId
	strikeStates[uid] = nil
	rateLimitBuckets[uid] = nil
	teleportExemptUntil[uid] = nil
end

return AntiCheat
