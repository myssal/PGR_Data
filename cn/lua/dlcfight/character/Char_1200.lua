--v3
---@type XFightBase
local Base = require("Common/XFightBase")

---Relink-公共NPC脚本
---@class XChar1200 : XFightBase
---@field _isFullChainHyperComputeActive boolean 当前是否处于FullChain超算领域
---@field _twoChainSlowTargets number[] 本次TwoChain新增顿帧Buff的敌方NPC列表
local XChar1200 = XDlcScriptManager.RegCharScript(1200, "XChar1200", Base)

local FullChainFinalSkillBuffMagics = {
    1200011, -- FullChain field CD speed up
    1200012, -- FullChain field attack up
    1200013, -- FullChain field crit up
    1200014, -- FullChain field max value up
}
local FullChainFieldBuffKind = 12000
local FullChainFinalSkillActionId = 1200001
local FullChainFieldDebugScreenEffectMagic = 1200020
local FullChainParalysisBuffKind = 1200028
local TWO_CHAIN_SLOW_BUFF = 1200029
local FullChainFieldMissileLaunchId = 12000107
local FullChainFieldMissileId = 12000107
local FullChainFieldMissileLevel = 1
-- 对应C# EFullChainState.InHyperCompute。
local FULL_CHAIN_STATE_HYPER_COMPUTE = 3
-- 结算强退时移除终结伤害子弹、特写无敌和领域材质；已播放的碎镜特效及镜头自然结束。
local FULL_CHAIN_FINAL_MISSILE_ID = 12000109
local FULL_CHAIN_FORCE_END_BUFF_KIND_LIST = { 12001001, 1200022 }
local ipairs = ipairs

function XChar1200:Ctor(proxy)
    self._proxy = proxy
    self._twoChainSlowTargets = {}
    self._fullChainFinalSkillTarget = nil
    self._fullChainFieldMisUuid = nil
    self._isFullChainHyperComputeActive = false
    self._isFullChainFinalSkillActionActive = false
    self._isFullChainFinalSkillTimeStopped = false
end

---@param isGainControl boolean 是否因获得控制权而初始化
function XChar1200:ScriptInit(isGainControl)
    if not isGainControl then
        -- 公共Npc标记
        self._proxy:ApplyMagic(self._uuid, self._uuid, 1000510, 1)
    else
        -- 换主接管时恢复已有领域状态，确保结束事件能释放终结技；不重复触发领域增益或计时。
        self._isFullChainHyperComputeActive = false
        local context = self._proxy:GetFullChainContext()
        if context then
            self._isFullChainHyperComputeActive = context.GameplayActive and context.CurFullChainState:GetHashCode() == FULL_CHAIN_STATE_HYPER_COMPUTE
        end
    end
end

function XChar1200:Terminate()
    Base.Terminate(self)

    -- 公共NPC回收兜底：清掉领域增益、领域子弹和终结演出状态。
    self._isFullChainHyperComputeActive = false
    self:ClearFullChainFieldBuffs()
    self:FinishFullChainFinalSkillShow()
end

---@param dt number @ delta time
function XChar1200:Update(dt)
    Base.Update(self, dt)
end

---@param eventType number
---@param eventArgs userdata
function XChar1200:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar1200:InitEventCallBackRegister()
    --按需求解除注释进行注册
    --XLog.Warning("开始注册")

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)              -- OnNpcCastActionBeforeEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)               -- OnNpcCastActionAfterEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)                    -- OnNpcExitActionEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionByInputActionBefore) -- OnNpcCastActionByInputActionBeforeEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)      --OnNpcDodge
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)    -- OnNpcAddBuffEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff) -- OnNpcRemoveBuffEvent
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillStart)     --OnFullChainSkillStart
    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillEnd)       --OnFullChainSkillEnd
    self._proxy:RegisterEvent(EWorldEvent.FullChainStageEnd)       --OnFullChainStageEnd
    self._proxy:RegisterEvent(EWorldEvent.FullChainShowStart)
    self._proxy:RegisterEvent(EWorldEvent.CastTwoChainSkill)       --OnCastTwoChainSkill
    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcEnterOverDrive)
    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcWaitRevive)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)               -- OnMissileDeadEvent

    -- 同时兼容SendRange=All与Self：全局通道供各客户端Base处理碎镜，本体目标通道保留终结镜头和屏幕效果。
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterSyncCounterSuccess, self._uuid) -- OnNpcAfterSyncCounterSuccess

    self._proxy:RegisterLuaEvent(EFightLuaEvent.RelinkCounterSuccess)
    self._proxy:RegisterLuaEvent(EFightLuaEvent.RelinkCastCounterSkill)
    self._proxy:RegisterLuaEvent(EFightLuaEvent.RelinkMonsterCastPowerfulSkill)
    --XLog.Warning("Relink基类注册事件")
end

--region 事件回调

function XChar1200:OnFullChainSkillStart(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, curChainStartNpcId)
    --添加充能限制
    self._proxy:ApplyMagic(self._uuid, curChainStartNpcId, 1200008)

    local players = self._proxy:GetPlayerNpcList()
    for i, playerID in pairs(players) do
        if playerID == curChainStartNpcId then goto continue end
        --XLog.Warning("添加能量 " .. tostring(curChainStartNpcId) .. " " .. tostring(playerID))
        if self._proxy:CheckBuffByKind(playerID, 1200008) then goto continue end
        --XLog.Error("添加能量" .. playerID)
        self._proxy:ApplyMagic(self._uuid, playerID, 12000109)
        ::continue::
    end
end

function XChar1200:OnFullChainSkillEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel)
    --XLog.Warning("奥义连携结束" .. chainLevel)
end

-- TC结算：直接复用FC碎镜终结动作的演出和伤害。
function XChar1200:OnCastTwoChainSkill(chainLevel, chainNpcList)
    Base.OnCastTwoChainSkill(self, chainLevel, chainNpcList)
    if not self:CastFullChainFinalSkillAction() then
        return
    end

    -- TC碎屏起手只顿帧存活敌人，不加瘫痪；已有同类Buff不刷新，也不纳入本次清理。
    local targets = self._twoChainSlowTargets
    for _, npc in ipairs(self._proxy:GetNpcList()) do
        if self._proxy:CheckNpc(npc) and self._proxy:GetNpcCamp(npc) == ENpcCampType.Camp2
            and not self._proxy:IsNpcDead(npc) and not self._proxy:CheckBuffByKind(npc, TWO_CHAIN_SLOW_BUFF) then
            targets[#targets + 1] = npc
            self._proxy:ApplyMagic(self._uuid, npc, TWO_CHAIN_SLOW_BUFF, 1)
        end
    end
end

-- FullChain领域开始：事件负责领域真实生命周期；重连只恢复表现，不重复发放已同步的增益。
function XChar1200:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    if self._isFullChainHyperComputeActive then
        return
    end

    self._isFullChainHyperComputeActive = true
    self._isFullChainFinalSkillActionActive = false
    self._fullChainFinalSkillTarget = nil

    if not isResume then
        self:ApplyMagicsToAllPlayer(FullChainFinalSkillBuffMagics, 1)
        -- 调试FC领域特效：正常进入领域时给全部玩家触发1200020屏幕特效，重连不重复触发。
        self:ApplyMagicToAllPlayer(FullChainFieldDebugScreenEffectMagic, 1)
    end

    self:LaunchFullChainFieldMis()
end

-- 领域结束时清除全队增益；结算强制退出时由阶段结束事件清理演出，不再释放终结技。
---@param isForceEnd boolean 是否因结算直接退出领域
function XChar1200:OnFullChainHyperComputeEnd(isForceEnd)
    Base.OnFullChainHyperComputeEnd(self, isForceEnd)

    if not self._isFullChainHyperComputeActive then
        return
    end

    self._isFullChainHyperComputeActive = false
    self:ClearFullChainFieldBuffs()
    if not isForceEnd then
        self:CastFullChainFinalSkillAction()
    end
end

-- function XChar1200:OnFullChainStageEnd(gameplayActive, isInChain, chainRemainTime, chainNpc, chainLevel)
--     --XLog.Warning("奥义连携阶段结束" .. chainLevel)
--     self:ApplyMagicsToAllPlayer({12003002, 12002002, 12001002}, 100)
-- end

function XChar1200:OnFullChainShowStart(gameplayActive, chainNpcList, chainLevel)
    --给所有人加无敌
    self:ApplyMagicToAllPlayer(12001001,1)
end

---结束连携并解除充能限制；结算时停止后续伤害动作，保留独立播放的碎镜特效。
---@param gameplayActive boolean 是否开启玩法
---@param isInChain boolean 是否处于连携
---@param chainRemainTime number 连携剩余秒数
---@param chainNpcList table 连携角色 UUID 列表
---@param chainLevel number 连携等级
---@param isForceEnd boolean 是否因结算强制结束
function XChar1200:OnFullChainStageEnd(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, isForceEnd)
    Base.OnFullChainStageEnd(self, gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel, isForceEnd)
    --删除充能限制
    self:ApplyMagicToAllPlayer(1200009, 1)
    if isForceEnd then
        self._isFullChainHyperComputeActive = false
        self:ClearFullChainFieldBuffs()
        -- 先清理时停和动作标记，再停止后续伤害帧；独立播放的碎镜特效及镜头继续保留。
        self:FinishFullChainFinalSkillShow()
        self:ClearFullChainForceEndEffects()
        if self._proxy:CheckNpcCurrentAction(self._uuid, FullChainFinalSkillActionId) then
            self._proxy:AbortAction(self._uuid, true)
        end
    end
end

function XChar1200:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == 12001002 then
        self:ApplyMagicToAllPlayer(12001002, 1)
    end
    if buffId == 12000106 then
        self:ApplyMagicToAllPlayer(12000106, 1)
    end

    if buffId == 12000103 then
        self:ApplyMagicToAllPlayer(12000103, 1)
    end

    if buffId == 12000104 then
        self:ApplyMagicToAllPlayer(12000104, 1)
    end

    if buffId == 12000105 then
        self:ApplyMagicToAllPlayer(12000105, 1)
    end
end

function XChar1200:OnNpcAfterSyncCounterSuccess(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
end

-- 终结动作退出兜底：动作中断或未收到碎镜结束帧时也解除时停并清理演出。
function XChar1200:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillActionId ~= FullChainFinalSkillActionId
        or not self._isFullChainFinalSkillActionActive then
        return
    end

    self._isFullChainHyperComputeActive = false
    self:ClearFullChainFieldBuffs()
    self:FinishFullChainFinalSkillShow()
end

function XChar1200:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid then
        return
    end

    if eventName == "FullChainTheEndBegins" then
        -- 屏幕特效由各客户端的本地角色在XRelinkCharBase中自行播放。
        self._fullChainFinalSkillTarget = nil
        return
    end

    if eventName == "FullChainMirrorBreak" and skillActionId == FullChainFinalSkillActionId then
        -- 碎镜开始：清理领域和瘫痪后开启时停，保留动作状态以供结束帧或中断收尾。
        self:DestroyFullChainFieldMis()
        self:ClearFullChainParalysisBuffs()
        if not self._isFullChainFinalSkillTimeStopped then
            self._isFullChainFinalSkillTimeStopped = true
            self._proxy:SetFightPerformTimeScale(0, 0, 0, false, { self._uuid })
        end
        return
    end

    if eventName == "FullChainMirrorEnd" and skillActionId == FullChainFinalSkillActionId then
        self:FinishFullChainFinalSkillShow()
    end
end

-- FC领域子弹自然死亡时清掉记录，避免残留UUID被误销毁。
function XChar1200:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)

    if missileUUID == self._fullChainFieldMisUuid then
        self._fullChainFieldMisUuid = nil
    end
end
--endregion

--region 效果相关封装
-- 对应FullChain领域开始/重连恢复：移除旧领域子弹后重新创建，并记录本轮UUID。
function XChar1200:LaunchFullChainFieldMis()
    self:DestroyFullChainFieldMis()

    local suc, missileUuid = self._proxy:LaunchMissile(self._uuid, self._uuid, FullChainFieldMissileLaunchId,
        FullChainFieldMissileId, FullChainFieldMissileLevel)
    if suc and missileUuid then
        self._fullChainFieldMisUuid = missileUuid
    end
end

-- 对应FullChain碎镜/异常收尾：优先销毁记录UUID，并按模板清理重连或记录丢失的12000107领域子弹。
function XChar1200:DestroyFullChainFieldMis()
    if self._fullChainFieldMisUuid then
        self._proxy:DestroyMissileByUUID(self._fullChainFieldMisUuid)
        self._fullChainFieldMisUuid = nil
    end

    self._proxy:RemoveCurrentNpcMissileByTemplateId(FullChainFieldMissileId)
end

-- 对应FullChain领域结束/脚本回收：按共享Kind 12000移除全队四项领域增益。
function XChar1200:ClearFullChainFieldBuffs()
    for _, player in ipairs(self._proxy:GetPlayerNpcList()) do
        if self._proxy:CheckNpc(player) then
            self._proxy:RemoveBuff(player, FullChainFieldBuffKind)
        end
    end
end

-- 对应FullChain碎镜/异常收尾：移除所有受影响Npc的瘫痪，确保终结伤害结算前恢复受击。
function XChar1200:ClearFullChainParalysisBuffs()
    for _, npc in ipairs(self._proxy:GetNpcList()) do
        if self._proxy:CheckNpc(npc) and self._proxy:CheckBuffByKind(npc, FullChainParalysisBuffKind) then
            self._proxy:RemoveBuff(npc, FullChainParalysisBuffKind)
        end
    end
end

-- 对应FullChain碎镜结束/动作退出/脚本回收：恢复时间缩放并清理领域和终结缓存。
function XChar1200:FinishFullChainFinalSkillShow()
    -- TC碎屏播完、中断或强退时解除本轮敌方顿帧，不改敌人原本的动作和速率。
    local targets = self._twoChainSlowTargets
    for i = #targets, 1, -1 do
        local npc = targets[i]
        targets[i] = nil
        if self._proxy:CheckNpc(npc) then
            self._proxy:RemoveBuff(npc, TWO_CHAIN_SLOW_BUFF)
        end
    end

    -- 碎镜结束、动作中断或脚本回收：立即解除本次演出时停，并移除公共NPC白名单。
    if self._isFullChainFinalSkillTimeStopped then
        self._isFullChainFinalSkillTimeStopped = false
        self._proxy:SetFightPerformTimeScale(1, 0, 0, false)
        self._proxy:SetFightPerformTimeScaleInfluence(1, self._uuid)
    end
    self:DestroyFullChainFieldMis()
    self:ClearFullChainParalysisBuffs()
    self._isFullChainFinalSkillActionActive = false
    self._fullChainFinalSkillTarget = nil
end

---清除强退后尚存的终结伤害子弹与领域 Buff，碎镜特效及镜头按原生命周期结束。
function XChar1200:ClearFullChainForceEndEffects()
    self._proxy:RemoveCurrentNpcMissileByTemplateId(FULL_CHAIN_FINAL_MISSILE_ID)
    for _, npc in ipairs(self._proxy:GetNpcList()) do
        if self._proxy:CheckNpc(npc) then
            for _, buffKind in ipairs(FULL_CHAIN_FORCE_END_BUFF_KIND_LIST) do
                self._proxy:RemoveBuff(npc, buffKind)
            end
        end
    end
end

function XChar1200:ApplyMagicToTarget(targetId, magicId, level)
    if targetId == nil or not self._proxy:CheckNpc(targetId) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, targetId, magicId, level)
end

function XChar1200:ApplyMagicToAllPlayer(magicId, level)
    for i, player in ipairs(self._proxy:GetPlayerNpcList()) do
        self:ApplyMagicToTarget(player, magicId, level)
    end
end

function XChar1200:ApplyMagicsToAllPlayer(magicIds, level)
    for i, player in ipairs(self._proxy:GetPlayerNpcList()) do
        for j, magicId in ipairs(magicIds) do
            self:ApplyMagicToTarget(player, magicId, level)
        end
    end
end

---@return boolean 是否成功释放碎镜终结动作
function XChar1200:CastFullChainFinalSkillAction()
    -- TC结算或FullChain领域结束：重新搜索目标并释放终结动作，碎镜帧负责最终表现收尾。
    self._fullChainFinalSkillTarget = nil
    self._isFullChainFinalSkillActionActive = false

    if not self._proxy:CheckNpc(self._uuid) then
        self:FinishFullChainFinalSkillShow()
        return false
    end

    local targetNpc = self._proxy:SearchNpc(self._uuid, ENpcCampType.Camp2, 4, 999, -1)
    if (targetNpc == 0) or (not targetNpc) then
        XLog.Warning("无目标释放爆炸")
        self._isFullChainFinalSkillActionActive = true
        return self._proxy:CastAction(self._uuid, FullChainFinalSkillActionId)
    end

    local targetPos = self._proxy:GetNpcPosition(targetNpc)
    XLog.Warning("有目标释放爆炸")
    self._fullChainFinalSkillTarget = targetNpc
    self._isFullChainFinalSkillActionActive = true
    return self._proxy:CastActionToPosition(self._uuid, FullChainFinalSkillActionId, targetPos)
end
--endregion

return XChar1200
