local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Net = require(Modules.Net)
local EffectPool = require(Modules.EffectPool)
local Streamer = require(Modules.Streamer)

Streamer.start()

local sparks = EffectPool.new(ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Spark"), 20)

Net.get("Impact").OnClientEvent:Connect(function(position)
	local spark = sparks:Get(CFrame.new(position))
	for _, emitter in spark:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			emitter:Emit(emitter:GetAttribute("Burst") or 12)
		end
	end
	sparks:Release(spark, 1.5)
end)
