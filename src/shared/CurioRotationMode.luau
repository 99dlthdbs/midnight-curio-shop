local RotationMode = {}

function RotationMode.new(env)
    local focused, active = false, false
    local controller = {}
    function controller:isActive() return active end
    function controller:exit()
        if not active then return end
        active = false
        env.unbindMovement()
        env.changed(false)
    end
    function controller:blur()
        self:exit()
        if focused then env.unbindEntry() end
        focused = false
    end
    function controller:focus()
        if focused then return end
        focused = true
        env.bindEntry(function(began)
            if not env.eligible() then self:exit() return false end
            if began then
                if active then self:exit() else
                    active = true
                    env.bindMovement(function(beganMove, direction)
                        if not active or not env.eligible() then self:exit() return false end
                        if beganMove then env.rotate(direction) end
                        return true
                    end, function(beganExit)
                        if not active or not env.eligible() then self:exit() return false end
                        if beganExit then self:exit() end
                        return true
                    end)
                    env.changed(true)
                end
            end
            return true
        end)
    end
    return controller
end

return RotationMode
