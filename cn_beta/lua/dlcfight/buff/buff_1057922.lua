--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1057922 : XBuffBase
---@field _strongAttackLevel number 按本次施放前锋锐值计算的补建等级。
---@field _strongAttackDuration number 当前施放待确认的额外时长。
---@field _pendingDuration number 成功施放后待追加的烈刃时长。
local XBuffScript1057922 = XDlcScriptManager.RegBuffScript(1057922, "XBuffScript1057922", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SKILL_ACTION_ID = 1057013 -- 三技能【遥穹合斩】。
local STRONG_ATTACK_BUFF_ID = 1057021 -- 【烈刃】。
local SECONDS_PER_HUNDRED = { 1, 1.2, 1.5, 2, 3 }

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript1057922:OnNpcCastActionBeforeEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= SKILL_ACTION_ID then
        return
    end

    self._strongAttackDuration = 0
    local level = self._proxy:GetBuffLevel() or 0
    if level < 1 then
        return
    end
    -- 按遥穹合斩施放前拥有的锋锐结算，不要求命中，也不由天赋扣除锋锐。
    local energy = self._proxy:GetNpcAttribValueOptimise(self._uuid, ENpcAttrib.CustomEnergyGroup1)
    -- 补建等级与角色三技能一致，按锋锐值除以25计算，不沿用旧烈刃等级或保底1级。
    self._strongAttackLevel = energy / 25
    self._strongAttackDuration = math.floor(math.max(energy, 0) / 100) * SECONDS_PER_HUNDRED[math.min(level, 5)]
end

---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript1057922:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or skillActionId ~= SKILL_ACTION_ID then
        return
    end

    local duration = self._strongAttackDuration
    self._strongAttackDuration = 0
    if duration <= 0 or isAbort then
        return
    end
    -- 延后一轮Update，确保角色脚本已完成三技能原有的烈刃授予。
    self._pendingDuration = self._pendingDuration + duration
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript1057922:Update(dt)
    Base.Update(self, dt)
    local duration = self._pendingDuration
    self._pendingDuration = 0
    if duration <= 0 or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, STRONG_ATTACK_BUFF_ID) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, STRONG_ATTACK_BUFF_ID, self._strongAttackLevel, 0, 0)
        -- 补建时先扣除表内默认时长，天赋只授予本次计算出的额外时长。
        self._proxy:SetBuffTimeByTemplateIdOptimise(STRONG_ATTACK_BUFF_ID, -10000, 1, 0)
    end
    self._proxy:ChangeBuffTimeByTemplateIdOptimise(STRONG_ATTACK_BUFF_ID, duration, 0, 0)
end

function XBuffScript1057922:Terminate()
    self._strongAttackDuration = 0
    self._pendingDuration = 0
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript1057922:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._strongAttackLevel = 0
    self._strongAttackDuration = 0
    self._pendingDuration = 0
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

return XBuffScript1057922
