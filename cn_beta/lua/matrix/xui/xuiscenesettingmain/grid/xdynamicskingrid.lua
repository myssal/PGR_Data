---皮肤列表格：模板为场景格子克隆（Sel/ImgScene/TxSceneName/Lock/TxtLock/TagUse 等，字段与 XDynamicBackgroundGrid 同源）
---动态表代理类：由 XDynamicTableNormal 经 SetProxy 实例化，包装 C# DynamicGrid（proxy.DynamicGrid）
---@class XDynamicSkinGrid : XUiNode
local XDynamicSkinGrid = XClass(XUiNode, "XDynamicSkinGrid")

---DynamicTable INIT 钩子：本格无需额外初始化（字段在 RefreshDisplay 统一刷新）
function XDynamicSkinGrid:Init()
end

function XDynamicSkinGrid:RefreshDisplay(skinId)
    self.SkinId = skinId
    local row = XMVCA.XMainUiSkin:ExGetMainUiSkinRow(skinId)
    if not row then
        return
    end
    -- 配表空单元格读出为 nil（默认皮肤行 Name/IconPath/LockDec 留空属合法空态）：名字兜空串，图标为空不设图
    self.TxSceneName.text = row.Name or ""
    if not string.IsNilOrEmpty(row.IconPath) then
        self.ImgScene:SetRawImage(row.IconPath)
    end
    local isHave = XMVCA.XMainUiSkin:ExCheckSkinIsHaveById(skinId)
    self.Lock.gameObject:SetActiveEx(not isHave)
    self.TxtLock.text = isHave and "" or (row.LockDec or "")
    -- 使用中只认服务端装配态，避免选中预览时被误标（预览态走 ExGetCurMainUiSkinId）
    self.TagUse.gameObject:SetActiveEx(XMVCA.XMainUiSkin:ExGetMainUiSkinId() == skinId)
    -- 场景格遗留节点：皮肤页无随机中/当前/扩展标签语义，隐藏防 prefab 默认态漏显
    self.TagRandom.gameObject:SetActiveEx(false)
    self.TagNow.gameObject:SetActiveEx(false)
    self.TagEx.gameObject:SetActiveEx(false)
    self:RefreshRedPoint()
end

---蓝点：只标已拥有且未查看的新涂装（在皮肤页点选该涂装后消除，见 XScenePanelSkin）
function XDynamicSkinGrid:RefreshRedPoint()
    local isNew = XMVCA.XMainUiSkin:ExCheckSkinIsHaveById(self.SkinId)
        and XMVCA.XMainUiSkin:ExCheckSkinIsNew(self.SkinId)
    self.Red.gameObject:SetActiveEx(isNew)
end

function XDynamicSkinGrid:SetSelect(flag)
    self.Sel.gameObject:SetActiveEx(flag)
end

return XDynamicSkinGrid
