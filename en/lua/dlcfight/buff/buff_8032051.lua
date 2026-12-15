--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032051 : XBuffBase
local XBuffScript8032051 = XDlcScriptManager.RegBuffScript(8032051, "XBuffScript8032051", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CAPTION_DELAY_SECONDS = 10
local CAPTION_NAME = "Caption10010829"

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032051:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 控制权转移时不重新计时或重复触发台词。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 定时任务属于本 Buff 代理，Buff 移除或失去控制权时由代理统一取消。
    local timerId = self._proxy:AddTimerTask(CAPTION_DELAY_SECONDS, function()
        local proxy = self._proxy
        if not proxy:CheckNpc(self._uuid) then
            return
        end
        -- 直接播放，不等待流水线队列；台词与 CV 均沿用该字幕的配置。
        proxy:PlayDramaCaption(CAPTION_NAME, false)
    end)
    if timerId == 0 then
        XLog.Error("[Buff_8032051] 创建延迟台词定时任务失败", self._uuid)
    end
end

return XBuffScript8032051
