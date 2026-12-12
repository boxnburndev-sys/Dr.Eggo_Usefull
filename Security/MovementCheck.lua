local Players = game:GetService("Players")

local MovementCheck = {}

local tracked = {}
local maxStrikes = 6
local leeway = 1.4

local function startTracking(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or player.Character ~= character then
		return
	end

	local old = tracked[player]
	tracked[player] = {
		Root = root,
		Humanoid = humanoid,
		LastPos = root.Position,
		LastCheck = tick(),
		Grace = tick() + 3,
		Strikes = old and old.Strikes or 0,
		LastStrike = old and old.LastStrike or 0,
	}
end

function MovementCheck:AllowTeleport(player, length)
	local data = tracked[player]
	if data then
		data.Grace = tick() + (length or 2)
	end
end

function MovementCheck:Strike(player, reason)
	local data = tracked[player]
	if not data then
		return
	end

	if tick() - data.LastStrike > 30 then
		data.Strikes = 0
	end
	data.Strikes = data.Strikes + 1
	data.LastStrike = tick()

	warn("[MovementCheck] " .. player.Name .. " (" .. player.UserId .. ") " .. reason .. " " .. data.Strikes .. "/" .. maxStrikes)
	if data.Strikes >= maxStrikes then
		player:Kick("Disconnected for unusual activity.")
	end
end

local function check(player, data)
	local root = data.Root
	local humanoid = data.Humanoid
	if not root.Parent or humanoid.Health <= 0 then
		return
	end

	local now = tick()
	local pos = root.Position
	local elapsed = now - data.LastCheck

	if now < data.Grace or humanoid.SeatPart or root.Anchored then
		data.LastPos = pos
		data.LastCheck = now
		return
	end

	local diff = pos - data.LastPos
	local flat = Vector3.new(diff.X, 0, diff.Z).Magnitude
	local allowed = humanoid.WalkSpeed * elapsed * leeway + 2

	if flat > allowed then
		MovementCheck:Strike(player, string.format("moved %.1f studs, allowed %.1f", flat, allowed))
	elseif diff.Y > 80 * elapsed + 2 then
		MovementCheck:Strike(player, string.format("rose %.1f studs in %.2fs", diff.Y, elapsed))
	else
		data.LastPos = pos
		data.LastCheck = now
		return
	end

	root.Velocity = Vector3.new(0, 0, 0)
	root.CFrame = CFrame.new(data.LastPos) * (root.CFrame - root.CFrame.Position)
	data.LastCheck = now
end

function MovementCheck:Start()
	local function onPlayer(player)
		player.CharacterAdded:Connect(function(character)
			startTracking(player, character)
		end)
		if player.Character then
			spawn(function()
				startTracking(player, player.Character)
			end)
		end
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in pairs(Players:GetPlayers()) do
		onPlayer(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		tracked[player] = nil
	end)

	spawn(function()
		while wait(0.5) do
			for player, data in pairs(tracked) do
				check(player, data)
			end
		end
	end)
end

return MovementCheck
