-- 指挥官巅峰甲效果7：本人击杀敌方怪物后，按主Buff等级额外回复UT能量。
-- 每级奖励点数为4、8、12；UT属性48每点按10000原始值换算，和角色原有击杀回能独立相加。
-- 只认本人真实击杀事件，过滤玩家与非敌方单位；同一目标同一条命只奖励一次，复活后可再次奖励。
local MAIN_BUFF_ID = 7100561
local UT_ENERGY_ATTR = ENpcAttrib.CustomEnergyGroup1 -- 属性48：指挥官UT能量。
local ENERGY_POINTS_BY_LEVEL = { 4, 8, 12 }
local ENERGY_PER_POINT = 10000
local ENABLE_DEBUG_LOG = true
local LEVEL_LOG_INTERVAL_SECONDS = 5

local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100561 = XDlcScriptManager.RegBuffScript(
    MAIN_BUFF_ID, "XBuffScript7100561", Base)

function XBuffScript7100561:Ctor()
    self._active = false
    self._terminated = false
    self._rewardedTargets = {}
end

function XBuffScript7100561:Debug(message)
    if ENABLE_DEBUG_LOG then
        XLog.Debug("[指挥官巅峰甲击杀回UT7100561] 角色=" .. tostring(self._uuid)
            .. "，Buff=" .. MAIN_BUFF_ID .. "，" .. message)
    end
end

function XBuffScript7100561:GetValidLevel()
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        return level
    end

    local now = self._proxy:GetFightTime()
    if not self._lastLevelLogTime or now - self._lastLevelLogTime >= LEVEL_LOG_INTERVAL_SECONDS then
        self._lastLevelLogTime = now
        self:Debug("等级校验失败，等级=" .. tostring(level) .. "，仅接受整数等级1至3")
    end
    return nil
end

function XBuffScript7100561:ScriptInit(isGainControl)
    if self._terminated then return end
    Base.ScriptInit(self, isGainControl)
    self._active = true
    self:Debug("击杀回能监听启用，等级=" .. tostring(self:GetValidLevel())
        .. "，UT属性=" .. tostring(UT_ENERGY_ATTR)
        .. "，获得控制=" .. tostring(isGainControl))
end

function XBuffScript7100561:InitEventCallBackRegister()
    if self._terminated then return end
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end

function XBuffScript7100561:IsEnabled()
    if not self._active or self._terminated or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF_ID) then
        return false
    end
    return self:GetValidLevel() ~= nil
end

function XBuffScript7100561:GetDeadEnemy(targetUUID)
    if not targetUUID or targetUUID == 0 or targetUUID == self._uuid
        or not self._proxy:CheckNpc(targetUUID) or not self._proxy:IsNpcDead(targetUUID) then
        return nil
    end

    local template = self._proxy:GetNpcTemplate(targetUUID)
    if not template or (template.Kind ~= ENpcKind.NormalMonster
        and template.Kind ~= ENpcKind.EliteMonster and template.Kind ~= ENpcKind.BossMonster) then
        return nil
    end

    local owner = self._proxy.Level:GetActor(self._uuid)
    local target = self._proxy.Level:GetActor(targetUUID)
    if not owner or not target
        or not CS.StatusSyncFight.XNpcUtility.CheckTargetType(
            owner, target, CS.StatusSyncFight.ENpcTargetType.Enemy) then
        return nil
    end
    return target
end

function XBuffScript7100561:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
    magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
        magicId, deathType, deathId, reviveType, reviveId)

    if not self:IsEnabled() or isPlayer or killerUUID ~= self._uuid then return end
    local target = self:GetDeadEnemy(npcUUID)
    if not target or self._rewardedTargets[npcUUID] == target then return end

    local level = self:GetValidLevel()
    if not level then return end

    local points = ENERGY_POINTS_BY_LEVEL[level]
    local rawValue = points * ENERGY_PER_POINT
    -- 先标记目标，再修改属性，防止同步事件回流导致同一条命重复发奖。
    self._rewardedTargets[npcUUID] = target
    local before = self._proxy:GetNpcAttribValue(self._uuid, UT_ENERGY_ATTR)
    self._proxy:ChangeAttribValue(self._uuid, UT_ENERGY_ATTR, rawValue, 0)
    local after = self._proxy:GetNpcAttribValue(self._uuid, UT_ENERGY_ATTR)
    self:Debug("确认本人击杀并追加UT能量，目标=" .. tostring(npcUUID)
        .. "，死亡Magic=" .. tostring(magicId) .. "，等级=" .. tostring(level)
        .. "，额外点数=" .. tostring(points) .. "，原始增加=" .. tostring(rawValue)
        .. "，结算前=" .. tostring(before) .. "，结算后=" .. tostring(after))
end

function XBuffScript7100561:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self._rewardedTargets[npcUUID] = nil
end

function XBuffScript7100561:CancelControl()
    if self._terminated or not self._active then return end
    self._active = false
    self:Debug("失去控制，暂停击杀回能监听；保留已奖励目标记录")
    Base.CancelControl(self)
end

function XBuffScript7100561:Terminate()
    if self._terminated then return end
    self._terminated = true
    self._active = false
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRevive)
    self:Debug("主Buff结束，注销击杀和复活监听")
    self._rewardedTargets = {}
    Base.Terminate(self)
end

return XBuffScript7100561
