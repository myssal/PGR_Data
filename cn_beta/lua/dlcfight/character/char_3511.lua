local Base = require("Common/XFightBase")

---7.0卡俄斯怪物关卡用
---@class XChar3511 : XRelinkMonsterBase
local XChar3511 = XDlcScriptManager.RegCharScript(3511, "XChar3511", Base)

function XChar3511:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:SetNpcMoveType(self._uuid,ENpcMoveType.Walk) --切换为行走状态
end

function XChar3511:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

end

return XChar3511
