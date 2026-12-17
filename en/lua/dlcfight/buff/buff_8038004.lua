--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8038004 : XBuffBase
---@field _combatUiDisabled boolean 是否持有战斗操作UI的禁用状态
---@field _inputManager StatusSyncFight.XInputManager|false 本Buff持有输入禁用计数的客户端输入管理器
---@field private _managedThrow boolean 是否由8031血球投技添加，其他用途保留原持续时间
---@field private _extendPending boolean 是否等待Buff入表后延长异常兜底寿命
---@field private _releasePending boolean 是否已收到原有血球解除通知
local BuffScript = XDlcScriptManager.RegBuffScript(8038004, "XBuffScript8038004", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local UI_CONTROL_SOURCE_NPC = 32
local UI_STATE_SHOW = 1
local UI_STATE_DISABLE = 3
local THROW_ACTION_IDS = {
    [8031014] = true,
    [8031015] = true,
    [8031016] = true,
    [8031017] = true,
}
local THROW_MARKER_BUFF_ID = 8031006
local ORB_BUFF_ID = 8031076
-- 原有下沉3秒后血球最多持续10秒；禁操作寿命由2秒延长至14秒，正常仍由释放命中或血球结束提前解除。
local THROW_TIMEOUT_EXTENSION = 12
local BUFF_TIME_VALUE_TYPE = 0
local BUFF_TIME_VALUE_REF = 0
local COMBAT_UI_TYPES = {
    EFightUiType.Haru2Control,
    EFightUiType.Haru2MainLineControl,
    EFightUiType.Haru2Joystick,
    EFightUiType.Haru2Portrait,
    EFightUiType.Haru2PTPanel,
    EFightUiType.Wrestle2PowerClash,
    EFightUiType.CommonControl,
    EFightUiType.CommonJoystick,
    EFightUiType.RelinkControl,
    EFightUiType.UiFightControlDLC,
    EFightUiType.UiFightRelinkControl,
    EFightUiType.CustomInteractButton,
}
-- 移动、跳跃、跑步和走路由SetPlayerForbidControlInput统一处理，不在此重复计数。
local COMBAT_INPUT_KEYS = {
    ENpcOperationKey.Attack,
    ENpcOperationKey.Dodge,
    ENpcOperationKey.ExSkill,
    ENpcOperationKey.Red,
    ENpcOperationKey.Yellow,
    ENpcOperationKey.Blue,
    ENpcOperationKey.Focus,
    ENpcOperationKey.Item1,
    ENpcOperationKey.Item2,
    ENpcOperationKey.Item3,
    ENpcOperationKey.Item4,
    ENpcOperationKey.Interact,
    ENpcOperationKey.Ball1,
    ENpcOperationKey.Ball2,
    ENpcOperationKey.Ball3,
    ENpcOperationKey.Ball4,
    ENpcOperationKey.Ball5,
    ENpcOperationKey.Ball6,
    ENpcOperationKey.Ball7,
    ENpcOperationKey.Ball8,
    ENpcOperationKey.Ball9,
    ENpcOperationKey.Ball10,
    ENpcOperationKey.Ball11,
    ENpcOperationKey.Ball12,
    ENpcOperationKey.Spear,
    ENpcOperationKey.FocusRoulette1,
    ENpcOperationKey.FocusRoulette2,
    ENpcOperationKey.FocusRoulette3,
    ENpcOperationKey.FocusRoulette4,
    ENpcOperationKey.FocusRoulette5,
    ENpcOperationKey.FocusRoulette6,
    ENpcOperationKey.FocusRouletteHide,
    ENpcOperationKey.FocusRouletteExit,
    ENpcOperationKey.SpearQTEExit,
    ENpcOperationKey.BallBar,
    ENpcOperationKey.SwitchNpc1,
    ENpcOperationKey.SwitchNpc2,
    ENpcOperationKey.SwitchNpc3,
    ENpcOperationKey.SwitchNpc4,
    ENpcOperationKey.SwitchNpc5,
    ENpcOperationKey.SwitchNpc6,
    ENpcOperationKey.SelectPrevInteractOption,
    ENpcOperationKey.SelectNextInteractOption,
    ENpcOperationKey.ScanAbility,
    ENpcOperationKey.RelinkQte,
    ENpcOperationKey.RelinkLimitSkill,
    ENpcOperationKey.RelinkBreakQte,
    ENpcOperationKey.Aim,
    ENpcOperationKey.HeavyArtilleryFire,
    ENpcOperationKey.Revive,
    ENpcOperationKey.SpacetimeFixAim,
    ENpcOperationKey.ComboAttack,
    ENpcOperationKey.Haru2BreakPursuitStartSkill,
    ENpcOperationKey.Haru2PowerTimeStartSkill,
    ENpcOperationKey.Wrestle2ActiveQte,
    ENpcOperationKey.Wrestle2ClashClick,
    ENpcOperationKey.Wrestle2CounterQte,
    ENpcOperationKey.SpecialSkill1,
    ENpcOperationKey.PartLockRoulette,
    ENpcOperationKey.InteractButton1,
    ENpcOperationKey.InteractButton2,
    ENpcOperationKey.InteractButton3,
    ENpcOperationKey.InteractButton4,
    ENpcOperationKey.InteractButton5,
}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    if self._combatUiDisabled then
        return
    end
    self._inputManager = false
    self._managedThrow = false
    self._extendPending = false
    self._releasePending = false
    local proxy = self._proxy
    local casterUUID = self._casterUUID
    if proxy:CheckNpc(casterUUID) then
        local hasAction, actionId = proxy:TryGetCurrentAction(casterUUID)
        self._managedThrow = hasAction and THROW_ACTION_IDS[actionId] == true
    end
    if self._managedThrow then
        self._extendPending = not isGainControl
        -- 只观察原有血球结束流程；技能切段或结束不提前恢复操作，也不主动清理表现。
        proxy:RegisterEventByTarget(EWorldEvent.NpcRemoveBuff, self._uuid)
    end
    self:SetCombatUiState(UI_STATE_DISABLE)
    self._combatUiDisabled = true
    if XMain.IsClient then
        local inputManager = CS.StatusSyncFight.XFightClient.FightInstance.InputManager
        self._inputManager = inputManager
        self._proxy:SetPlayerForbidControlInput(true)
        for index = 1, #COMBAT_INPUT_KEYS do
            inputManager:BlockButtonOp(true, COMBAT_INPUT_KEYS[index])
        end
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---血球受击爆开时，标记与血球会在同一次受击处理中移除；不在分发栈内移除本脚本。
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
---@return nil
function BuffScript:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    BuffBase.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if self._managedThrow and npcUUID == self._uuid and (buffId == THROW_MARKER_BUFF_ID or buffId == ORB_BUFF_ID) then
        self._releasePending = true
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._combatUiDisabled or not self._managedThrow or dt <= 0 then
        return
    end
    local proxy = self._proxy
    if self._extendPending then
        self._extendPending = false
        -- ScriptInit早于Buff入表；首次更新只延长一次，不逐帧修改寿命或生成同步请求。
        proxy:ChangeBuffTimeByTemplateIdOptimise(self._buffId, THROW_TIMEOUT_EXTENSION, BUFF_TIME_VALUE_TYPE, BUFF_TIME_VALUE_REF)
    end
    if self._releasePending then
        -- 移除会立即回收Buff脚本与代理，必须是本次Update的最后一次调用。
        proxy:RemoveBuff(self._uuid, self._buffId)
    end
end

---@return nil
function BuffScript:CancelControl()
    self:RestoreCombatControl()
    BuffBase.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._managedThrow = false
    self._extendPending = false
    self._releasePending = false
    -- 本脚本只释放UI和输入限制，血球、位移、隐身与爆炸继续按原有Buff流程处理。
    self:RestoreCombatControl()
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param uiState number UI状态，1显示，3禁用并隐藏
---@return nil
function BuffScript:SetCombatUiState(uiState)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 使用Npc来源按持有者管理显隐；显示只释放本Npc的禁用，不覆盖其他来源。
    for index = 1, #COMBAT_UI_TYPES do
        proxy:SetFightUiState(COMBAT_UI_TYPES[index], npcUUID, UI_CONTROL_SOURCE_NPC, uiState)
    end
end

---@return nil
function BuffScript:RestoreCombatControl()
    if not self._combatUiDisabled then
        return
    end
    -- 先恢复UI，再释放计数，确保UI的启用回调不会覆盖其他流程仍持有的输入限制。
    self:SetCombatUiState(UI_STATE_SHOW)
    self._combatUiDisabled = false
    local inputManager = self._inputManager
    if inputManager then
        for index = 1, #COMBAT_INPUT_KEYS do
            inputManager:BlockButtonOp(false, COMBAT_INPUT_KEYS[index])
        end
        self._proxy:SetPlayerForbidControlInput(false)
        self._inputManager = false
    end
end

return BuffScript
