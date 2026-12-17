--v5
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032050 : XBuffBase
---@field private _waitingCaptionEnd boolean 是否等待最后一段台词结束后移除Buff
local XBuffScript8032050 = XDlcScriptManager.RegBuffScript(8032050, "XBuffScript8032050", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BUFF_KIND = 8032050
local CAPTION_NAME_31 = "Caption10010831"
local CAPTION_NAME_32 = "Caption10010832"

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032050:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._waitingCaptionEnd = false
    -- 控制权转移时不重复触发台词。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end
    local proxy = self._proxy
    -- 入队前监听结束事件，不使用固定计时估算流水线的完成时刻。
    if not proxy:RegisterEvent(EWorldEvent.DramaCaptionEnd) then
        XLog.Error("[Buff_8032050] 监听字幕结束失败，取消台词播放", self._uuid)
        return
    end
    self._waitingCaptionEnd = true
    -- 按顺序加入字幕流水线，上一段结束后再播放下一段；CV沿用各字幕的配置。
    proxy:PlayDramaCaption(CAPTION_NAME_31, true)
    proxy:PlayDramaCaption(CAPTION_NAME_32, true)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param captionName string
function XBuffScript8032050:OnDramaCaptionEnd(captionName)
    Base.OnDramaCaptionEnd(self, captionName)
    if not self._waitingCaptionEnd or captionName ~= CAPTION_NAME_32 then
        return
    end
    self._waitingCaptionEnd = false
    local proxy = self._proxy
    proxy:UnregisterEvent(EWorldEvent.DramaCaptionEnd)
    -- 当前Buff为无限时长，将其标记为到期，由下一次Buff Tick统一移除。
    -- 不在事件、Update或自身定时器回调中同步删除，避免代理提前回收。
    proxy:SetBuffTimeByTemplateIdOptimise(BUFF_KIND, 0, EBuffModifyType.Value, EBuffValueRefType.BornTime)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript8032050:Terminate()
    self._waitingCaptionEnd = false
    -- C#代理在终止或失去控制权时统一注销世界事件，基类负责清理Lua事件。
    Base.Terminate(self)
end

return XBuffScript8032050
