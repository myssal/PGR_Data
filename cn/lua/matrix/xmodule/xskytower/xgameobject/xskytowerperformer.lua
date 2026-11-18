
local XSkyTowerChar = require("XModule/XSkyTower/XGameObject/XSkyTowerChar")

---@class XSkyTowerPerformer : XSkyTowerChar 演员
---@field _Model XSkyTowerModel
---@field _OwnControl XSkyTowerControl
local XSkyTowerPerformer = XClass(XSkyTowerChar, "XSkyTowerPerformer")

local LoadState = 1
local ExitState = 4

function XSkyTowerPerformer:SetPerform(perform)
    ---@type XSkyTowerPerform
    self._Perform = perform
end

function XSkyTowerPerformer:GetNpcId()
    return self._Model:GetPerformerNpcId(self._Id)
end

function XSkyTowerPerformer:GetObjName()
    local key = self._Perform:IsFloorGroupPerform() and "@FloorGroupPerformer-%s" or "@Performer-%s"
    return string.format(key, tostring(self._Id))
end

function XSkyTowerPerformer:GetCharTypeDesc()
    return CS.XTextManager.GetLuaText("XSkyTowerPerformer.lua_26")
end

function XSkyTowerPerformer:GetBehaviourId(state)
    local template = self._Model:GetPerformerConfig(self._Id)
    return template and template.PerformBehaviorIds[state] or ""
end

function XSkyTowerPerformer:ChangeState(state, forceReplay)
    if self:IsReleased() then
        return
    end
    local previous = self._State
    self._State = state
    if not self:Exist() or self:IsHide() then
        if state == ExitState then
            self:Dispose()
        end
        return
    end
    if previous == state and not forceReplay then
        return
    end
    self:PlayBehaviorId(self:GetBehaviourId(state))
end

function XSkyTowerPerformer:OnModelPooled()
    if self._State == ExitState and not self:IsReleased() then
        self:Dispose()
    end
end

function XSkyTowerPerformer:SetTransform(x, y, z, rX, rY, rZ)
    self._PosX, self._PosY, self._PosZ = x, y, z
    self._RotX, self._RotY, self._RotZ = rX, rY, rZ
    self._NpcLoader:InvalidateCharacterPosition(self)
end

function XSkyTowerPerformer:InitCharTransform()
    self._Transform:SetPosition(self._PosX, self._PosY, self._PosZ)
    self._Transform:SetEulerRotation(self._RotX, self._RotY, self._RotZ)
end

function XSkyTowerPerformer:PlayBehaviour()
    self:ChangeState(self._State or LoadState, true)
end

---演员始终按演出配置的出生位置检测显隐。
---@return number|nil x
---@return number|nil y
---@return number|nil z
function XSkyTowerPerformer:GetVisibilityPosition()
    return self._PosX, self._PosY, self._PosZ
end

function XSkyTowerPerformer:Born(bornCb)
    XSkyTowerChar.Born(self, bornCb)

    if not self:IsReleased() then
        self:GetRoom():TryRemoveCustomer(self:GetNpcId())
    end
end

function XSkyTowerPerformer:Dispose()
    if self:IsReleased() or not self._OwnControl or not self._Perform then
        return
    end
    if self._Perform._Actors[self:GetId()] == self then
        self._Perform:RemoveActor(self:GetId())
    else
        self:Release()
    end
end

function XSkyTowerPerformer:SetBubbleTextList(dialogId)
    self._DialogTxtList = self._Model:GetDialogTextList(dialogId)
end

function XSkyTowerPerformer:GetBubbleText(index)
    if index and index <= 0 then
        index = 1
    end
    return self._DialogTxtList and self._DialogTxtList[index] or ""
end

return XSkyTowerPerformer
