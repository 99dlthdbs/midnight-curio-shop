local Arrival = {}

function Arrival.new(env)
	local active, disposed, generation, visualGeneration = false, false, 0, 0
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
	local function clearVisual()
		visualGeneration += 1
		disconnectAll()
		if tween then pcall(function() tween:Cancel() end) tween = nil end
		if driver then pcall(function() driver:Destroy() end) driver = nil end
		if clone then pcall(function() clone:Destroy() end) clone = nil end
		for part in pairs(originals) do restore(part) end
	end
	function controller:isActive() return active end
	function controller:finish(notify)
		generation += 1
		local wasActive = active
		active = false
		clearVisual()
		if wasActive and notify ~= false and not disposed then env.changed() end
	end
	function controller:destroy()
		disposed = true
		self:finish(false)
	end
	function controller:start()
		self:finish(false)
		if disposed then return false end
		active = true
		local thisGeneration = generation
		local attempts, retryPending, playing, preparationExpired = 0, false, false, false
		local attempt
		local function retry()
			if not active or generation ~= thisGeneration or retryPending then return end
			playing = false
			clearVisual()
			if preparationExpired or attempts >= 8 then controller:finish() return end
			retryPending = true
			env.task.delay(0.5, function()
				retryPending = false
				if active and generation == thisGeneration then attempt() end
			end)
		end
		attempt = function()
			if not active or generation ~= thisGeneration then return end
			attempts += 1
			local original = env.workspace:FindFirstChild("Customer")
			local body = original and original:FindFirstChild("Body")
			local head = original and original:FindFirstChild("Head")
			local hair = original and original:FindFirstChild("Hair")
			if not original or not original:IsA("Model") or not body or not body:IsA("BasePart")
				or not head or not head:IsA("BasePart") or not hair or not hair:IsA("BasePart") then
				retry()
				return
			end
			local thisVisual = visualGeneration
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
					if active and generation == thisGeneration and visualGeneration == thisVisual
						and not original:IsDescendantOf(env.workspace) then retry() end
				end))
				driver = env.Instance.new("CFrameValue")
				driver.Value = clone:GetPivot()
				table.insert(connections, driver.Changed:Connect(function(value)
					if active and generation == thisGeneration and visualGeneration == thisVisual then
						local moved = pcall(function() clone:PivotTo(value) end)
						if not moved then retry() end
					end
				end))
				tween = env.TweenService:Create(driver, env.TweenInfo.new(1.6), {Value = target})
				table.insert(connections, tween.Completed:Connect(function()
					if generation == thisGeneration and visualGeneration == thisVisual then controller:finish() end
				end))
				playing = true
				tween:Play()
				env.task.delay(4, function()
					if active and generation == thisGeneration and visualGeneration == thisVisual then controller:finish() end
				end)
			end)
			if not ok then retry() end
		end
		env.task.delay(4, function()
			if generation ~= thisGeneration then return end
			preparationExpired = true
			if not playing then controller:finish() end
		end)
		attempt()
		return active
	end
	return controller
end

return Arrival
