local Base = require("Gameplay/Haru2Fight/XHaru2LevelBase_Present")

local Input = CS.UnityEngine.Input
local KeyCode = CS.UnityEngine.KeyCode
local XUiCePause = CS.StatusSyncFight.XUiCePause


---@class XLevelScript6018:XHaru2LevelBase_Present
local XLevelScript6018 = XDlcScriptManager.RegLevelPresentScript(6018, "XLevelPresentScript6018", Base)

function XLevelScript6018:Ctor(proxy)
    self._lastHandleTime = -1
end

function XLevelScript6018:Init()
    Base.Init(self)
end

function XLevelScript6018:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XLevelScript6018:Update(dt)
    Base.Update(self, dt)
    self:UpdateSwitchInput()
end

function XLevelScript6018:UpdateSwitchInput()
    if self:IsHandledThisFrame() then
        return
    end

    if self:IsExitLevelKeyDown() then
        self:RequestExitLevel()
    end
end

---请求打开 CE 暂停界面。
function XLevelScript6018:RequestExitLevel()
    self._lastHandleTime = self._proxy:GetFightTime()
    XUiCePause.ShowPause()
end

---Esc 打开 CE 战斗内暂停界面。
function XLevelScript6018:IsExitLevelKeyDown()
    return Input.GetKeyDown(KeyCode.Escape)
end

function XLevelScript6018:IsHandledThisFrame()
    return self._lastHandleTime == self._proxy:GetFightTime()
end

return XLevelScript6018