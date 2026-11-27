--v1
local Base = require("Character/Char_8005")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local RelinkStateMachine = require("Tools/StateMachine/RelinkStateMachine")

---白龙（rank1）
---@class XChar8014 : XFightBase
---@field _wrestle2Id number
local XChar8014 = XDlcScriptManager.RegCharScript(8014, "XChar8014", Base)

--region 函数: 脚本生命周期
---@param isGainControl boolean
---@return nil
function XChar8014:ScriptInit(isGainControl)
    self._wrestle2Id = 800502
    Base.ScriptInit(self, isGainControl)

    -- 启用白龙软狂暴机制
    self._enableSoftFury = true
    self._softFuryTime = 360

    --- DPS检测护盾值magic
    self._ultraDpsCheckProtectorMagic = 8005572
end

---@param dt number @ delta time
function XChar8014:Update(dt)
    Base.Update(self, dt)
end

---@param eventType number
---@param eventArgs userdata
function XChar8014:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar8014:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
end

function XChar8014:Terminate()
    Base.Terminate(self)
end
--endregion

return XChar8014