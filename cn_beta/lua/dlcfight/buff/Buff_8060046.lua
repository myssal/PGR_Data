--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060046 : XBuffBase
---@field _odUpdatePending boolean 是否等待进入OD或补满OD能量
local BuffScript = XDlcScriptManager.RegBuffScript(8060046, "XBuffScript8060046", BuffBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local OD_ATTRIB = 89
local OD_STATE = ENpcOverDriveState.OverDrive
local BREAK_STATE = ENpcOverDriveState.Break
local ENTER_OD_MAGIC_ID = 1000464 -- 真正切换到OD状态，不依赖AI推进或OD吼叫
local FILL_OD_MAGIC_ID = 100047300 -- 直接设置OD能量为上限
local UNLOCK_OD_MAGIC_ID = 1000466 -- 移除技能保护使用的通用锁OD Buff
local EXIT_OD_MAGIC_ID = 802001400 -- 直接扣除OD上限的100%，不经过伤害换算
local TRAINING_WHITE_DRAGON_ID = 8012
local TRAINING_AI_BUFF_ID = 9012001

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._odUpdatePending = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 进入OD可能触发角色脚本添加Buff，延后至第一帧，避开Buff初始化过程。
    self._odUpdatePending = true
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@return nil
function BuffScript:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterNpcEnergyChangeEventByAttribOptimise(self._uuid, OD_ATTRIB)
    -- 结束通知通过全局通道派发，回调中再过滤目标。
    self._proxy:RegisterEvent(EWorldEvent.NpcODExitBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

---@param casterNpcUUID number Buff发起者UUID
---@param npcUUID number Buff目标UUID
---@param buffId number Buff配置ID
---@param buffKinds table Buff类型列表
---@param buffUUId number Buff实例UUID
---@return nil
function BuffScript:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    BuffBase.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID == self._uuid and buffId == TRAINING_AI_BUFF_ID then
        -- 开启动作时补检查一次，兼容Break结束通知曾被漏掉的情况。
        self._odUpdatePending = true
    end
end

---@param npcUUID number 能量发生变化的Npc UUID
---@param attribId number 能量属性枚举值
---@param delta number 本次实际变化量
---@return nil
function BuffScript:OnNpcEnergyChange(npcUUID, attribId, delta)
    BuffBase.OnNpcEnergyChange(self, npcUUID, attribId, delta)
    if npcUUID ~= self._uuid or attribId ~= OD_ATTRIB or delta >= 0 then
        return
    end

    -- 同一帧的OD消耗合并补满；已进入Break时等待正常结束。
    self._odUpdatePending = true
end

---@param targetUUID number 退出Break的Npc UUID
---@return nil
function BuffScript:OnNpcODExitBreakAfter(targetUUID)
    BuffBase.OnNpcODExitBreakAfter(self, targetUUID)
    if targetUUID == self._uuid then
        -- 结束通知只安排更新，下一帧再进入OD，避免在事件派发期间切换状态。
        self._odUpdatePending = true
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._odUpdatePending then
        return
    end

    self._odUpdatePending = false
    if self._proxy:IsNpcDead(self._uuid) then
        return
    end

    local state = self._proxy:GetNpcOverDriveState(self._uuid)
    -- 保留正常的Break结束通知，让角色脚本退出Break并完成清理。
    if state == BREAK_STATE then
        return
    end

    -- 底层Break已经结束后，再清理白龙脚本遗留的Break状态。
    if not self:RecoverWhiteDragonBreak() then
        return
    end

    if state ~= OD_STATE then
        self._proxy:SetNpcOverDriveActive(self._uuid, true)
        self._proxy:ApplyMagic(self._uuid, self._uuid, ENTER_OD_MAGIC_ID, 1)
        return
    end

    local energy = self._proxy:GetNpcAttribValueOptimise(self._uuid, OD_ATTRIB)
    local maxEnergy = self._proxy:GetNpcAttribMaxValueOptimise(self._uuid, OD_ATTRIB)
    if energy < maxEnergy then
        self._proxy:ApplyMagic(self._uuid, self._uuid, FILL_OD_MAGIC_ID, 1)
    end
end

---@param eventType number 世界事件类型
---@param eventArgs table 世界事件参数
---@return nil
function BuffScript:HandleEvent(eventType, eventArgs)
    BuffBase.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function BuffScript:Terminate()
    self._odUpdatePending = false
    BuffBase.Terminate(self)
    -- 销毁怪物时不播放Break流程。
    if not self._proxy:CheckActorExist(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    if self._proxy:GetNpcOverDriveState(self._uuid) == BREAK_STATE then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, UNLOCK_OD_MAGIC_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, EXIT_OD_MAGIC_ID, 1)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean 是否可以继续进入OD或补满能量
function BuffScript:RecoverWhiteDragonBreak()
    if self._proxy:GetNpcTemplate(self._uuid).Id ~= TRAINING_WHITE_DRAGON_ID then
        return true
    end

    local character = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, TRAINING_WHITE_DRAGON_ID)
    if not character then
        XLog.Error("[8060046] 无法获取训练白龙脚本，不能恢复Break状态，uuid=" .. self._uuid)
        return false
    end

    local fightSM = character._fightSM
    local fightState = fightSM:GetCurStateId()
    if fightState ~= character.EFightState.ODBreakStart and fightState ~= character.EFightState.ODBreaking then
        return true
    end

    -- 已收到结束通知时不重复恢复部位；漏通知时补走白龙原有回调。
    local exitBreakTrigger = character._fightSMTriggers.exitBreak
    if not fightSM:CheckTrigger(exitBreakTrigger) then
        character:OnNpcODExitBreakAfter(self._uuid)
    end

    -- 防止换端尚未完成的动作恢复在下一帧重新播放Break。
    local recoverAction = character._gainControlActionToCast
    if recoverAction == character._odBreakEnterSkill or recoverAction == character._odBreakLoopSkill then
        character._gainControlActionToCast = false
        character._isGainControlFullyHandled = true
    end

    -- ChangeState会执行原有起身、解锁及技能轴恢复，不依赖AI开关推进。
    fightSM:ChangeState(character.EFightState.Normal)
    fightSM:ResetTrigger(exitBreakTrigger)
    if IsDebug then
        XLog.Warning("[8060046] 底层Break已结束，完成白龙Break退出清理，uuid=" .. self._uuid .. "，原战斗状态=" .. fightState)
    end
    return true
end

return BuffScript
