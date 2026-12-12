local EffectPool = {}
EffectPool.__index = EffectPool

local hiddenCFrame = CFrame.new(0, -10000, 0)

local function moveTo(effect, cf)
	if effect:IsA("Model") then
		effect:SetPrimaryPartCFrame(cf)
	else
		effect.CFrame = cf
	end
end

function EffectPool.new(template, amount)
	local self = setmetatable({}, EffectPool)
	self.Template = template
	self.Free = {}

	for i = 1, amount or 0 do
		table.insert(self.Free, self:_make())
	end
	return self
end

function EffectPool:_make()
	local effect = self.Template:Clone()
	moveTo(effect, hiddenCFrame)
	effect.Parent = workspace.CurrentCamera
	return effect
end

function EffectPool:Get(cf)
	local effect = table.remove(self.Free) or self:_make()
	moveTo(effect, cf)
	return effect
end

function EffectPool:Release(effect, waitTime)
	if waitTime then
		delay(waitTime, function()
			self:Release(effect)
		end)
		return
	end

	for _, v in pairs(effect:GetDescendants()) do
		if v:IsA("ParticleEmitter") then
			v:Clear()
		end
	end
	moveTo(effect, hiddenCFrame)
	table.insert(self.Free, effect)
end

return EffectPool
