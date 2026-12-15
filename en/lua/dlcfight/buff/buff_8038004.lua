--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8038004 : XBuffBase
---@field _combatUiDisabled boolean 是否持有战斗操作UI的禁用状态
---@field _inputManager StatusSyncFight.XInputManager|false 本Buff持有输入禁用计数的客户端输入管理器
local BuffScript = XDlcScriptManager.RegBuffScript(8038004, "XBuffScript8038004", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local UI_CONTROL_SOURCE_NPC = 32
local UI_STATE_SHOW = 1
local UI_STATE_DISABLE = 3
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
function BuffScript:ScriptInit(isGainControl)
    if self._combatUiDisabled then
        return
    end
    self._inputManager = false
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

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function BuffScript:CancelControl()
    self:RestoreCombatControl()
    BuffBase.CancelControl(self)
end

function BuffScript:Terminate()
    self:RestoreCombatControl()
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param uiState number UI状态，1显示，3禁用并隐藏
function BuffScript:SetCombatUiState(uiState)
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 使用Npc来源按持有者管理显隐；显示只释放本Npc的禁用，不覆盖其他来源。
    for index = 1, #COMBAT_UI_TYPES do
        proxy:SetFightUiState(COMBAT_UI_TYPES[index], npcUUID, UI_CONTROL_SOURCE_NPC, uiState)
    end
end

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
