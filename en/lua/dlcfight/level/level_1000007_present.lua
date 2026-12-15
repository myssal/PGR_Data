local Base = require("Gameplay/Haru2CommanderFight/XHaru2CommanderFightLevelBase_Present")

local Input = CS.UnityEngine.Input
local KeyCode = CS.UnityEngine.KeyCode
local XUiCePause = CS.StatusSyncFight.XUiCePause

---@class XLevelScript1000007:XHaru2CommanderFightLevelBase_Present
local XLevelScript1000007 = XDlcScriptManager.RegLevelPresentScript(1000007, "XLevelPresentScript1000007", Base)

function XLevelScript1000007:Ctor(proxy)
    self._lastHandleTime = -1
end

function XLevelScript1000007:Init()
    Base.Init(self)
end

function XLevelScript1000007:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XLevelScript1000007:Update(dt)
    Base.Update(self, dt)
    self:UpdateSwitchInput()
end

function XLevelScript1000007:UpdateSwitchInput()
    if self:IsHandledThisFrame() then
        return
    end

    if self:IsExitLevelKeyDown() then
        self:RequestExitLevel()
    end
end

---请求打开 CE 暂停界面。
function XLevelScript1000007:RequestExitLevel()
    self._lastHandleTime = self._proxy:GetFightTime()
    XUiCePause.ShowPause()
end

---Esc 打开 CE 战斗内暂停界面。
function XLevelScript1000007:IsExitLevelKeyDown()
    return Input.GetKeyDown(KeyCode.Escape)
end

function XLevelScript1000007:IsHandledThisFrame()
    return self._lastHandleTime == self._proxy:GetFightTime()
end

function XLevelScript1000007:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
end

function XLevelScript1000007:DispatchLuaEvent(eventType, eventArgs, targetType)
    Base.DispatchLuaEvent(self, eventType, eventArgs, targetType)
end

function XLevelScript1000007:Terminate()
    Base.Terminate(self)
end

return XLevelScript1000007
