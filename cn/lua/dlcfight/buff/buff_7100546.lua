--v2
-- 指挥官击杀回UT能量：只监听本人真实死亡及已有处决成功通知，直接修改UT当前数值。
-- 每级参数均为本次死亡的奖励总额，依次为一级、二级、三级，单位为UT能量点。
-- 一、二级保持普通击杀10点、普通处决15点、快速处决20点。
-- 7.0指挥官正式buff：三级恢复10/15/20点正式值，保留原击杀和归因逻辑。
-- 固定换算10点=100000，不按UT上限百分比计算，不新增子Buff，不重复叠加基础与总额。
-- 只接受整数等级1..3；0禁用，其它等级拒绝并限频记录。
-- 本人死亡确认归属，首次实际发奖冻结当时等级与三档参数；迟到成功沿用冻结参数只补差额。
-- 先到成功只记录档位；零奖励不冻结参数，同一目标复活或换实体后按新生命重新归因。
-- 同一目标、同一生命去重；保留原有动作、死亡Magic和524/529成功归因白名单。
-- 7100113首刀与7100624连闪均为普通伤害；只有529成功通知的技能、阶段、死亡Magic对应一致才补足快速档。
local KILL_ENERGY_POINTS_BY_LEVEL = { 10, 10, 10 }
local NORMAL_EXECUTION_POINTS_BY_LEVEL = { 15, 15, 15 }
local QUICK_EXECUTION_POINTS_BY_LEVEL = { 20, 20, 20 }
local ENERGY_PER_POINT = 10000 -- 固定原始属性单位：1点=10000，10点=100000。
local ENABLE_DEBUG_LOG = true
local LEVEL_LOG_INTERVAL_SECONDS = 5 -- 非法或禁用等级的重复日志间隔，单位为秒。

local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100546 = XDlcScriptManager.RegBuffScript(7100546, "XBuffScript7100546", Base)
local MAIN_BUFF = 7100546
local UT_ENERGY_ATTR = ENpcAttrib.CustomEnergyGroup1 -- 属性48：当前指挥官UT能量。
local SUCCESS_LUA_EVENT = 32005 -- 已有524/529真实斩杀通知；与世界事件是不同通道。

-- 普通刀处决的专用伤害；其它已配置的快速处决统一进入快速档。
local NORMAL_EXECUTION_MAGICS = { [7100120] = true }
local QUICK_EXECUTION_MAGICS = {
    [7100114] = true, -- 原生一闪处决。
    [7100115] = true, -- 压制斩和空中红球的投技处决共用伤害。
    [7100116] = true, [7100117] = true, [7100118] = true, -- 红球快速斩杀。
    [7100119] = true, -- 普攻4快速斩杀，不是普通刀处决。
    [7100128] = true, -- UT斩杀。
    [7100136] = true, [7100137] = true, -- 精准射击及一闪射击处决。
}
local FLASH_ACTIONS = { [7000119] = true, [7000120] = true }
local OLD_FLASH_ACTIONS = { [7000088] = true, [7000089] = true }
local FLASH_DAMAGE_MAGIC = 7100113 -- 正式普通伤害，不单独认作处决。

function XBuffScript7100546:Ctor()
    self._deathRewards = {}
    self._pendingSuccess = {}
    self._active = false
    self._terminated = false
end

function XBuffScript7100546:Debug(message)
    if ENABLE_DEBUG_LOG then
        XLog.Debug("[击杀回能7100546] 角色=" .. tostring(self._uuid)
            .. "，Buff=" .. MAIN_BUFF .. "，实例=" .. tostring(self._buffUUID) .. "，" .. message)
    end
end

function XBuffScript7100546:GetValidLevel()
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        return level
    end
    local now = self._proxy:GetFightTime()
    if not self._lastLevelLogTime or now - self._lastLevelLogTime >= LEVEL_LOG_INTERVAL_SECONDS then
        self._lastLevelLogTime = now
        self:Debug("等级校验未通过，等级=" .. tostring(level)
            .. "，原因=" .. (level == 0 and "零级禁用" or "仅接受整数等级1..3"))
    end
    return nil
end

function XBuffScript7100546:ScriptInit(isGainControl)
    if self._terminated then return end
    Base.ScriptInit(self, isGainControl)
    self._active = true
    self:RegisterLuaEvent(SUCCESS_LUA_EVENT)
    local level = self:GetValidLevel()
    -- 同一对象重新获得控制权不清死亡去重记录，防止旧通知再次发奖。
    if isGainControl then
        -- 真实代理失控后注销全部事件，可能错过复活；接管时只清理已不属于旧死亡的目标。
        for targetUUID, reward in pairs(self._deathRewards) do
            if reward.target ~= self:GetDeadEnemy(targetUUID) then
                self._deathRewards[targetUUID], self._pendingSuccess[targetUUID] = nil, nil
                self:Debug("接管清理旧生命记录，目标=" .. targetUUID
                    .. "，死亡Magic=" .. tostring(reward.magicId) .. "，首次奖励等级=" .. tostring(reward.level)
                    .. "，原因=目标已存活、离场或实体已更换")
            end
        end
    end
    self:Debug("监听启用，等级=" .. tostring(level) .. "，UT属性=" .. UT_ENERGY_ATTR
        .. "，每点原始值=" .. ENERGY_PER_POINT .. "，获得控制=" .. tostring(isGainControl))
end

function XBuffScript7100546:InitEventCallBackRegister()
    if self._terminated then return end
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcExecuteEnemySuccess)
end

function XBuffScript7100546:IsEnabled()
    if not self._active or self._terminated or not self._proxy:CheckNpc(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF) then
        return false
    end
    local level = self:GetValidLevel()
    return level ~= nil, level
end

function XBuffScript7100546:GetDeadEnemy(targetUUID)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckNpc(targetUUID) or not self._proxy:IsNpcDead(targetUUID) then
        return nil
    end
    local template = self._proxy:GetNpcTemplate(targetUUID)
    if not template or (template.Kind ~= ENpcKind.NormalMonster and template.Kind ~= ENpcKind.EliteMonster
        and template.Kind ~= ENpcKind.BossMonster) then
        return nil
    end
    local owner = self._proxy.Level:GetActor(self._uuid)
    local target = self._proxy.Level:GetActor(targetUUID)
    if not owner or not target
        or not CS.StatusSyncFight.XNpcUtility.CheckTargetType(owner, target, CS.StatusSyncFight.ENpcTargetType.Enemy) then
        return nil
    end
    return target
end

function XBuffScript7100546:GetMagicRewardKind(magicId)
    if QUICK_EXECUTION_MAGICS[magicId] then return "quick" end
    if NORMAL_EXECUTION_MAGICS[magicId] then return "normal" end
    return "kill"
end

function XBuffScript7100546:GrantReward(targetUUID, kind, reason, actionId)
    local enabled, level = self:IsEnabled()
    local reward = self._deathRewards[targetUUID]
    if not enabled or not reward or reward.target ~= self:GetDeadEnemy(targetUUID) then
        return
    end
    -- 没有实际发奖前只保存死亡归属；冻结数值副本，避免后来升级或调整头部表重算旧奖励。
    local pointsByKind = reward.pointsByKind or {
        kill = KILL_ENERGY_POINTS_BY_LEVEL[level],
        normal = NORMAL_EXECUTION_POINTS_BY_LEVEL[level],
        quick = QUICK_EXECUTION_POINTS_BY_LEVEL[level],
    }
    local points = math.max(pointsByKind[self:GetMagicRewardKind(reward.magicId)], pointsByKind[kind])
    if points <= reward.awardedPoints then return end
    if not reward.pointsByKind then
        reward.level, reward.pointsByKind = level, pointsByKind
        self:Debug("首次奖励参数冻结，目标=" .. targetUUID .. "，死亡Magic=" .. tostring(reward.magicId)
            .. "，动作=" .. tostring(actionId or 0) .. "，等级=" .. level .. "，击杀=" .. pointsByKind.kill
            .. "，普通处决=" .. pointsByKind.normal .. "，快速处决=" .. pointsByKind.quick)
    end
    local delta = points - reward.awardedPoints
    -- 先写已发总额再调用能量接口，抵御同步事件回流；满能量也消耗本次奖励，不延后重复补发。
    reward.awardedPoints = points
    local before = self._proxy:GetNpcAttribValue(self._uuid, UT_ENERGY_ATTR)
    self._proxy:ChangeAttribValue(self._uuid, UT_ENERGY_ATTR, delta * ENERGY_PER_POINT, 0)
    local after = self._proxy:GetNpcAttribValue(self._uuid, UT_ENERGY_ATTR)
    self:Debug("回能结算，目标=" .. targetUUID .. "，死亡Magic=" .. tostring(reward.magicId)
        .. "，动作=" .. tostring(actionId or 0) .. "，首次奖励等级=" .. reward.level
        .. "，原因=" .. reason .. "，本次增加=" .. delta
        .. "点，总奖励=" .. points .. "点，原始增加=" .. delta * ENERGY_PER_POINT
        .. "，UT结算前=" .. tostring(before) .. "，UT结算后=" .. tostring(after))
end

function XBuffScript7100546:ApplyExecutionSuccess(targetUUID, success)
    local reward = self._deathRewards[targetUUID]
    if not reward or success.target ~= reward.target
        or (success.magicId and success.magicId ~= reward.magicId) then
        return
    end
    self:GrantReward(targetUUID, success.kind, success.reason, success.actionId)
end

function XBuffScript7100546:QueueExecutionSuccess(targetUUID, success)
    local previous = self._pendingSuccess[targetUUID]
    -- 只记录已确认档位，参数在首次发奖时冻结；普通通知不能覆盖已经确认的快速档。
    if not previous or previous.target ~= success.target or (success.kind == "quick" and previous.kind ~= "quick") then
        self._pendingSuccess[targetUUID] = success
        self:Debug("成功通知先到，等待本人死亡归属，目标=" .. targetUUID
            .. "，死亡Magic=" .. tostring(success.magicId) .. "，动作=" .. tostring(success.actionId or 0)
            .. "，确认档位=" .. (success.kind == "quick" and "快速处决" or "普通处决"))
    end
end

function XBuffScript7100546:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
    magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
        magicId, deathType, deathId, reviveType, reviveId)
    if not npcUUID or npcUUID == 0 then return end
    if not self:IsEnabled() or isPlayer or killerUUID ~= self._uuid then
        self._pendingSuccess[npcUUID] = nil
        return
    end
    local target = self:GetDeadEnemy(npcUUID)
    if not target then return end
    local reward = self._deathRewards[npcUUID]
    if reward and reward.target == target then return end
    reward = { target = target, magicId = magicId, awardedPoints = 0 }
    self._deathRewards[npcUUID] = reward
    local pending = self._pendingSuccess[npcUUID]
    local kind = self:GetMagicRewardKind(magicId)
    -- 成功通知先到时直接发最终总额；仍必须等待本人真实死亡事件确认，不能只凭通知授奖。
    local pendingMatches = pending and pending.target == target and (not pending.magicId or pending.magicId == magicId)
    if pendingMatches then kind = pending.kind end
    self._pendingSuccess[npcUUID] = nil
    self:GrantReward(npcUUID, kind, "本人真实击杀，按处决来源分档", pendingMatches and pending.actionId)
end

function XBuffScript7100546:HandleNativeExecutionSuccess(args)
    -- 正式世界事件实际提供Npc和Target对象，不提供LauncherUUID或ExecuteType。
    if not self:IsEnabled() or not args or not args.Npc or args.Npc.UUID ~= self._uuid or not args.Target then
        return
    end
    local targetUUID = args.Target.UUID
    local target = self:GetDeadEnemy(targetUUID)
    if not target or target ~= args.Target then return end
    local reward = self._deathRewards[targetUUID]
    local success = { target = target, kind = "normal", reason = "正式世界事件确认处决" }
    if reward and reward.target == target then self:ApplyExecutionSuccess(targetUUID, success)
    else self:QueueExecutionSuccess(targetUUID, success) end
end

function XBuffScript7100546:HandleAffixExecutionSuccess(args)
    if not self:IsEnabled() or not args or args.LauncherUUID ~= self._uuid
        or args.DeathConfirmed ~= true or not args.DeathMagicId then
        return
    end
    local targetUUID = args.TargetUUID
    local target = self:GetDeadEnemy(targetUUID)
    if not target then return end
    local kind = self:GetMagicRewardKind(args.DeathMagicId)
    local formalFlash = args.FromBuff7100529 == true and FLASH_ACTIONS[args.SkillId]
        and args.SkillActionId == args.SkillId
        and ((args.SkillId == 7000119 and args.OriginStage == "initial" and args.DeathMagicId == 7100113)
            or (args.SkillId == 7000120 and args.OriginStage == "chain" and args.DeathMagicId == 7100624))
    local oldFlash = args.FromBuff7100524 == true and OLD_FLASH_ACTIONS[args.SkillActionId]
        and args.DeathMagicId == FLASH_DAMAGE_MAGIC
    if formalFlash or oldFlash then
        kind = "quick"
    elseif (not args.FromBuff7100529 and not args.FromBuff7100524) or kind == "kill" then
        return -- 普通7100113/7100624击杀、未知通知和尚未确认来源，不冒认一闪斩杀。
    end
    local success = { target = target, magicId = args.DeathMagicId, kind = kind,
        actionId = args.SkillActionId, reason = "已有词缀通知确认：" .. tostring(args.ExecuteType or "斩杀") }
    local reward = self._deathRewards[targetUUID]
    if reward and reward.target == target then self:ApplyExecutionSuccess(targetUUID, success)
    else self:QueueExecutionSuccess(targetUUID, success) end
end

function XBuffScript7100546:HandleEvent(eventType, args)
    if self._terminated then return end
    -- 失控期间不发奖，但仍清理复活记录，避免重新接管后漏掉目标的新一次生命。
    if not self._active and eventType ~= EWorldEvent.NpcRevive then return end
    if eventType == EWorldEvent.NpcExecuteEnemySuccess then self:HandleNativeExecutionSuccess(args)
    else Base.HandleEvent(self, eventType, args) end
end

function XBuffScript7100546:HandleLuaEvent(eventType, args)
    if self._terminated then return end
    Base.HandleLuaEvent(self, eventType, args)
    if self._active and eventType == SUCCESS_LUA_EVENT then self:HandleAffixExecutionSuccess(args) end
end

function XBuffScript7100546:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    if self._deathRewards[npcUUID] or self._pendingSuccess[npcUUID] then
        self:Debug("目标复活，清理本次生命奖励记录，目标=" .. tostring(npcUUID))
    end
    self._deathRewards[npcUUID], self._pendingSuccess[npcUUID] = nil, nil
end

function XBuffScript7100546:CancelControl()
    if self._terminated or not self._active then return end
    self._active = false
    self._pendingSuccess = {}
    self:Debug("失去控制，停止回能监听，保留已奖励目标去重记录")
    Base.CancelControl(self)
end

function XBuffScript7100546:Terminate()
    if self._terminated then return end
    self._terminated = true
    self._active = false
    self:Debug("监听结束，注销死亡/复活/处决及词缀事件，不回收已获得的UT能量")
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRevive)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExecuteEnemySuccess)
    self._deathRewards, self._pendingSuccess = {}, {}
    Base.Terminate(self)
end

return XBuffScript7100546
