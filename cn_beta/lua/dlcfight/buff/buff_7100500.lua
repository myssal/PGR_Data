-- 主词缀7100500保持为常驻监听类增益；普攻动作的多段、多效果和多目标命中只回能一次。
-- 可调回红球能量由效果表7100501控制，单位为红球能量的表内属性单位；脚本不另加数值。
-- 7100501须按三级瞬时效果配置，按当前增益的合法整数等级1、2、3原样传级。
-- 三级回能直接使用用户最新效果表，允许各级不同；本文件不修改表，也不自行放大数值。
-- 下方编号用于定位动作及效果；诊断间隔单位为秒，只影响日志频率。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100500 : XBuffBase
local XBuffScript7100500 = XDlcScriptManager.RegBuffScript(7100500, "XBuffScript7100500", Base)

-- 指挥官普攻命中后额外触发 7100501；每次普攻动作最多触发一次。
local NORMAL_ATTACK_DAMAGE_MAGICS = {
    [7100101] = true, -- 普攻1，包含闪避普攻追击
    [7100102] = true, -- 普攻2，多段伤害共用此 Magic
    [7100103] = true, -- 普攻2的另一伤害 Magic
    [7100104] = true, -- 普攻3，多段伤害共用此 Magic
    [7100105] = true, -- 普攻4
    [7100106] = true, -- 普攻4的另一伤害 Magic
    [7100121] = true, -- 闪普攻的另一伤害 Magic
    [7100122] = true, -- 闪普攻的另一伤害 Magic
}

local EXTRA_RED_ENERGY_MAGIC = 7100501
local DIAGNOSTIC_INTERVAL_SECONDS = 1

function XBuffScript7100500:LogDiagnostic(reason, actionId, targetId, magicId, level)
    if not XLog or not XLog.Debug then
        return
    end
    local now = self._proxy:GetFightTime()
    self._diagnosticTimes = self._diagnosticTimes or {}
    local last = self._diagnosticTimes[reason]
    if last ~= nil and now >= last and now - last < DIAGNOSTIC_INTERVAL_SECONDS then
        return
    end
    self._diagnosticTimes[reason] = now
    XLog.Debug(string.format("[指挥官词缀7100500] %s；角色=%s；目标=%s；动作=%s；伤害效果=%s；回能效果=%s；等级=%s",
        reason, tostring(self._uuid), tostring(targetId), tostring(actionId), tostring(magicId),
        tostring(EXTRA_RED_ENERGY_MAGIC), tostring(level)))
end

function XBuffScript7100500:GetValidBuffLevel(actionId, targetId, magicId)
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        return level
    end
    self:LogDiagnostic("等级非法，取消回能", actionId, targetId, magicId, level)
    return nil
end

function XBuffScript7100500:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._currentActionId = nil
    self._rewardedForCurrentAction = false
    self:LogDiagnostic(isGainControl and "接管初始化，清理动作去重窗口" or "增益初始化，等待普攻命中")
end

function XBuffScript7100500:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- NpcDamage 在命中伤害结算时派发；动作事件用于建立和清理本次去重窗口。
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
end

---@param skillActionId number 当前动作 ID
---@param launcherId number 动作释放者 NPC UUID
function XBuffScript7100500:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    -- 每次重新进入动作都建立新的去重窗口，同一个动作 ID 再次释放也能正常触发。
    self._currentActionId = skillActionId
    self._rewardedForCurrentAction = false
    self:LogDiagnostic(isAbort and "收到中断标记的动作通知" or "动作开始，建立回能去重窗口",
        skillActionId, targetId)
end

---@param skillActionId number 退出的动作 ID
---@param launcherId number 动作释放者 NPC UUID
function XBuffScript7100500:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid and skillActionId == self._currentActionId then
        self:LogDiagnostic(isAbort and "动作中断，关闭回能窗口" or "动作结束，关闭回能窗口",
            skillActionId, targetId)
        self._currentActionId = nil
    end
end

---@param launcherId number 伤害发起者 NPC UUID
---@param targetId number 伤害目标 NPC UUID
---@param magicId number 造成伤害的 Magic ID
---@param skillActionId number 造成伤害的动作 ID
function XBuffScript7100500:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
    elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
        elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid or targetId == self._uuid or
        not NORMAL_ATTACK_DAMAGE_MAGICS[magicId] then
        return
    end

    -- 只接受当前动作实际打出的伤害，避免延迟或其他来源的同 ID Magic 被算入。
    if self._currentActionId == nil or skillActionId ~= self._currentActionId then
        self:LogDiagnostic("伤害不属于当前动作，取消回能", skillActionId, targetId, magicId)
        return
    end

    -- 同一普攻可能多段命中或触发多个伤害 Magic，但整次普攻只额外回能一次。
    if self._rewardedForCurrentAction then
        self:LogDiagnostic("本次动作已回能，忽略重复命中", skillActionId, targetId, magicId)
        return
    end

    local level = self:GetValidBuffLevel(skillActionId, targetId, magicId)
    if level == nil then
        return
    end
    -- 合法等级才占用本次奖励；先标记再施加效果，阻止同步嵌套命中重复回能。
    self._rewardedForCurrentAction = true

    -- 7100501 是效果表配置的瞬时回能 Magic；数值由表格决定。
    self._proxy:ApplyMagic(self._uuid, self._uuid, EXTRA_RED_ENERGY_MAGIC, level)
    self:LogDiagnostic("普攻命中，已请求按等级回能", skillActionId, targetId, magicId, level)
end

function XBuffScript7100500:Terminate()
    self:LogDiagnostic("增益结束，清理动作窗口并注销监听", self._currentActionId)
    self._currentActionId = nil
    self._rewardedForCurrentAction = false

    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    Base.Terminate(self)
end

return XBuffScript7100500
