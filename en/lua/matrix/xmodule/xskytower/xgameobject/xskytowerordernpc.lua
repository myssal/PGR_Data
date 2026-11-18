local XSkyTowerChar = require("XModule/XSkyTower/XGameObject/XSkyTowerChar")

---@class XSkyTowerOrderNpc : XSkyTowerChar
local XSkyTowerOrderNpc = XClass(XSkyTowerChar, "XSkyTowerOrderNpc")

function XSkyTowerOrderNpc:Init()

end

function XSkyTowerOrderNpc:SetGameObject(basePoint)
    self._BasePoint = basePoint
end

function XSkyTowerOrderNpc:Born(bornCb)
    XSkyTowerChar.Born(self, bornCb)
    if not self:IsReleased() then
        -- 订单角色出场时移除同 NpcId 的普通顾客，避免重复出现；不是回收自己。
        self:GetRoom():TryRemoveCustomer(self:GetNpcId())
    end
end

--跟角色Id绑定属性初始化
function XSkyTowerOrderNpc:InitData()
    local template = self._Model:GetOrderModelConfig(self._Id)
    self._AnimationList = template.Anim
end

function XSkyTowerOrderNpc:GetNpcId()
    local template = self._Model:GetOrderModelConfig(self._Id)
    return template and template.NpcId or 0
end

function XSkyTowerOrderNpc:GetObjName()
    return string.format("@OrderNpc-%s", self._Id)
end

function XSkyTowerOrderNpc:GetCharTypeDesc()
    return CS.XTextManager.GetLuaText("XSkyTowerOrderNpc.lua_61")
end

function XSkyTowerOrderNpc:OnClick()
end

function XSkyTowerOrderNpc:InitCharTransform()
    if XTool.UObjIsNil(self._BasePoint) then
        return
    end
    local positionX, positionY, positionZ = self._BasePoint:GetPosition()
    self._Transform:SetPosition(positionX, positionY, positionZ)
    -- 挂点与模型的父节点可能不同，按世界旋转对齐。
    local rotation = self._BasePoint.rotation
    self._Transform:SetRotation(rotation.x, rotation.y, rotation.z, rotation.w)
end

--加载进入时播放
function XSkyTowerOrderNpc:PlayBehaviour()
    -- 无模型期间订单仍会推进，重新获取模型时按最新状态恢复。
    local state = self._OwnControl:GetState(self._Id)
    self:ChangeState(state)
end

---订单角色始终使用订单出生挂点，不使用模型当前位置。
---@return UnityEngine.Transform|nil
function XSkyTowerOrderNpc:GetVisibilityTransform()
    return self._BasePoint
end

function XSkyTowerOrderNpc:GetOrderNpcBehaviourId(state)
    -- state 下标从0开始
    state = state + 1
    return self._OwnControl:GetPerformConfig(self._Id).OrderBehaviourIds[state]
end

function XSkyTowerOrderNpc:GetActionId(index)
    return self._AnimationList[index]
end

function XSkyTowerOrderNpc:ChangeState(state)
    if self:IsReleased() then
        return
    end
    self._State = state
    if not self:Exist() or self:IsHide() then
        if state == XMVCA.XSkyTower.PerformState.Finish then
            self:Dispose()
        end
        return
    end
    self:PlayBehaviorId(self:GetOrderNpcBehaviourId(state))
end

function XSkyTowerOrderNpc:OnModelPooled()
    if self._State == XMVCA.XSkyTower.PerformState.Finish and not self:IsReleased() then
        self:Dispose()
    end
end

function XSkyTowerOrderNpc:IsNeedClick()
    return true
end

function XSkyTowerOrderNpc:Dispose()
    if self:IsReleased() then
        return
    end
    local room = self:GetRoom()
    if room and room._OrderNpc == self then
        room:ReleaseOrderNpc()
    else
        self:Release()
    end
end

function XSkyTowerOrderNpc:GetRandomBubbleText()
    local template = self._Model:GetOrderModelConfig(self._Id)
    return template and XUiHelper.ReplaceTextNewLine(template.RePlay) or ""
end

function XSkyTowerOrderNpc:IsHideWhenStopBusiness()
    return true
end

return XSkyTowerOrderNpc
