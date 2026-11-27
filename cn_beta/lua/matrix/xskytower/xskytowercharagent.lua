
---@class XSkyTowerCharAgent : XLuaBehaviorAgent 通天塔员工行为代理
---@field Role XSkyTowerChar
local XSkyTowerCharAgent = XLuaBehaviorManager.RegisterAgent(XLuaBehaviorAgent, "SkyTowerChar")

---退场节点可能在本次行为树更新中回收模型，后续节点不能再访问旧绑定。
function XSkyTowerCharAgent:IsRoleExist()
    local role = self.Role
    return role ~= nil and role._Agent == self.Agent and not role:IsReleased() and role:Exist()
end

function XSkyTowerCharAgent:OnAwake()
end

function XSkyTowerCharAgent:SetRole(role)
    self.Role = role
end

function XSkyTowerCharAgent:DoAction(actionId, needFadeCross, crossDuration)
    if self:IsRoleExist() then
        self.Role:DoAction(actionId, needFadeCross, crossDuration)
    end
end

function XSkyTowerCharAgent:DoActionIndex(index, needFadeCross, crossDuration)
    if self:IsRoleExist() then
        self.Role:DoActionIndex(index, needFadeCross, crossDuration)
    end
end

function XSkyTowerCharAgent:DoRandomBubble()
    if self:IsRoleExist() then
        self.Role:DoRandomBubble()
    end
end

function XSkyTowerCharAgent:DoBubbleIndex(index)
    if self:IsRoleExist() then
        self.Role:DoBubble(index)
    end
end

function XSkyTowerCharAgent:DoHideBubble()
    if self:IsRoleExist() then
        self.Role:DoHideBubble()
    end
end

function XSkyTowerCharAgent:DoLoadEffect(effectId, x, y, z)
    if self:IsRoleExist() then
        self.Role:DoLoadEffect(effectId, x, y, z)
    end
end

function XSkyTowerCharAgent:DoHideEffect()
    if self:IsRoleExist() then
        self.Role:DoHideEffect()
    end
end

function XSkyTowerCharAgent:DoDestroyEffect()
    if self:IsRoleExist() then
        self.Role:DoDestroyEffect()
    end
end

function XSkyTowerCharAgent:GetActionId(index)
    if self:IsRoleExist() then
        return self.Role:GetActionId(index)
    end
    return ""
end

function XSkyTowerCharAgent:GetActionDuration(index)
    if self:IsRoleExist() then
        return self.Role:GetActionDuration(index)
    end
    return 0
end

function XSkyTowerCharAgent:DelayRelease()
    -- 保留行为节点入口名，实际退场立即回池，不再启动延迟释放定时器。
    if self:IsRoleExist() then
        self.Role:Dispose()
    end
end

function XSkyTowerCharAgent:DoIsWorking()
    if self:IsRoleExist() then
        return self.Role:DoIsWorking()
    end
    return false
end

function XSkyTowerCharAgent:CheckPlayRepeat(index, isRequireRepeat)
    if self:IsRoleExist() then
        return self.Role:CheckPlayRepeat(index, isRequireRepeat)
    end
    return false
end

function XSkyTowerCharAgent:DoCheckInt(intValue)
    if self:IsRoleExist() then
        return self.Role:DoCheckInt(intValue)
    end
    return false
end

function XSkyTowerCharAgent:DoIsExist()
    if self:IsRoleExist() then
        return not self.Role:IsHide()
    end
    return false
end

function XSkyTowerCharAgent:DoRandomPath()
    if self:IsRoleExist() then
        self.Role:DoFindRandomPoint()
    end
end

function XSkyTowerCharAgent:IsShowDelayBubble()
    if self:IsRoleExist() then
        return self.Role:IsShowDelayBubble()
    end
    return false
end

function XSkyTowerCharAgent:DoRandomBubbleDelay(delay)
    if self:IsRoleExist() then
        self.Role:DoRandomBubbleDelay(delay)
    end
end

function XSkyTowerCharAgent:DoLoadComplete()
    if self:IsRoleExist() then
        self.Role:DoLoadComplete()
    end
end

function XSkyTowerCharAgent:DoSetRedPoint()
    if self:IsRoleExist() then
        self.Role:DoSetRedPoint()
    end
end

function XSkyTowerCharAgent:DoSetGreenPoint()
    if self:IsRoleExist() then
        self.Role:DoSetGreenPoint()
    end
end

function XSkyTowerCharAgent:DoSetStartPoint()
    if self:IsRoleExist() then
        self.Role:DoSetStartPoint()
    end
end

function XSkyTowerCharAgent:DoStopMove()
    if self:IsRoleExist() then
        self.Role:DoStopMove()
    end
end

function XSkyTowerCharAgent:DoIsWorkWithBuff()
    if self:IsRoleExist() then
        return self.Role:IsWorkWithBuff()
    end
    return false
end
