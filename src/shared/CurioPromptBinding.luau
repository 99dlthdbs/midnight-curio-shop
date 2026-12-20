local PromptBinding = {}

function PromptBinding.new(env)
	local customer, body, prompt
	local customerConnections, bodyConnections = {}, {}
	local promptConnection, queued, disposed = nil, false, false
	local controller = {}
	local function disconnect(connections)
		for _, connection in connections do connection:Disconnect() end
		table.clear(connections)
	end
	local function currentCustomer()
		local node = env.workspace:FindFirstChild("Customer")
		return node and node:IsA("Model") and node or nil
	end
	local function currentBody(node)
		local part = node and node:FindFirstChild("Body")
		return part and part:IsA("BasePart") and part or nil
	end
	local function currentPrompt(node)
		local item = node and node:FindFirstChild("InspectPrompt")
		return item and item:IsA("ProximityPrompt") and item or nil
	end
	local refresh
	local function schedule()
		if queued or disposed then return end
		queued = true
		env.task.defer(function()
			queued = false
			if not disposed then refresh() end
		end)
	end
	refresh = function()
		local nextCustomer = currentCustomer()
		if nextCustomer ~= customer then
			disconnect(customerConnections)
			customer = nextCustomer
			if customer then
				table.insert(customerConnections, customer.ChildAdded:Connect(schedule))
				table.insert(customerConnections, customer.ChildRemoved:Connect(schedule))
			end
		end
		local nextBody = currentBody(customer)
		if nextBody ~= body then
			disconnect(bodyConnections)
			body = nextBody
			if body then
				table.insert(bodyConnections, body.ChildAdded:Connect(schedule))
				table.insert(bodyConnections, body.ChildRemoved:Connect(schedule))
			end
		end
		local nextPrompt = currentPrompt(body)
		if nextPrompt ~= prompt then
			if promptConnection then promptConnection:Disconnect() promptConnection = nil end
			prompt = nextPrompt
			if prompt then
				local target = prompt
				promptConnection = target.Triggered:Connect(function()
					if not disposed and not queued and prompt == target and currentCustomer() == customer
						and currentBody(customer) == body and currentPrompt(body) == target then
						env.triggered()
					end
				end)
			end
			env.changed(prompt)
		end
	end
	local workspaceConnections = {
		env.workspace.ChildAdded:Connect(schedule),
		env.workspace.ChildRemoved:Connect(schedule),
	}
	function controller:destroy()
		if disposed then return end
		disposed = true
		disconnect(workspaceConnections)
		disconnect(customerConnections)
		disconnect(bodyConnections)
		if promptConnection then promptConnection:Disconnect() promptConnection = nil end
		prompt = nil
		env.changed(nil)
	end
	refresh()
	return controller
end

return PromptBinding
