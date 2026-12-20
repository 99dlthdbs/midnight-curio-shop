local Arrival = {}

function Arrival.new(env)
	local active, disposed, generation = false, false, 0
	local clone, driver, tween
	local connections, originals = {}, {}
	local controller = {}
	local function disconnectAll()
		for _, connection in connections do pcall(function() connection:Disconnect() end) end
		table.clear(connections)
	end
	local function restore(part)
		local value = originals[part]
		if value == nil then return end
		originals[part] = nil
		pcall(function() part.LocalTransparencyModifier = value end)
	end
	local function hide(part)
		if part:IsA("BasePart") and originals[part] == nil then
			originals[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end
	function controller:isActive() return active end
	function controller:finish(notify)
		generation += 1
		local wasActive = active
		active = false
		disconnectAll()
		if tween then pcall(function() tween:Cancel() end) tween = nil end
		if driver then pcall(function() driver:Destroy() end) driver = nil end
		if clone then pcall(function() clone:Destroy() end) clone = nil end
		for part in pairs(originals) do restore(part) end
		if wasActive and notify ~= false and not disposed then env.changed() end
	end
	function controller:destroy()
		disposed = true
		self:finish(false)
	end
	function controller:start()
		self:finish(false)
		if disposed then return false end
		local original = env.workspace:FindFirstChild("Customer")
		if not original or not original:IsA("Model") then return false end
		active = true
		local thisGeneration = generation
		local ok = pcall(function()
			clone = assert(original:Clone())
			clone.Name = "PersonalArrivingCustomer"
			for _, node in clone:GetDescendants() do
				if node:IsA("BasePart") then
					node.Anchored = true
					node.CanCollide, node.CanTouch, node.CanQuery = false, false, false
					node.LocalTransparencyModifier = 0
				elseif not (node:IsA("Model") or node:IsA("Folder") or node:IsA("DataModelMesh") or node:IsA("Decal") or node:IsA("SurfaceAppearance")) then
					node:Destroy()
				end
			end
			local target = original:GetPivot()
			clone:PivotTo(target + env.Vector3.new(0, 0, 22))
			clone.Parent = env.workspace
			for _, node in original:GetDescendants() do hide(node) end
			table.insert(connections, original.DescendantAdded:Connect(hide))
			table.insert(connections, original.DescendantRemoving:Connect(function(node)
				env.task.defer(function() if not node:IsDescendantOf(original) then restore(node) end end)
			end))
			table.insert(connections, original.AncestryChanged:Connect(function()
				if not original:IsDescendantOf(env.workspace) then controller:finish() end
			end))
			driver = env.Instance.new("CFrameValue")
			driver.Value = clone:GetPivot()
			table.insert(connections, driver.Changed:Connect(function(value)
				if active and generation == thisGeneration then
					local moved = pcall(function() clone:PivotTo(value) end)
					if not moved then controller:finish() end
				end
			end))
			tween = env.TweenService:Create(driver, env.TweenInfo.new(1.6), {Value = target})
			table.insert(connections, tween.Completed:Connect(function() if generation == thisGeneration then controller:finish() end end))
			tween:Play()
			env.task.delay(4, function() if generation == thisGeneration then controller:finish() end end)
		end)
		if not ok then self:finish(false) return false end
		return active
	end
	return controller
end

return Arrival
