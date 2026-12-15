---@class XLevelScript900200_present
local XLevelScript900200 = XDlcScriptManager.RegLevelPresentScript(900200, "XLevelPresentScript900200")
local Timer = require("Level/Common/XTaskScheduler")

local MemoryKey = {
    PresentState = 40001,
    DramaState = 40002,
}

local PresentState = {
    None = 0,
    PlayIntroDrama = 1,
    BattleStart = 2,
    LevelEnd = 3,
}

local DramaState = {
    None = 0,
    Playing = 1,
    End = 2,
}

local UIControl = {
    On = 100, -- 全开
    Off = 10  -- 全关
}

---@param proxy XDlcCSharpFuncs
function XLevelScript900200:Ctor(proxy)
    self._proxy = proxy
end

function XLevelScript900200:Init()
    self._timer = Timer.New()

    self._hasPlayedIntroDrama = false
    self._hasBattleStartPresent = false
    self._hasLevelEndPresent = false

    self._localPlayerNpc = self._proxy:GetLocalPlayerNpcId()
end

---@param dt number
function XLevelScript900200:Update(dt)
    self._timer:Update(dt)

    if not self._proxy:CheckLevelMemoryInt(MemoryKey.PresentState) then
        return
    end

    local state = self._proxy:GetLevelMemoryInt(MemoryKey.PresentState)

    if state == PresentState.PlayIntroDrama then
        self:PlayIntroDrama()

    elseif state == PresentState.BattleStart then
        self:OnBattleStartPresent()

    elseif state == PresentState.LevelEnd then
        self:OnLevelEndPresent()
    end
end

function XLevelScript900200:PlayIntroDrama()
    if self._hasPlayedIntroDrama then
        return
    end

    self._hasPlayedIntroDrama = true
    
    -- 隐藏UI
    self:ControlLevelUI(UIControl.Off)

    -- 开场CG
    self._timer:Schedule(0, self, function(self)
        -- self._proxy:PlayDrama("Drama_Cage_Ephialtes_" .. tostring(self._proxy:GetCurrentLevelId()))
        self._proxy:SetLevelMemoryInt(MemoryKey.DramaState, DramaState.Playing)
    end)
end

function XLevelScript900200:OnBattleStartPresent()
    if self._hasBattleStartPresent then
        return
    end

    self._hasBattleStartPresent = true

    -- 显示UI
    self:ControlLevelUI(UIControl.On)

end

function XLevelScript900200:OnLevelEndPresent()
    if self._hasLevelEndPresent then
        return
    end

    self._hasLevelEndPresent = true

    -- 隐藏UI
    self:ControlLevelUI(UIControl.Off)
    
end

function XLevelScript900200:HandleEvent(eventType, eventArgs)
end

function XLevelScript900200:Terminate()
end

function XLevelScript900200:ControlLevelUI(SwitchType) -- 关卡内，控制UI的方法
    if SwitchType == UIControl.Off then
        self._proxy:SetLevelUiState(EFightUiType.Haru2TargetInfo, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Joystick, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2LockTarget, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Control, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.CePause, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Portrait, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2PTPanel, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2ComboRate, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Energy, self._localPlayerNpc, 3)
        self._proxy:SetLevelUiState(EFightUiType.Haru2HpBar, self._localPlayerNpc, 3)
        
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ComboAttack, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Haru2BreakPursuitStartSkill, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Haru2PowerTimeStartSkill, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Wrestle2ActiveQte, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Wrestle2ClashClick, self._localPlayerNpc, false)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Max, self._localPlayerNpc, false)

        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonJoystick, ENpcOperationKey.Move, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Dodge, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Focus, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.ExSkill, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Ball1, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Ball2, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Ball3, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Attack, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Haru2BreakPursuitStartSkill, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Haru2PowerTimeStartSkill, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Wrestle2ActiveQte, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Wrestle2ClashClick, self._localPlayerNpc, 3
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Max, self._localPlayerNpc, 3
        )
    elseif SwitchType == UIControl.On then
        self._proxy:SetLevelUiState(EFightUiType.Haru2TargetInfo, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Joystick, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2LockTarget, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Control, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.CePause, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Portrait, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2PTPanel, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2ComboRate, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2Energy, self._localPlayerNpc, 1)
        self._proxy:SetLevelUiState(EFightUiType.Haru2HpBar, self._localPlayerNpc, 1)
        
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Attack, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Dodge, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball1, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball2, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Ball3, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Focus, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Jump, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Move, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.ExSkill, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Haru2BreakPursuitStartSkill, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Haru2PowerTimeStartSkill, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Wrestle2ActiveQte, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Wrestle2ClashClick, self._localPlayerNpc, true)
        self._proxy:SetLevelButtonOpEnabled(ENpcOperationKey.Max, self._localPlayerNpc, true)

        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonJoystick, ENpcOperationKey.Move, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Dodge, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Focus, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.ExSkill, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Ball1, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Ball2, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Ball3, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Attack, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Haru2BreakPursuitStartSkill, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Haru2PowerTimeStartSkill, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Wrestle2ActiveQte, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Wrestle2ClashClick, self._localPlayerNpc, 1
        )
        self._proxy:SetLevelOperationUiState(
            EFightUiType.CommonControl, ENpcOperationKey.Max, self._localPlayerNpc, 1
        )
    end
end

return XLevelScript900200
