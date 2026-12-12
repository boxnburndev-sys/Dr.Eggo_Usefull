local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local showDistance = 220
local hideDistance = 260
local frameBudget = 0.0015

local Streamer = {}

local entries = {}
local cursor = 1
local storage = ReplicatedStorage:WaitForChild("StreamedOut")

local function add(object)
	local position
	if object:IsA("Model") then
		position = object:GetPivot().Position
	elseif object:IsA("BasePart") then
		position = object.Position
	else
		return
	end
	table.insert(entries, {
		Object = object,
		Position = position,
		Home = object.Parent,
		Visible = true,
	})
end

local function remove(object)
	for i, entry in ipairs(entries) do
		if entry.Object == object then
			entries[i] = entries[#entries]
			entries[#entries] = nil
			return
		end
	end
end

function Streamer.start(tag)
	tag = tag or "Streamed"
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, object in ipairs(CollectionService:GetTagged(tag)) do
		add(object)
	end

	RunService.Heartbeat:Connect(function()
		local count = #entries
		if count == 0 then
			return
		end

		local camPos = workspace.CurrentCamera.CFrame.Position
		local started = os.clock()
		local processed = 0

		while processed < count and os.clock() - started < frameBudget do
			if cursor > count then
				cursor = 1
			end
			local entry = entries[cursor]
			local distance = (entry.Position - camPos).Magnitude

			if entry.Visible and distance > hideDistance then
				entry.Visible = false
				entry.Object.Parent = storage
			elseif not entry.Visible and distance < showDistance then
				entry.Visible = true
				entry.Object.Parent = entry.Home
			end

			cursor += 1
			processed += 1
		end
	end)
end

return Streamer
