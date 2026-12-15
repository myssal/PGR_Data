-- XUiMainSkinNodeXxx：特例皮肤 SkinNode 示例骨架（继承 XUiMainSkinNode + 覆写 UpdateTheme 应用特殊 Theme）。
-- 通用三组（Colors/Backgrounds/Effects）由 base UpdateTheme 应用；特殊 Theme 经 XMainUiSkin:ExGetThemeExtra
-- 取整行后传 panel:UpdateThemeExtra，特例 panel 自行消费字段。
-- 接入：MainUiSkin.stab 该 skinId 行 SkinNodePath 填 "XUi/XUiMain/XUiMainSkinNodeXxx"；
--       特殊 Theme 表 MainUiSkinThemeExtra.stab（StyleId keyed），字段待定后在此/panel 消费。
local XUiMainSkinNode = require("XUi/XUiMain/XUiMainSkinNode")
local XUiMainSkinNodeXxx = XClass(XUiMainSkinNode, "XUiMainSkinNodeXxx")

-- 覆写 UpdateTheme：先 base 应用通用三组，再经 node GetThemeExtra 接口取特殊 Theme 传 panel:UpdateThemeExtra（_SafeCallMethod 防单 panel 崩中断后续）
function XUiMainSkinNodeXxx:UpdateTheme(skinId)
    self.Super.UpdateTheme(self, skinId)

    local extraTheme = self:GetThemeExtra(skinId)
    if not extraTheme then
        return
    end
    for _, panel in ipairs(self.Panels) do
        self:_SafeCallMethod(panel, "UpdateThemeExtra", extraTheme)
    end
end

return XUiMainSkinNodeXxx
