local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

---@class XUiActivityEntryBountyChallenge : XUiActivityEntryBase
local XUiActivityEntryBountyChallenge = XClass(XUiActivityEntryBase, "XUiActivityEntryBountyChallenge")

function XUiActivityEntryBountyChallenge:_InitComponents()
    -- GroupTag 由子 Prefab 根 UiObject 反射（ActivityBountyChallenge.prefab 已注册标题区 6 条）
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryBountyChallenge:OnRefreshExtra()
    self:_RegisterRedPointGOs()
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

---GotoBtn 红点判断在 XActivityRedNodeBountyChallenge 的 GotoBtn 子节点，这里只把 ReddotObj 交给红点树推显隐
function XUiActivityEntryBountyChallenge:_RegisterRedPointGOs()
    if self._RedPointRegistered then
        return
    end
    local gotoBtn = self:GetCommonComp("GotoBtn"):GetBtn()
    self._GotoRedPointGo = gotoBtn.ReddotObj
    XMVCA.XActivityCenter:RegisterRedPointGO(self.Config.Id .. ".GotoBtn", self._GotoRedPointGo)
    self._RedPointRegistered = true
end

function XUiActivityEntryBountyChallenge:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then
        return
    end
    XMVCA.XActivityCenter:UnregisterRedPointGO(self.Config.Id .. ".GotoBtn", self._GotoRedPointGo)
    self._GotoRedPointGo = nil
    self._RedPointRegistered = nil
end

function XUiActivityEntryBountyChallenge:OnHideContent()
    self:_UnregisterRedPointGOs()
    XUiActivityEntryBase.OnHideContent(self)
end

function XUiActivityEntryBountyChallenge:OnDisposeExtra()
    self:_UnregisterRedPointGOs()
end

return XUiActivityEntryBountyChallenge
