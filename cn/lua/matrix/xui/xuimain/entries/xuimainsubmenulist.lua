local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
local XUiGridMainSubMenu = require("XUi/XUiMain/XUiChildItem/XUiGridMainSubMenu")

-- 主界面二级菜单（终端）入口列表：条目由远端配置驱动（NoticeManager.GetMainUiSubMenu，运营配标题/跳转/排期/图标 StyleType），
-- 本类负责 clone 模板 GridSubMenu 生成 cell、按数据刷新/复用/显隐，并让 cell 文案色跟随皮肤主题。
---@class XUiMainSubMenuList: XUiMainPanelBase
local XUiMainSubMenuList = XClass(XUiMainPanelBase, "XUiMainSubMenuList")

-- 文案节点相对 cell 根 / 模板根的同名路径
local NormalTextPath = "BtnGroup/Normal/TexName"

function XUiMainSubMenuList:OnStart(rootUi, skinNode)
    self.RootUi = rootUi
    self.SkinNode = skinNode
    self.Cells = {}
end

function XUiMainSubMenuList:OnEnable()
    self:Refresh()
end

function XUiMainSubMenuList:RegisterCellThemeColor(cell)
    -- 初始色与色组都以模板文案为基准：模板不参与显示后 Cells[1] 已是克隆体，不在皮肤登记表里
    local graphic = self:_GetCellNormalText(cell)
    graphic.color = self:_GetTemplateNormalText().color
    if not self._Theme then
        self._Theme, self._TextColorGroupIndex = self:_FindThemeAndTextGroup()
        if not self._Theme then
            XLog.Error("[XUiMainSubMenuList] 未找到登记模板文案的 XUiTheme（主题表缺失）")
            return
        end
    end
    local items = self._Theme.ThemeColors[self._TextColorGroupIndex].ItemList
    for i = 0, items.Count - 1 do
        if items[i] == graphic then
            return
        end
    end
    self._Theme:AddThemeColorsItem(graphic, self._TextColorGroupIndex)
end

-- 文案色组：交给皮肤根按登记项反查（皮肤根由工厂经面板显式传入）；未登记返回 nil，由调用方报错
function XUiMainSubMenuList:_FindThemeAndTextGroup()
    return self.SkinNode:FindThemeColorGroup(self:_GetTemplateNormalText())
end

-- 模板文案是 prefab 里登记进 XUiTheme 的那份，克隆体不在登记表里，色组反查只能用它
function XUiMainSubMenuList:_GetTemplateNormalText()
    if not self._TemplateNormalText then
        self._TemplateNormalText = self.GridSubMenu.transform:Find(NormalTextPath):GetComponent(typeof(CS.UnityEngine.UI.Text))
    end
    return self._TemplateNormalText
end

function XUiMainSubMenuList:_GetCellNormalText(cell)
    local graphic = cell.NormalText
    if not graphic then
        graphic = cell.Transform:Find(NormalTextPath):GetComponent(typeof(CS.UnityEngine.UI.Text))
        cell.NormalText = graphic
    end
    return graphic
end

-- clone 模板生成/复用 cell，按 data 刷新；隐藏多余 cell（参考 XUiMainTerminal:RefreshGridTips 模式）
function XUiMainSubMenuList:Refresh()
    -- 提审模式整段不渲染：对齐旧版 XUiMainTerminal:GetSubMenuList 在提审包直接 return（云游戏等远端入口一并不露出）
    local dataList = table.empty
    if not XUiManager.IsHideFunc and not CS.XRemoteConfig.IsHideFuncAndroid then
        dataList = XDataCenter.NoticeManager.GetMainUiSubMenu() or table.empty
    end
    -- 模板只作克隆源，本身永不显示：空数据时它会顶着一颗无内容按钮露出来
    local template = self.GridSubMenu.gameObject
    template:SetActiveEx(false)
    for idx, data in ipairs(dataList) do
        local cell = self.Cells[idx]
        if not cell then
            -- 克隆源是 inactive，克隆体也 inactive：先激活再 New，与原先从 active 模板克隆的时序一致
            local ui = XUiHelper.Instantiate(template, self.Transform)
            ui:SetActiveEx(true)
            cell = XUiGridMainSubMenu.New(ui)
            self.Cells[idx] = cell
        end
        self:RegisterCellThemeColor(cell)
        cell.GameObject:SetActiveEx(true)
        cell:Refresh(data)
    end
    local count = #dataList
    for idx, cell in ipairs(self.Cells) do
        cell.GameObject:SetActiveEx(idx <= count)
    end
end

return XUiMainSubMenuList
