--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052938 : XBuffBase
---@field _lastOwnAction number 上一个自身动作 ID
---@field _lastOwnActionTime number 上一个自身动作开始时的战斗时间
local XBuffScript1052938 = XDlcScriptManager.RegBuffScript(1052938, "XBuffScript1052938", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ARMOR_BUFF_ID = 105294
local RESTORE_ENERGY_MAGIC_ID = 1052939
local GUARD_ACTIONS = {
    [1052020] = true, -- 剑盾精确格挡
    [1052034] = true, -- 剑盾普通格挡
    [1052038] = true, -- 盾斧精确格挡（非弹刀）
    [1052039] = true, -- 盾斧普通格挡
    [1052040] = true, -- 剑盾弹刀
    [1052043] = true, -- 盾斧弹刀
}

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript1052938:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end

    -- 同一帧由剑盾弹刀转为盾斧弹刀时只结算一次；直接进入盾斧格挡正常结算。
    local now = self._proxy:GetFightTime()
    local duplicateAxeCounter = skillActionId == 1052043 and self._lastOwnAction == 1052040 and self._lastOwnActionTime == now
    self._lastOwnAction = skillActionId
    self._lastOwnActionTime = now
    if not GUARD_ACTIONS[skillActionId] or duplicateAxeCounter then
        return
    end

    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= 1052 or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, ARMOR_BUFF_ID) then
        return
    end
    local level = self._proxy:GetBuffLevel()
    if level >= 1 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, RESTORE_ENERGY_MAGIC_ID, math.min(level, 5))
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript1052938:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

return XBuffScript1052938
