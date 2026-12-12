local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")

local chunkSize = 800

local CrossServer = {}
local partial = {}

local function split(text)
	local chunks = {}
	local start = 1
	while start <= #text do
		local stop = math.min(start + chunkSize - 1, #text)
		while stop < #text and stop > start do
			local nextByte = string.byte(text, stop + 1)
			if nextByte < 0x80 or nextByte >= 0xC0 then
				break
			end
			stop -= 1
		end
		table.insert(chunks, string.sub(text, start, stop))
		start = stop + 1
	end
	return chunks
end

function CrossServer.publish(topic, payload)
	local chunks = split(HttpService:JSONEncode(payload))
	local id = string.sub(HttpService:GenerateGUID(false), 1, 8)
	for i, chunk in ipairs(chunks) do
		local message = id .. "|" .. i .. "|" .. #chunks .. "|" .. chunk
		local ok, err = pcall(MessagingService.PublishAsync, MessagingService, topic, message)
		if not ok then
			warn("[CrossServer] publish to " .. topic .. " failed (" .. i .. "/" .. #chunks .. "): " .. tostring(err))
			return false
		end
	end
	return true
end

function CrossServer.subscribe(topic, handler)
	local function deliver(raw)
		local ok, payload = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok then
			task.spawn(handler, payload)
		else
			warn("[CrossServer] bad payload on " .. topic)
		end
	end

	local ok, connection = pcall(MessagingService.SubscribeAsync, MessagingService, topic, function(message)
		local id, index, total, chunk = string.match(message.Data, "^(%x+)|(%d+)|(%d+)|(.*)$")
		if not id then
			return
		end
		index, total = tonumber(index), tonumber(total)
		if total == 1 then
			deliver(chunk)
			return
		end

		local key = topic .. id
		local entry = partial[key]
		if not entry then
			entry = { Parts = {}, Count = 0, Expires = os.clock() + 15 }
			partial[key] = entry
		end
		if not entry.Parts[index] then
			entry.Parts[index] = chunk
			entry.Count += 1
		end
		if entry.Count == total then
			partial[key] = nil
			deliver(table.concat(entry.Parts))
		end
	end)

	if not ok then
		warn("[CrossServer] couldn't subscribe to " .. topic .. ": " .. tostring(connection))
		return nil
	end
	return connection
end

task.spawn(function()
	while true do
		task.wait(10)
		local now = os.clock()
		for key, entry in pairs(partial) do
			if now > entry.Expires then
				partial[key] = nil
			end
		end
	end
end)

return CrossServer
