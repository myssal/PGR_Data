--v2
-- @resource-collect magic 7100518 1
-- @resource-collect reviewed 2b2358e7f767305d73a237c21d7671e20a76fad2b357ffb9597cbb2698e462c8
-- 枪4解锁：本人用枪击杀或枪处决敌人，固定回复10点红球；只接受NpcDie真实死亡结果。
-- 枪伤害Magic在Ctor中集中维护；7100138是格挡追击普攻、7100145是红球打断，均不属于枪。
-- 7100518是瞬时属性49回能Magic，源表三级统一10点；按主Buff当前等级1至3执行，不使用7100519或随机。
-- 流程：死亡事件确认本人、敌方怪物、枪死亡Magic -> 先消费本次生命资格 -> ApplyMagic7100518。
-- 不监听普通伤害和破韧发奖，不以最后一次枪命中、当前动作或未知死亡Magic推测击杀归属。
-- 去重保存在本人Npc正式同步黑板，键=1710517000+目标UUID，值为0未消费或1已消费；不随主Buff移除清空。
-- 目标真实复活或下一次NpcGoingDie仍处于存活状态时重新开放；控制权接管、重加Buff不清旧死亡资格。
-- 当前NpcCampRelationship.tab没有关系覆盖项，敌我按正式默认的阵营位掩码判定；若以后新增跨阵营友军关系，需程序开放关系查询再接入。
-- 正式死亡事件没有生命代次/序号；旧死亡通知跨复活后迟到到下一次死亡的极端乱序，现有接口不能彻底区分。
-- 所有参数和实例缓存放Ctor，遵守官方指南文件作用域仅模块要求；调试开关在Ctor缓存，不创建自定义日志包装。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100517 : XBuffBase
---@field _gunDamageMagics table<number, boolean> 枪伤害Magic编号字典
---@field _rewardedTargets table<number, boolean> 本实例已消费的目标UUID字典
---@field _rewardMagicId number 固定红球回能Magic
---@field _rewardBBKeyBase number 本人黑板中按目标UUID划分的键前缀
---@field _maxTargetUUID number 黑板键保持Int32合法的目标上限
---@field _isDebug boolean 缓存调试开关
---@field _isActive boolean 当前脚本是否拥有有效控制权
---@field _isTerminated boolean 是否已结束
local XBuffScript7100517 = XDlcScriptManager.RegBuffScript(7100517, "XBuffScript7100517", Base)
--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs 战斗代理
function XBuffScript7100517:Ctor(proxy)
    self._proxy = proxy
    self._rewardMagicId = 7100518
    self._rewardBBKeyBase = 1710517000
    self._maxTargetUUID = 436966647
    self._isDebug = XMain.IsDebug
    self._isActive = false
    self._isTerminated = false
    self._rewardedTargets = {}
    self._gunDamageMagics = {
        [7100129] = true, -- 普通射击。
        [7100130] = true, -- 基础强化子弹普通命中。
        [7100131] = true, -- 基础强化子弹精准命中。
        [7100132] = true, -- Ω强化子弹普通命中。
        [7100133] = true, -- Ω强化子弹精准命中。
        [7100134] = true, -- 信标强化子弹普通命中。
        [7100135] = true, -- 信标强化子弹精准命中。
        [7100136] = true, -- 精准射击枪处决。
        [7100137] = true, -- 一闪射击处决，含523快速狙杀死亡Magic。
        [7100139] = true, -- Ω强化冲击子弹普通命中。
        [7100140] = true, -- Ω强化冲击子弹精准命中。
        [7100141] = true, -- Ω强化冲击子弹爆炸伤害。
        [7100142] = true, -- 信标强化冲击子弹普通命中。
        [7100143] = true, -- 信标强化冲击子弹精准命中。
        [7100144] = true, -- 信标强化冲击子弹爆炸伤害。
        [7100146] = true, -- 蓝球破除闪避额外伤害。
        [7100147] = true, -- 精准蓝球破除闪避额外伤害。
        [7100581] = true, -- 523快速强化射击正式子弹伤害。
    }
end

---@param isGainControl boolean 是否接管控制权
function XBuffScript7100517:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._isTerminated then
        return
    end
    self._isActive = true
    if self._isDebug then
        XLog.Debug("[指挥官枪击杀回红能517] 监听启用，角色=" .. tostring(self._uuid) .. "，主Buff=7100517，回能Magic=7100518，获得控制=" .. tostring(isGainControl))
    end
end

function XBuffScript7100517:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    if self._isTerminated then
        return
    end
    self._proxy:RegisterEvent(EWorldEvent.NpcGoingDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end
--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param npcUUID number 目标UUID
---@param npcPlaceId number 放置ID
---@param npcKind number 目标种类
---@param isPlayer boolean 是否玩家
---@param killerUUID number 实际击杀者UUID
---@param magicId number 当前死亡Magic
---@param deathType number 死亡类型
---@param deathId number 死亡配置ID
---@param reviveType number 复活类型
---@param reviveId number 复活配置ID
function XBuffScript7100517:OnNpcGoingDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcGoingDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    -- 该正式事件在DoDie切入Dying前发出；只重新开放已消费旧生命的记录，不在这里发奖。
    self:ReopenLivingTarget(npcUUID)
end

---@param npcUUID number 真正死亡的目标UUID
---@param npcPlaceId number 放置ID
---@param npcKind number 目标种类
---@param isPlayer boolean 是否玩家
---@param killerUUID number 实际击杀者UUID
---@param magicId number 本次死亡实际Magic
---@param deathType number 死亡类型
---@param deathId number 死亡配置ID
---@param reviveType number 复活类型
---@param reviveId number 复活配置ID
function XBuffScript7100517:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    if not self._isActive or self._isTerminated or killerUUID ~= self._uuid or isPlayer or npcUUID == self._uuid then
        return
    end
    if npcUUID == nil or npcUUID <= 0 or npcUUID > self._maxTargetUUID or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) or not self._proxy:CheckBuffByKind(self._uuid, 7100517)
        or not self._proxy:CheckNpc(npcUUID) or not self._proxy:IsNpcDead(npcUUID) then
        return
    end
    if npcKind ~= ENpcKind.NormalMonster and npcKind ~= ENpcKind.EliteMonster and npcKind ~= ENpcKind.BossMonster then
        return
    end
    -- 与正式默认Enemy规则一致：两个阵营掩码无交集。0阵营拒绝，避免未知阵营被当作敌人。
    local ownerCamp = self._proxy:GetNpcCamp(self._uuid)
    local targetCamp = self._proxy:GetNpcCamp(npcUUID)
    if ownerCamp == 0 or targetCamp == 0 or (ownerCamp & targetCamp) ~= 0 then
        return
    end
    if not self._gunDamageMagics[magicId] then
        if self._isDebug then
            XLog.Debug("[指挥官枪击杀回红能517] 不发奖：死亡Magic不是枪或未知，角色=" .. self._uuid .. "，目标=" .. npcUUID .. "，死亡Magic=" .. tostring(magicId))
        end
        return
    end
    if self._rewardedTargets[npcUUID] then
        return
    end
    local rewardKey = self._rewardBBKeyBase + npcUUID
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, rewardKey)
    local hasReward, rewardState = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, rewardKey)
    if hasReward and rewardState ~= 0 then
        self._rewardedTargets[npcUUID] = true
        return
    end
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level < 1 or level > 3 or level % 1 ~= 0 then
        XLog.Error("[指挥官枪击杀回红能517] 不发奖：等级必须为整数1至3，角色=" .. self._uuid .. "，目标=" .. npcUUID .. "，死亡Magic=" .. tostring(magicId) .. "，等级=" .. tostring(level))
        return
    end
    -- 本人黑板写入本端立即可见；先消费，抵御ApplyMagic同步回流、满能量后重放及重复Buff实例。
    self._rewardedTargets[npcUUID] = true
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, rewardKey, 1)
    local beforeEnergy = 0
    if self._isDebug then
        beforeEnergy = self._proxy:GetNpcAttribValue(self._uuid, 49)
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._rewardMagicId, level, 0, 0)
    if self._isDebug then
        local afterEnergy = self._proxy:GetNpcAttribValue(self._uuid, 49)
        XLog.Debug("[指挥官枪击杀回红能517] 真实枪死亡固定回红能，角色=" .. self._uuid .. "，目标=" .. npcUUID .. "，死亡Magic=" .. magicId .. "，回能Magic=" .. self._rewardMagicId .. "，等级=" .. level
            .. "，配置回复=10点，红能前=" .. beforeEnergy .. "，红能后=" .. afterEnergy)
    end
end

---@param npcUUID number 复活目标UUID
---@param npcPlaceId number 放置ID
---@param npcKind number 目标种类
---@param isPlayer boolean 是否玩家
function XBuffScript7100517:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self:ReopenLivingTarget(npcUUID)
end
--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript7100517:CancelControl()
    self._isActive = false
    Base.CancelControl(self)
    if self._isDebug then
        XLog.Debug("[指挥官枪击杀回红能517] 失去控制，保留旧死亡消费记录，角色=" .. tostring(self._uuid))
    end
end

function XBuffScript7100517:Terminate()
    self._isActive = false
    self._isTerminated = true
    self._proxy:UnregisterEvent(EWorldEvent.NpcGoingDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    self._proxy:UnregisterEvent(EWorldEvent.NpcRevive)
    -- 本人黑板的消费凭据留到下一次真实生命开放，不因主Buff卸载删除。
    Base.Terminate(self)
end
--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param targetUUID number 已复活或下一次死亡开始前仍存活的目标UUID
function XBuffScript7100517:ReopenLivingTarget(targetUUID)
    if not self._isActive or self._isTerminated or targetUUID == nil or targetUUID <= 0 or targetUUID > self._maxTargetUUID or targetUUID == self._uuid
        or not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        return
    end
    local rewardKey = self._rewardBBKeyBase + targetUUID
    local hasReward, rewardState = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, rewardKey)
    if not self._rewardedTargets[targetUUID] and (not hasReward or rewardState == 0) then
        return
    end
    self._rewardedTargets[targetUUID] = nil
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, rewardKey)
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, rewardKey, 0)
    if self._isDebug then
        XLog.Debug("[指挥官枪击杀回红能517] 目标新生命开放，角色=" .. self._uuid .. "，目标=" .. targetUUID .. "，主Buff=7100517")
    end
end

return XBuffScript7100517
