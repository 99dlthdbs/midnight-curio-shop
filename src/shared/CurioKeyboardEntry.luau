local KeyboardEntry = {}

-- The owner is the exact object entered or reached by a navigation event.
function KeyboardEntry.new(env)
	local owner, held, suspended = nil, false, nil
	local controller = {}
	function controller:relinquish()
		owner, suspended = nil, nil
	end
	function controller:cancel()
		local selected = env.getSelected()
		if owner and selected == owner then env.setSelected(nil) end
		owner, suspended = nil, nil
	end
	function controller:selectionChanged()
		local selected = env.getSelected()
		if owner and (selected == nil or not env.isOwn(selected)) then owner = nil end
		if suspended and selected ~= nil then suspended = nil end
	end
	function controller:selectionGained(node, navigated)
		if suspended then suspended = nil end
		if owner and node ~= owner then
			if navigated and env.getSelected() == node and env.isOwn(node) then owner = node else owner = nil end
		end
	end
	function controller:transfer(from, target)
		if owner == from and env.getSelected() == from and env.isOwn(target) and env.canSelect(target) then owner = target end
	end
	function controller:suspend(node)
		if owner ~= node or env.getSelected() ~= node then return nil end
		owner = nil
		suspended = {}
		return suspended
	end
	function controller:resume(token, target)
		if not token or token ~= suspended then return end
		suspended = nil
		if env.getSelected() == nil and env.canInteract() and env.canRestore() and env.isOwn(target) and env.canSelect(target) then owner = target end
	end
	function controller:begin(processed)
		if held then return end
		held = true
		if processed or not env.canInteract() then return end
		suspended = nil
		local selected = env.getSelected()
		if owner and selected == owner then
			self:cancel()
			return
		end
		if not env.canEnter() then return end
		owner = nil
		if selected ~= nil then return end
		local target = env.getTarget()
		if not target or not env.canSelect(target) then return end
		owner = target
		env.setSelected(target)
		if env.getSelected() ~= target then owner = nil end
	end
	function controller:release() held = false end
	function controller:windowLost()
		self:cancel()
		held = false
	end
	return controller
end

return KeyboardEntry
