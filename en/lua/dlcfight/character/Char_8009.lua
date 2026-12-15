--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Character/Char_8005")
require("Enum/XGameplayTag")
require("Tools/GameplayTag/GameplayTag")
require("Tools/StateMachine/RelinkStateMachine")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---白龙（难度3）
---@class XChar8009 : XChar8005
---@field _enableSoftFury boolean
---@field _softFuryTime number
---@field _ultraDpsCheckProtectorMagic number
---@field _wrestle2Id number
---@field _wrestle2NonTParryCount number
local XChar8009 = XDlcScriptManager.RegCharScript(8009, "XChar8009", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function XChar8009:ScriptInit(isGainControl)
    self._wrestle2Id = 800501
    --- 本难度非T位弹刀成功需求/机制豆数（1~3）。
    self._wrestle2NonTParryCount = 2
    Base.ScriptInit(self, isGainControl)

    -- 启用白龙软狂暴机制
    self._enableSoftFury = true
    self._softFuryTime = 330

    --- DPS检测护盾值magic
    self._ultraDpsCheckProtectorMagic = 8005569
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function XChar8009:Update(dt)
    Base.Update(self, dt)
end

---@param eventType number
---@param eventArgs table
---@return nil
function XChar8009:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function XChar8009:Terminate()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XChar8009:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
end

return XChar8009
