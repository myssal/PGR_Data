-- 主词缀7100532保持为常驻监听类增益；精闪强普动作7000080的7100122命中每次动作只回能一次。
-- 可调回红球能量由效果表7100533控制，单位为红球能量的表内属性单位；脚本不另加数值。
-- 7100533须按三级瞬时效果配置，按当前增益的合法整数等级1、2、3原样传级。
-- 三级回能直接使用用户最新效果表，允许各级不同；本文件不修改表，也不自行放大数值。
-- 下方编号用于定位动作及效果；诊断间隔单位为秒，只影响日志频率。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100532 : XBuffBase
local XBuffScript7100532 = XDlcScriptManager.RegBuffScript(7100532, "XBuffScript7100532", Base)

-- 精闪强普实际命中后额外回红球能量；伤害或动作配置改号时同步修改这两个参数。
local ENHANCED_ATTACK_DAMAGE_MAGIC = 7100122
local ENHANCED_ATTACK_ACTION_ID = 7000080
local EXTRA_RED_ENERGY_MAGIC = 7100533
local DIAGNOSTIC_INTERVAL_SECONDS = 1

function XBuffScript7100532:LogDiagnostic(reason, actionId, targetId, magicId, level)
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
    XLog.Debug(string.format("[指挥官词缀7100532] %s；角色=%s；目标=%s；动作=%s；伤害效果=%s；回能效果=%s；等级=%s",
        reason, tostring(self._uuid), tostring(targetId), tostring(actionId), tostring(magicId),
        tostring(EXTRA_RED_ENERGY_MAGIC), tostring(level)))
end

function XBuffScript7100532:GetValidBuffLevel(actionId, targetId, magicId)
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        return level
    end
    self:LogDiagnostic("等级非法，取消回能", actionId, targetId, magicId, level)
    return nil
end

function XBuffScript7100532:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._currentActionId = nil
    self._rewardedForCurrentAction = false
    self:LogDiagnostic(isGainControl and "接管初始化，清理动作去重窗口" or "增益初始化，等待精闪强普命中")
end

function XBuffScript7100532:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 动作成功释放后建立去重窗口，伤害结算时发放奖励，退出动作后关闭窗口。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
end

---@param skillActionId number 当前动作编号
---@param launcherId number 动作释放者的运行时编号
function XBuffScript7100532:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end
    if isAbort then
        self:LogDiagnostic("动作释放失败或中断，不建立新窗口", skillActionId, targetId)
        return
    end

    -- 相同动作再次释放也视为新的攻击；其他角色的动作不能重置本角色的奖励次数。
    self._currentActionId = skillActionId
    self._rewardedForCurrentAction = false
    self:LogDiagnostic("动作开始，建立命中去重窗口", skillActionId, targetId)
end

---@param skillActionId number 退出的动作编号
---@param launcherId number 动作释放者的运行时编号
function XBuffScript7100532:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid and skillActionId == self._currentActionId then
        self:LogDiagnostic(isAbort and "动作中断，关闭回能窗口" or "动作结束，关闭回能窗口",
            skillActionId, targetId)
        self._currentActionId = nil
    end
end

---@param launcherId number 伤害发起者的运行时编号
---@param targetId number 伤害目标的运行时编号
---@param magicId number 本次伤害效果编号
---@param skillActionId number 本次伤害所属的动作编号
function XBuffScript7100532:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
    elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage,
        elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid or targetId == self._uuid or magicId ~= ENHANCED_ATTACK_DAMAGE_MAGIC then
        return
    end

    if self._currentActionId ~= ENHANCED_ATTACK_ACTION_ID or skillActionId ~= self._currentActionId then
        self:LogDiagnostic("伤害不属于当前精闪强普动作，取消回能", skillActionId, targetId, magicId)
        return
    end

    if self._rewardedForCurrentAction then
        self:LogDiagnostic("本次动作已回能，忽略重复命中", skillActionId, targetId, magicId)
        return
    end

    local level = self:GetValidBuffLevel(skillActionId, targetId, magicId)
    if level == nil then
        return
    end

    -- 先标记再施加回能效果，防止多目标、多部位或效果引起的嵌套事件重复奖励。
    self._rewardedForCurrentAction = true

    -- 不检查反击资格标记或基础回能冷却；只认实际命中，回能数值由效果表的7100533决定。
    self._proxy:ApplyMagic(self._uuid, self._uuid, EXTRA_RED_ENERGY_MAGIC, level)
    self:LogDiagnostic("精闪强普命中，已请求按等级回能", skillActionId, targetId, magicId, level)
end

function XBuffScript7100532:Terminate()
    self:LogDiagnostic("增益结束，清理动作窗口并注销监听", self._currentActionId)
    self._currentActionId = nil
    self._rewardedForCurrentAction = false

    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    Base.Terminate(self)
end

return XBuffScript7100532
