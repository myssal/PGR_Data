--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/Char_8005")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---训练白龙（难度5）。
---@class XChar8012 : XFightBase
---@field _wrestle2Id number
---@field _useTrainingAIBuff boolean
---@field _trainingAIActive boolean
---@field _isChasing boolean
---@field _curChasingTarUUID number|false
local XChar8012 = XDlcScriptManager.RegCharScript(8012, "XChar8012", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TRAINING_AI_BUFF_ID = 9012001
local TRAINING_LOCK_LIFE_MAGIC_ID = 1000446

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---初始化完整白龙行为；训练场以系统AI Buff决定初始开关，换主控时保留基类的机制暂停。
---@param isGainControl boolean
---@return nil
function XChar8012:ScriptInit(isGainControl)
    self._wrestle2Id = 800502
    local levelId = self._proxy:GetCurrentLevelId()
    self._useTrainingAIBuff = levelId == 9012 or levelId == 90008
    self._trainingAIActive = self._useTrainingAIBuff and self._proxy:CheckBuffByKind(self._uuid, TRAINING_AI_BUFF_ID)
    Base.ScriptInit(self, isGainControl)

    if self._useTrainingAIBuff and (not isGainControl or not self._trainingAIActive) then
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, self._trainingAIActive)
    end

    -- 训练白龙关闭软狂暴，暴怒设置由程序管理。
    self._enableSoftFury = false
    self._softFuryTime = 480

    -- DPS检测护盾值Magic。
    self._ultraDpsCheckProtectorMagic = 8005571
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---保留基类Buff响应；自身获得系统AI Buff时直接开启训练白龙AI。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8012:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if self._useTrainingAIBuff and npcUUID == self._uuid and buffId == TRAINING_AI_BUFF_ID then
        self._trainingAIActive = true
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, true)
    end
end

---保留基类Buff响应；自身移除系统AI Buff时关闭AI、立即停止跟随，并清除追逐目标与注视状态。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
---@return nil
function XChar8012:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if self._useTrainingAIBuff and npcUUID == self._uuid and buffId == TRAINING_AI_BUFF_ID then
        self._trainingAIActive = false
        self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
        self._proxy:SetNpcStopFollow(self._uuid)
        self._proxy:DisableNpcLookAt(self._uuid)
        self._isChasing = false
        self._curChasingTarUUID = false
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---沿用基类更新，训练场AI许可在基类AI分支前校准。
---@param dt number
---@return nil
function XChar8012:Update(dt)
    Base.Update(self, dt)
end

---沿用基类事件分发及白龙机制响应。
---@param eventType number
---@param eventArgs userdata
---@return nil
function XChar8012:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

---训练场忽略旧AI开关通讯，其他关卡保留；白龙入场等其他Lua事件继续交给基类。
---@param eventType number
---@param eventArgs table
---@return nil
function XChar8012:HandleLuaEvent(eventType, eventArgs)
    if self._useTrainingAIBuff and eventType == EFightLuaEvent.RelinkSetAIActivate then
        return
    end
    Base.HandleLuaEvent(self, eventType, eventArgs)
end

---沿用基类清理，回收白龙黑板及Lua事件。
---@return nil
function XChar8012:Terminate()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---沿用基类完整事件注册，包含AI Buff添加与移除事件。
---@return nil
function XChar8012:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
end

---初始化白龙完整战斗技能轴，训练场木桩状态由系统AI Buff控制。
---@return nil
function XChar8012:InitCoreCombatSkillCastSystem()
    Base.InitCoreCombatSkillCastSystem(self)
end

---延迟任务正常执行后校准训练AI；关闭行动时仅推进Break倒地与起身，有Buff时保留基类机制暂停。
---@param dt number
---@return nil
function XChar8012:UpdateDelayCallSystem(dt)
    Base.UpdateDelayCallSystem(self, dt)
    if self._useTrainingAIBuff and not self._trainingAIActive then
        if self._bb:GetSyncVarLocal(self._syncKeys.isAiActivated) then
            self._bb:SetSyncVar(self._syncKeys.isAiActivated, false)
        end

        -- 基类关闭AI后不更新状态机，训练木桩仍须完成倒地循环和退出起身。
        local fightState = self._fightSM:GetCurStateId()
        if fightState == Base.EFightState.ODBreakStart or fightState == Base.EFightState.ODBreaking then
            self._fightSM:Update(dt)
        end
    end
end

---训练场锁血由关卡添加并持续保留，跳过按动作清理锁血；其他保护效果及非训练关沿用基类。
---@param curActionId number
---@param buffTemplateId number
---@param removeBuffTemplateId number
---@param actionIds number[]
---@param onlyCareRemove boolean
---@return nil
function XChar8012:ProtectComboSkill(curActionId, buffTemplateId, removeBuffTemplateId, actionIds, onlyCareRemove)
    if self._useTrainingAIBuff and buffTemplateId == TRAINING_LOCK_LIFE_MAGIC_ID then
        return
    end
    Base.ProtectComboSkill(self, curActionId, buffTemplateId, removeBuffTemplateId, actionIds, onlyCareRemove)
end

---训练场技能及角力结束时保留锁血，其他战斗状态正常解锁；非训练关沿用基类。
---@param overDrive boolean
---@param tenaBreak boolean
---@param tenaChange boolean
---@param ultraHit boolean
---@param health boolean
---@param additionHit boolean
---@return nil
function XChar8012:UnlockGameplayState(overDrive, tenaBreak, tenaChange, ultraHit, health, additionHit)
    if self._useTrainingAIBuff then
        health = false
    end
    Base.UnlockGameplayState(self, overDrive, tenaBreak, tenaChange, ultraHit, health, additionHit)
end

return XChar8012
