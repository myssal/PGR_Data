local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")

---@class XUiActivityBgComponent : XUiActivityComponentBase
---背景组件：ui 为主面板根（Bg/SpineRoot 均挂在主面板 UiObject 上）
local XUiActivityBgComponent = XClass(XUiActivityComponentBase, "XUiActivityBgComponent")

local TimeType = XActivityCenterEnum.TimeType

function XUiActivityBgComponent:SetBgType(bgType)
    -- 限时/新手/庆典由活动自身内容承载背景，关闭中心共享底图
    local isTimeLimit = bgType == TimeType.TimeLimit or bgType == TimeType.Novice or bgType == TimeType.Festival
    self.Bg.gameObject:SetActiveEx(not isTimeLimit)
end

function XUiActivityBgComponent:SetSpineActive(show)
    self.SpineRoot.gameObject:SetActiveEx(show)
end

---@param path string
function XUiActivityBgComponent:SetFullScreenBg(path)
    if string.IsNilOrEmpty(path) then
        XLog.Error("XUiActivityBgComponent:SetFullScreenBg path is empty")
        return
    end
    self.Bg.gameObject:SetActiveEx(true)
    self.Bg:SetRawImage(path)
    self:SetSpineActive(false)
end

function XUiActivityBgComponent:ClearFullScreenBg()
    self.Bg.gameObject:SetActiveEx(false)
    self.SpineRoot.gameObject:SetActiveEx(false)
end

---@param activityId number
function XUiActivityBgComponent:Refresh(activityId)
    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(activityId)
    if not cfg then return end
    self:SetBgType(cfg.TimeType)
end

return XUiActivityBgComponent
