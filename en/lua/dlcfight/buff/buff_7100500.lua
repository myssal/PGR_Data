--v2
-- 20261130_空中普攻补齐：7000094→7000113→7000114，落地子弹700009401的伤害Magic7100123纳入普攻；多段、多目标仍按当前动作只回能一次。
-- 主词缀7100500保持为常驻监听类增益；普攻动作的多段、多效果和多目标命中只回能一次。
-- 可调回红球能量由效果表7100501控制，单位为红球能量的表内属性单位；脚本不另加数值。
-- 7100501须按三级瞬时效果配置，按当前增益的合法整数等级1、2、3原样传级。
-- 三级回能直接使用用户最新效果表，允许各级不同；本文件不修改表，也不自行放大数值。
-- 伤害白名单和回能效果编号在Ctor中调控；中文日志在离散事件或拒绝原因首次出现时记录。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100500 : XBuffBase
---@field _normalAttackDamageMagics table<integer,boolean> 普攻伤害Magic白名单
---@field _extraRedEnergyMagic integer 瞬时回红球效果编号
---@field _isDebug boolean 中文调试日志开关
---@field _currentActionId integer 当前动作编号，0表示窗口关闭
---@field _rewardedForCurrentAction boolean 本次动作是否已请求额外回能
---@field _hasLoggedWrongAction boolean 本次动作错属命中日志去重
---@field _hasLoggedRepeatHit boolean 本次动作重复命中日志去重
---@field _hasLoggedInvalidLevel boolean 尚未恢复的非法等级日志去重
local XBuffScript7100500 = XDlcScriptManager.RegBuffScript(7100500, "XBuffScript7100500", Base)

-- 指挥官普攻命中后额外触发 7100501；每次普攻动作最多触发一次。
---@param proxy XDlcCSharpFuncs 本Buff的正式战斗代理
function XBuffScript7100500:Ctor(proxy)
    self._proxy = proxy
    self._isDebug = XMain.IsDebug
    self._extraRedEnergyMagic = 7100501
    self._hasLoggedWrongAction = false
    self._hasLoggedRepeatHit = false
    self._hasLoggedInvalidLevel = false
    self._normalAttackDamageMagics = {
        [7100101] = true, -- 普攻1，包含闪避普攻追击
        [7100102] = true, -- 普攻2，多段伤害共用此 Magic
        [7100103] = true, -- 普攻2的另一伤害 Magic
        [7100104] = true, -- 普攻3，多段伤害共用此 Magic
        [7100105] = true, -- 普攻4
        [7100106] = true, -- 普攻4的另一伤害 Magic
        [7100121] = true, -- 闪普攻的另一伤害 Magic
        [7100122] = true, -- 闪普攻的另一伤害 Magic
        [7100123] = true, -- 空中普攻落地：动作7000114，子弹700009401。
    }
    self._currentActionId = 0
    self._rewardedForCurrentAction = false
end

function XBuffScript7100500:GetValidBuffLevel(actionId, targetId, magicId)
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        self._hasLoggedInvalidLevel = false
        return level
    end
    if self._isDebug and not self._hasLoggedInvalidLevel then
        self._hasLoggedInvalidLevel = true
        XLog.Debug("[指挥官词缀7100500] 等级非法，取消回能；角色=" .. self._uuid .. "；目标=" .. tostring(targetId) .. "；动作=" .. tostring(actionId) .. "；伤害Magic=" .. tostring(magicId) .. "；等级=" .. tostring(level))
    end
    return nil
end

function XBuffScript7100500:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._currentActionId = 0
    self._rewardedForCurrentAction = false
    self._hasLoggedWrongAction = false
    self._hasLoggedRepeatHit = false
    self._hasLoggedInvalidLevel = false
    if self._isDebug then
        XLog.Debug("[指挥官词缀7100500] 20261130_空中普攻补齐；初始化等待普攻命中；角色=" .. tostring(self._uuid) .. "；重新接管=" .. tostring(isGainControl))
    end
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
    self._hasLoggedWrongAction = false
    self._hasLoggedRepeatHit = false
    if self._isDebug then
        XLog.Debug("[指挥官词缀7100500] 动作开始，建立回能去重窗口；角色=" .. self._uuid .. "；目标=" .. tostring(targetId) .. "；动作=" .. skillActionId .. "；中断标记=" .. tostring(isAbort))
    end
end

---@param skillActionId number 退出的动作 ID
---@param launcherId number 动作释放者 NPC UUID
function XBuffScript7100500:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId == self._uuid and skillActionId == self._currentActionId then
        if self._isDebug then
            XLog.Debug("[指挥官词缀7100500] 动作退出，关闭回能窗口；角色=" .. self._uuid .. "；目标=" .. tostring(targetId) .. "；动作=" .. skillActionId .. "；中断=" .. tostring(isAbort))
        end
        self._currentActionId = 0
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
        not self._normalAttackDamageMagics[magicId] then
        return
    end

    -- 只接受当前动作实际打出的伤害，避免延迟或其他来源的同 ID Magic 被算入。
    if self._currentActionId == 0 or skillActionId ~= self._currentActionId then
        if self._isDebug and not self._hasLoggedWrongAction then
            self._hasLoggedWrongAction = true
            XLog.Debug("[指挥官词缀7100500] 伤害不属于当前动作，取消回能；角色=" .. self._uuid .. "；目标=" .. targetId .. "；动作=" .. tostring(skillActionId) .. "；窗口动作=" .. self._currentActionId .. "；伤害Magic=" .. magicId)
        end
        return
    end

    -- 同一普攻可能多段命中或触发多个伤害 Magic，但整次普攻只额外回能一次。
    if self._rewardedForCurrentAction then
        if self._isDebug and not self._hasLoggedRepeatHit then
            self._hasLoggedRepeatHit = true
            XLog.Debug("[指挥官词缀7100500] 本次动作已回能，忽略重复命中；角色=" .. self._uuid .. "；目标=" .. targetId .. "；动作=" .. skillActionId .. "；伤害Magic=" .. magicId)
        end
        return
    end

    local level = self:GetValidBuffLevel(skillActionId, targetId, magicId)
    if level == nil then
        return
    end
    -- 合法等级才占用本次奖励；先标记再施加效果，阻止同步嵌套命中重复回能。
    self._rewardedForCurrentAction = true

    -- 7100501 是效果表配置的瞬时回能 Magic；数值由表格决定。
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._extraRedEnergyMagic, level)
    if self._isDebug then
        XLog.Debug("[指挥官词缀7100500] 普攻命中，已请求按等级回能；角色=" .. self._uuid .. "；目标=" .. targetId .. "；动作=" .. skillActionId .. "；伤害Magic=" .. magicId .. "；回能效果=" .. self._extraRedEnergyMagic .. "；等级=" .. level)
    end
end

function XBuffScript7100500:Terminate()
    if self._isDebug then
        XLog.Debug("[指挥官词缀7100500] 增益结束，清理动作窗口并注销监听；角色=" .. tostring(self._uuid) .. "；动作=" .. self._currentActionId .. "；回能效果=" .. self._extraRedEnergyMagic)
    end
    self._currentActionId = 0
    self._rewardedForCurrentAction = false

    self._proxy:UnregisterEvent(EWorldEvent.NpcDamage)
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    Base.Terminate(self)
end

return XBuffScript7100500
