--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local XFightControlCenter = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightControlCenter")
local XPlayerNpcContainer = require("Level/Common/XPlayerNpcContainer")
local Haru2FightControlCenter = require("Gameplay/Haru2Fight/XHaru2FightControlCenter")
local EGameplayTag = require("Enum/XGameplayTag")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XHaru2CommanderFightLevelBase_Present
---@field _proxy XDlcCSharpFuncs
---@field _fightControlCenter XHaru2CommanderFightControlCenter
---@field _playerNpcContainer XPlayerNpcContainer
---@field _executionTerminated boolean
---@field _pbRecoverBrokenEvents table|boolean 恢复事件委托缓存；false表示未初始化或已结束。
---@field _pbRecoveryLockOwners table|boolean 各动作独立持有的怪物快照。
---@field _pbRecoveryLockNpcMap table|boolean 怪物恢复锁计数与Buff归属。
---@field _pbDirectEndRecoveryActions table|boolean 各释放者当前处决动作记录。
---@field _knifeExecutionRecoveryOwners table<integer, XCharSir>|false 普通刀表现链独立持有的恢复锁；false表示关卡已结束。
local XHaru2CommanderFightLevelBase_Present = XClass(nil, "XHaru2CommanderFightLevelBase_Present")

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local EXECUTION_SCRIPT_TYPE = 11
local NORMAL_KNIFE_SKILL_ID = 7000111
local EXECUTION_TAG = EGameplayTag.Skill_Haru2_Type_PoiseBreakBoostEnd
local PB_RECOVER_TARGET_EVENT = "Haru2PoiseBreakRecoverTarget"
local PB_UNLOCK_EVENT = "Haru2PoiseBreakUnlock"

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XHaru2CommanderFightLevelBase_Present:Ctor(proxy)
    self._proxy = proxy
    self._fightControlCenter = XFightControlCenter.New(self)
    self._playerNpcContainer = XPlayerNpcContainer.New(self._proxy)
    self._executionTerminated = false
    self._pbRecoverBrokenEvents = false
    self._pbRecoveryLockOwners = {}
    self._pbRecoveryLockNpcMap = {}
    self._pbDirectEndRecoveryActions = {}
    self._knifeExecutionRecoveryOwners = {}
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---仅处理指挥官当前本地角色实际提交的处决动作，目标以动作事件为准。
---@param launcherNpcUUID integer
---@param skillActionId integer
---@param skillId integer
---@param targetNpcUUID integer
function XHaru2CommanderFightLevelBase_Present:OnCommanderExecutionActionCommitted(launcherNpcUUID, skillActionId, skillId, targetNpcUUID)
    if launcherNpcUUID ~= self._proxy:GetLocalPlayerNpcId() or targetNpcUUID == 0 or not self._proxy:CheckNpc(targetNpcUUID) then
        return
    end
    local npc = self._proxy.Level:GetActor(launcherNpcUUID)
    if npc == nil or npc.SkillComponentNew == nil then
        return
    end
    local found, skill = npc.SkillComponentNew:TryGetSkill(skillId)
    if not found or skill.Template.ScriptType ~= EXECUTION_SCRIPT_TYPE then
        return
    end
    -- 当前C#在第零帧以后发送指挥官动作通知；恢复、解锁帧事件应配置在非零时间。
    local tags = skill.Template.Tags
    for i = 0, tags.Count - 1 do
        if tags[i] == EXECUTION_TAG then
            if skillId == NORMAL_KNIFE_SKILL_ID and not self._knifeExecutionRecoveryOwners[launcherNpcUUID] then
                local commander = self._proxy:GetActorScriptObject(EScriptType.Npc, launcherNpcUUID, npc.Template.ScriptId)
                if commander and commander.GetKnifeExecutionPresentationCastId and commander:GetKnifeExecutionPresentationCastId() > 0 then
                    -- 先获取链锁，旧段退出与新段提交之间仍由同一持有者暂停自然恢复。
                    self._knifeExecutionRecoveryOwners[launcherNpcUUID] = commander
                    self:AcquireHaru2PBRecoveryLock(commander)
                end
            end
            self:BeginHaru2PBRecoveryAction(launcherNpcUUID, skillActionId, skillId, targetNpcUUID)
            return
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XHaru2CommanderFightLevelBase_Present:Init()
    --Haru2玩法生效期间常驻专属输入上下文，由玩法生命周期统一管理。
    if XMain.IsClient then
        self._proxy:SetHaru2EnhancedInputActive(true)
    end
    self._playerNpcContainer:Init(function(npcUUID, index)
        local npcObj = self._proxy:GetActorScriptObject(EScriptType.Npc, npcUUID, self._proxy:GetNpcTemplate(npcUUID).ScriptId)
        if npcObj and npcObj.LevelCreateCallBack then
            npcObj:LevelCreateCallBack()
        end
    end, nil)
    self._fightControlCenter:Init()
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.LevelDestroyNpc)
    -- 普通SendEvent由指挥官控制中心注册；这里复用同一关卡的事件入口。
end

---@param deltaTime number
function XHaru2CommanderFightLevelBase_Present:Update(deltaTime)
    if self._executionTerminated then
        return
    end
    self._fightControlCenter:Update(deltaTime)
    self:UpdateHaru2PBRecoveryActions()
    self:UpdateKnifeExecutionRecoveryChains()
end

---@param eventType EWorldEvent
---@param eventArgs table
function XHaru2CommanderFightLevelBase_Present:HandleEvent(eventType, eventArgs)
    if self._executionTerminated then
        return
    end
    self._playerNpcContainer:HandleEvent(eventType, eventArgs)
    self._fightControlCenter:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcCastActionAfter then
        self:OnCommanderExecutionActionCommitted(eventArgs.LauncherId, eventArgs.SkillActionId, eventArgs.SkillId, eventArgs.TargetId)
    elseif eventType == EWorldEvent.NpcExitAction then
        self:OnHaru2PBRecoveryActionExit(eventArgs.LauncherId, eventArgs.SkillActionId)
    elseif eventType == EWorldEvent.LevelDestroyNpc then
        self:ReleaseKnifeExecutionRecoveryChain(eventArgs.NpcId)
        self:OnHaru2PBRecoveryNpcDestroyed(eventArgs.NpcId)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
        if eventArgs.EventName == PB_RECOVER_TARGET_EVENT then
            self:OnHaru2PBRecoverTargetKeyframe(eventArgs.LauncherUUID, eventArgs.SkillActionId, eventArgs.SkillActionCastId, eventArgs.SkillId)
        elseif eventArgs.EventName == PB_UNLOCK_EVENT then
            if self:OnHaru2PBUnlockKeyframe(eventArgs.LauncherUUID, eventArgs.SkillActionId, eventArgs.SkillActionCastId, eventArgs.SkillId) then
                self:ReleaseKnifeExecutionRecoveryChain(eventArgs.LauncherUUID)
            end
        end
    end
end

---@param eventType integer
---@param eventArgs table
function XHaru2CommanderFightLevelBase_Present:HandleLuaEvent(eventType, eventArgs)
    self._fightControlCenter:HandleLuaEvent(eventType, eventArgs)
end

function XHaru2CommanderFightLevelBase_Present:Terminate()
    if self._executionTerminated then
        return
    end
    self._executionTerminated = true
    for owner in pairs(self._pbRecoveryLockOwners) do
        self:ReleaseHaru2PBRecoveryLock(owner)
    end
    self._knifeExecutionRecoveryOwners = false
    self._pbDirectEndRecoveryActions = false
    self._pbRecoveryLockOwners = false
    self._pbRecoveryLockNpcMap = false
    self._pbRecoverBrokenEvents = false
    self._fightControlCenter:Terminate()
    if XMain.IsClient then
        self._proxy:SetHaru2EnhancedInputActive(false)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param eventType integer
---@param eventArgs table
---@param targetType EScriptType
function XHaru2CommanderFightLevelBase_Present:DispatchLuaEvent(eventType, eventArgs, targetType)
    --由于lua事件不会发送给调用dispatch的proxy, 而子模块又和关卡脚本复用同一个proxy, 因此不得不在这里进行转发
    self._fightControlCenter:HandleLuaEvent(eventType, eventArgs)
    self._proxy:DispatchLuaEvent(targetType, eventType, eventArgs)
end

---只释放普通刀表现链的独立持有者，不改动当前动作与其他处决的恢复锁。
---@param launcherNpcUUID integer
function XHaru2CommanderFightLevelBase_Present:ReleaseKnifeExecutionRecoveryChain(launcherNpcUUID)
    local commander = self._knifeExecutionRecoveryOwners[launcherNpcUUID]
    if not commander then
        return
    end
    self._knifeExecutionRecoveryOwners[launcherNpcUUID] = nil
    self:ReleaseHaru2PBRecoveryLock(commander)
end

---失控、销毁或表现会话结束时兜底释放；内部换段不依赖当前Action是否仍在场。
function XHaru2CommanderFightLevelBase_Present:UpdateKnifeExecutionRecoveryChains()
    local controlNpcUUID = self._proxy:GetLocalPlayerNpcId()
    for launcherNpcUUID, commander in pairs(self._knifeExecutionRecoveryOwners) do
        if launcherNpcUUID ~= controlNpcUUID or not self._proxy:CheckNpc(launcherNpcUUID) or self._proxy:IsNpcDead(launcherNpcUUID)
            or commander:GetKnifeExecutionPresentationCastId() == 0 then
            self:ReleaseKnifeExecutionRecoveryChain(launcherNpcUUID)
        end
    end
end

-- 复用已有恢复实现；方法挂在本文件的类上，状态归当前指挥官关卡，导入模块保持只读。
---@param owner string|table
XHaru2CommanderFightLevelBase_Present.AcquireHaru2PBRecoveryLock = Haru2FightControlCenter.AcquireHaru2PBRecoveryLock

---@param owner string|table
XHaru2CommanderFightLevelBase_Present.ReleaseHaru2PBRecoveryLock = Haru2FightControlCenter.ReleaseHaru2PBRecoveryLock

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param skillId integer
---@param targetNpcUUID integer
XHaru2CommanderFightLevelBase_Present.BeginHaru2PBRecoveryAction = Haru2FightControlCenter.BeginHaru2PBRecoveryAction

XHaru2CommanderFightLevelBase_Present.PrepareHaru2PBRecoverBrokenEvents = Haru2FightControlCenter.PrepareHaru2PBRecoverBrokenEvents

---@param targetNpcUUID integer
---@return boolean
XHaru2CommanderFightLevelBase_Present.RecoverHaru2PBActionTarget = Haru2FightControlCenter.RecoverHaru2PBActionTarget

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return table|nil
XHaru2CommanderFightLevelBase_Present.GetHaru2PBRecoveryAction = Haru2FightControlCenter.GetHaru2PBRecoveryAction

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return boolean
XHaru2CommanderFightLevelBase_Present.OnHaru2PBRecoverTargetKeyframe = Haru2FightControlCenter.OnHaru2PBRecoverTargetKeyframe

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return boolean
XHaru2CommanderFightLevelBase_Present.OnHaru2PBUnlockKeyframe = Haru2FightControlCenter.OnHaru2PBUnlockKeyframe

---@param launcherNpcUUID integer
---@param skillActionId integer
---@return boolean
XHaru2CommanderFightLevelBase_Present.OnHaru2PBRecoveryActionExit = Haru2FightControlCenter.OnHaru2PBRecoveryActionExit

XHaru2CommanderFightLevelBase_Present.UpdateHaru2PBRecoveryActions = Haru2FightControlCenter.UpdateHaru2PBRecoveryActions

---@param npcUUID integer
---@return boolean
XHaru2CommanderFightLevelBase_Present.OnHaru2PBRecoveryNpcDestroyed = Haru2FightControlCenter.OnHaru2PBRecoveryNpcDestroyed

return XHaru2CommanderFightLevelBase_Present
