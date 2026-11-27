local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryBountyChallenge : XUiActivityEntryBase
local XUiActivityEntryBountyChallenge = XClass(XUiActivityEntryBase, "XUiActivityEntryBountyChallenge")

function XUiActivityEntryBountyChallenge:_InitComponents()
    -- GroupTag 由子 Prefab 根 UiObject 反射（ActivityBountyChallenge.prefab 已注册标题区 6 条）
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryBountyChallenge:OnRefreshExtra()
    self:GetCommonComp("GotoBtn"):ShowReddot(false)
end

return XUiActivityEntryBountyChallenge
