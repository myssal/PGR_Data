

local XSkyTowerChar = require("XModule/XSkyTower/XGameObject/XSkyTowerChar")

---@class XSkyTowerCustomer : XSkyTowerChar
---@field
local XSkyTowerCustomer = XClass(XSkyTowerChar, "XSkyTowerCustomer")

function XSkyTowerCustomer:GetNpcId()
    return self._Model:GetCustomerNpcId(self._Id)
end

function XSkyTowerCustomer:GetObjName()
    return string.format("@Customer-%s", tostring(self._Id))
end

function XSkyTowerCustomer:GetCharTypeDesc()
    return CS.XTextManager.GetLuaText("XSkyTowerCustomer.lua_34")
end

function XSkyTowerCustomer:GetBehaviourId()
    local template = self._Model:GetCustomerConfig(self._Id)
    return template and template.BehaviourId or ""
end

function XSkyTowerCustomer:SetBornPoint(point, redPoint, greenPoint)
    self._BornPoint = point
    self._RedPoint = redPoint
    self._GreedPoint = greenPoint
    self._NpcLoader:InvalidateCharacterPosition(self)
end

--立即释放
function XSkyTowerCustomer:Dispose()
    if not self:IsReleased() then
        self:GetRoom():RemoveCustomerByEntity(self)
    end
end

function XSkyTowerCustomer:InitCharTransform()
    -- 重新获取模型后重播行为树，顾客从出生点重新开始。
    local position = self._BornPoint
    if position then
        self._Transform:SetPosition(position.x, position.y, position.z)
    end

    -- 面向世界坐标后方，与 LookRotation(Vector3.back) 一致。
    self._Transform:SetEulerRotation(0, 180, 0)
    self:TryAddNavMeshAgent()
end

---顾客始终按出生点检测显隐，与当前行走位置无关。
---@return number|nil x
---@return number|nil y
---@return number|nil z
function XSkyTowerCustomer:GetVisibilityPosition()
    local point = self._BornPoint
    if point then
        return point.x, point.y, point.z
    end
end

function XSkyTowerCustomer:PlayBehaviour()
    self:PlayBehaviorId(self:GetBehaviourId())
end

function XSkyTowerCustomer:DoSetGreenPoint()
    self._Agent:SetVarDicByKey("TargetPosition", self._GreedPoint)
end

function XSkyTowerCustomer:DoSetRedPoint()
    self._Agent:SetVarDicByKey("TargetPosition", self._RedPoint)
end

function XSkyTowerCustomer:DoSetStartPoint()
    self._Agent:SetVarDicByKey("TargetPosition", self._BornPoint)
end

function XSkyTowerCustomer:GetRandomPoint()
    return self:GetRoom():GetCustomerRandomPoint()
end

function XSkyTowerCustomer:GetRandomBubbleText()
    local text = self._Model:GetCustomerTextList(self._Id)
    if XTool.IsTableEmpty(text) then
        return
    end
    local index = math.random(1, #text)
    return text[index]
end

function XSkyTowerCustomer:GetBubbleText(index)
    local text = self._Model:GetCustomerTextList(self._Id)
    if XTool.IsTableEmpty(text) then
        return
    end
    return text[index] or "? ? ?"
end

return XSkyTowerCustomer
