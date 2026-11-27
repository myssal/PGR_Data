local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")

---@class XUiActivityEntryFestivalBase : XUiActivityEntryBase
---庆典整页基类：复用 Entry 生命周期，挂 FullContent3，不驱动中心共享组件
local XUiActivityEntryFestivalBase = XClass(XUiActivityEntryBase, "XUiActivityEntryFestivalBase")

---@param config table 主表整行
---@return number
function XUiActivityEntryFestivalBase.GetContentLayer(config)
    return XActivityCenterEnum.ContentLayer.FullContent3
end

---庆典页自带交互，不驱动共享 GotoBtn
function XUiActivityEntryFestivalBase:OnInitContent()
end

---庆典页自带交互，不接共享任务/商店按钮
function XUiActivityEntryFestivalBase:OnInitFuncBtn()
end

return XUiActivityEntryFestivalBase
