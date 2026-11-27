--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Skill/Common/XSkillBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XSkill_105248 : XSkillBase
---@field _isSelfWrestleSuccess boolean 当前反击窗口是否来自自身角力成功。
local XSkill_105248 = XDlcScriptManager.RegSkillScript(105248, "XSkill_105248", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local WRESTLE_SUCCESS_ACTION_ID = 1052085
local SWORD_SHIELD_QTE_ACTION_ID = 1052095
local AXE_QTE_ACTION_ID = 1052094
local SWORD_SHIELD_FORM_BUFF_ID = 105217
local AXE_FORM_BUFF_ID = 105218
local PRECISE_QTE_START_TIME = 1.9

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
function XSkill_105248:OnWrestle2Result(bossUUID, tRoleUUID, wrestleId, result, failReason)
    Base.OnWrestle2Result(self, bossUUID, tRoleUUID, wrestleId, result, failReason)
    self._isSelfWrestleSuccess = result == EWrestle2Result.Success and tRoleUUID == self._uuid
end

---@param bossUUID number
---@param tRoleUUID number
---@param wrestleId number
---@param result number
---@param failReason number
---@param abortReason number
function XSkill_105248:OnWrestle2End(bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    Base.OnWrestle2End(self, bossUUID, tRoleUUID, wrestleId, result, failReason, abortReason)
    -- 成功窗口可以跨过角力结束；失败或中断则不保留本人成功状态。
    self._isSelfWrestleSuccess = result == EWrestle2Result.Success and tRoleUUID == self._uuid
end

---@param show boolean
function XSkill_105248:OnWrestle2CounterQte(show)
    Base.OnWrestle2CounterQte(self, show)
    if not show then
        self._isSelfWrestleSuccess = false
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XSkill_105248:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 初始化和恢复控制权时，兼容已经进入本人成功收尾动作的情况。
    self._isSelfWrestleSuccess = self._proxy:CheckNpcCurrentAction(self._uuid, WRESTLE_SUCCESS_ACTION_ID)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2Result)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2End)
    self._proxy:RegisterEvent(EWorldEvent.Wrestle2CounterQte)
end

-- 1052/1057共用：本人成功沿用1.9秒快按/精确按；队友成功按释放时的武器形态选择。
-- 跳斩两段合计500%，超解单段1000%；不改现有伤害、回能、防护或雷电追击配置。
---@param actionId number
---@return boolean
function XSkill_105248:CheckCastCondition(actionId)
    local expectedAction = 0
    if self._isSelfWrestleSuccess then
        if not self._proxy:CheckNpcCurrentAction(self._uuid, WRESTLE_SUCCESS_ACTION_ID) then
            return false
        end

        local found, elapsed = self._proxy:TryGetNpcCurrentActionElapsedTime(self._uuid)
        if not found then
            return false
        end

        if elapsed < PRECISE_QTE_START_TIME then
            expectedAction = SWORD_SHIELD_QTE_ACTION_ID
        else
            expectedAction = AXE_QTE_ACTION_ID
        end
    elseif self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        expectedAction = SWORD_SHIELD_QTE_ACTION_ID
    elseif self._proxy:CheckBuffByKind(self._uuid, AXE_FORM_BUFF_ID) then
        expectedAction = AXE_QTE_ACTION_ID
    else
        return false
    end

    if actionId ~= expectedAction then
        return false
    end

    return Base.CheckCastCondition(self, actionId, 0)
end

return XSkill_105248
