--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032052 : XBuffBase
local XBuffScript8032052 = XDlcScriptManager.RegBuffScript(8032052, "XBuffScript8032052", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CAPTION_NAME = "Caption10010830"

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032052:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 控制权转移时不重复触发台词。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 触发时直接播放，台词与 CV 均沿用该字幕配置，不进入流水线队列。
    self._proxy:PlayDramaCaption(CAPTION_NAME, false)
end

return XBuffScript8032052
