--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local FightBase = require("Common/XFightBase")
local CommanderLevelBase = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightLevelBase_Present")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XLevelScript100108Present : XFightBase
---@field _initialized boolean 指挥官关卡模块已初始化。
---@field _terminated boolean 关卡表现脚本已结束。
---@field _fightControlCenter XHaru2CommanderFightControlCenter
---@field _playerNpcContainer XPlayerNpcContainer
---@field _executionTerminated boolean
---@field _pbRecoverBrokenEvents table|false
---@field _pbRecoveryLockOwners table|false
---@field _pbRecoveryLockNpcMap table|false
---@field _pbDirectEndRecoveryActions table|false
local XLevelScript100108Present = XDlcScriptManager.RegLevelPresentScript(100108, "XLevelScript100108Present", FightBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COMMANDER_NPC_KIND = 7000
local BASE_ATTACK_ACTION_TYPE = CS.StatusSyncFight.ESwitchInActionType.BaseAttack
-- 控制中心只读取并持有配置，不修改内容；普通登场缺表时复用70102的指挥官普攻回归动作。
local COMMANDER_SWITCH_IN_CONFIG = { ActionID = 7000001, Distance = 0, Angle = 0, Type = 1 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XLevelScript100108Present:Ctor(proxy)
    CommanderLevelBase.Ctor(self, proxy)
    self._initialized = false
    self._terminated = false
end

-- 关卡代理不挂载NPC，不能调用角色基类的GetSelfNpcId和AI初始化。
function XLevelScript100108Present:_BaseInit()
    if self._initialized or self._terminated then
        return
    end
    self._uuid = 0
    self:InitLuaEvent()
end

---@param isGainControl boolean
function XLevelScript100108Present:ScriptInit(isGainControl)
    if self._initialized or self._terminated then
        return
    end
    self._initialized = true
    CommanderLevelBase.Init(self)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param deltaTime number
function XLevelScript100108Present:Update(deltaTime)
    if self._terminated then
        return
    end
    local center = self._fightControlCenter
    if not center._commanderInitialized then
        local proxy = self._proxy
        local controller = center:GetSwitchController()
        if not controller or not controller.Player or not controller.PlayerNpc then
            return
        end
        -- 固定回归本人指挥官，不把当前主控卡俄斯误配置成PT结束的回归目标。
        local commanderUUID = proxy:GetLocalPlayerSelfNpcId()
        if commanderUUID == 0 or not proxy:CheckNpc(commanderUUID) or proxy:GetNpcKind(commanderUUID) ~= COMMANDER_NPC_KIND then
            return
        end
        local commander = proxy.Level:GetActor(commanderUUID)
        if commander.IsDead or not center:IsNpcLoadCompleted(commander) then
            return
        end
        center._commanderInitialized = proxy:Haru2ConfigureCommanderPT(commanderUUID)
        if not center._commanderInitialized then
            return
        end
    end
    CommanderLevelBase.Update(self, deltaTime)
end

---@param eventType EWorldEvent
---@param eventArgs table
function XLevelScript100108Present:HandleEvent(eventType, eventArgs)
    if self._terminated then
        return
    end
    CommanderLevelBase.HandleEvent(self, eventType, eventArgs)
end

---@param eventType integer
---@param eventArgs table
function XLevelScript100108Present:HandleLuaEvent(eventType, eventArgs)
    if self._terminated then
        return
    end
    CommanderLevelBase.HandleLuaEvent(self, eventType, eventArgs)
end

function XLevelScript100108Present:Terminate()
    if self._terminated then
        return
    end
    self._terminated = true
    if not self._initialized then
        return
    end
    CommanderLevelBase.Terminate(self)
    FightBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
-- 与70102共用处决恢复和解锁实现；别名只写入本关注册类，不修改导入模块。
---@param owner string|table
XLevelScript100108Present.AcquireHaru2PBRecoveryLock = CommanderLevelBase.AcquireHaru2PBRecoveryLock

---@param owner string|table
XLevelScript100108Present.ReleaseHaru2PBRecoveryLock = CommanderLevelBase.ReleaseHaru2PBRecoveryLock

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param skillId integer
---@param targetNpcUUID integer
XLevelScript100108Present.OnCommanderExecutionActionCommitted = CommanderLevelBase.OnCommanderExecutionActionCommitted

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param skillId integer
---@param targetNpcUUID integer
XLevelScript100108Present.BeginHaru2PBRecoveryAction = CommanderLevelBase.BeginHaru2PBRecoveryAction

XLevelScript100108Present.PrepareHaru2PBRecoverBrokenEvents = CommanderLevelBase.PrepareHaru2PBRecoverBrokenEvents

---@param targetNpcUUID integer
---@return boolean
XLevelScript100108Present.RecoverHaru2PBActionTarget = CommanderLevelBase.RecoverHaru2PBActionTarget

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return table|nil
XLevelScript100108Present.GetHaru2PBRecoveryAction = CommanderLevelBase.GetHaru2PBRecoveryAction

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return boolean
XLevelScript100108Present.OnHaru2PBRecoverTargetKeyframe = CommanderLevelBase.OnHaru2PBRecoverTargetKeyframe

---@param launcherNpcUUID integer
---@param skillActionId integer
---@param castId integer
---@param skillId integer
---@return boolean
XLevelScript100108Present.OnHaru2PBUnlockKeyframe = CommanderLevelBase.OnHaru2PBUnlockKeyframe

---@param launcherNpcUUID integer
---@param skillActionId integer
---@return boolean
XLevelScript100108Present.OnHaru2PBRecoveryActionExit = CommanderLevelBase.OnHaru2PBRecoveryActionExit

XLevelScript100108Present.UpdateHaru2PBRecoveryActions = CommanderLevelBase.UpdateHaru2PBRecoveryActions

---@param launcherNpcUUID integer
---@return boolean
XLevelScript100108Present.OnHaru2PBRecoveryNpcDestroyed = CommanderLevelBase.OnHaru2PBRecoveryNpcDestroyed

---@param eventType integer
---@param eventArgs table
---@param targetType EScriptType
XLevelScript100108Present.DispatchLuaEvent = CommanderLevelBase.DispatchLuaEvent

-- 通用控制中心先读取已有登场表；只在指挥官普通登场缺少配置时使用此回调。
---@param npcUUID integer
---@param actionType ESwitchInActionType
---@return table|nil
function XLevelScript100108Present:GetCommanderSwitchInConfig(npcUUID, actionType)
    if actionType == BASE_ATTACK_ACTION_TYPE and self._proxy:GetNpcKind(npcUUID) == COMMANDER_NPC_KIND then
        return COMMANDER_SWITCH_IN_CONFIG
    end
end

return XLevelScript100108Present