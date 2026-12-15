--v1
local Base = require("Character/Char_8005")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
local RelinkStateMachine = require("Tools/StateMachine/RelinkStateMachine")

---白龙（rank5）
---@class XChar8018 : XFightBase
---@field _wrestle2Id number
local XChar8018 = XDlcScriptManager.RegCharScript(8018, "XChar8018", Base)

--region 函数: 脚本生命周期
---@param isGainControl boolean
---@return nil
function XChar8018:ScriptInit(isGainControl)
    self._wrestle2Id = 800502
    Base.ScriptInit(self, isGainControl)

    -- 启用白龙软狂暴机制
    self._enableSoftFury = true
    self._softFuryTime = 360

    --- DPS检测护盾值magic
    self._ultraDpsCheckProtectorMagic = 8005576
end

---@param dt number @ delta time
function XChar8018:Update(dt)
    Base.Update(self, dt)
end

---@param eventType number
---@param eventArgs userdata
function XChar8018:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XChar8018:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
end

function XChar8018:Terminate()
    Base.Terminate(self)
end
--endregion

return XChar8018