local XUiGridDlcRelinkCharacterTalentNode = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterTalentNode")

---@class XUiGridDlcRelinkCharacterTalentGroup : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkCharacterTalent
local XUiGridDlcRelinkCharacterTalentGroup = XClass(XUiNode, "XUiGridDlcRelinkCharacterTalentGroup")

function XUiGridDlcRelinkCharacterTalentGroup:OnStart(nodeClickCb)
    self.NodeClickCb = nodeClickCb
    ---@type XUiGridDlcRelinkCharacterTalentNode[]
    self.TalentNodeGridList = {}
    ---@type UiObject[]
    self.ColumnGoList = {}
    ---@type { Column:UiObject, Info:table }[] 列引用（复用刷新连线用）
    self.ColumnInfoList = {}
    -- 上次构建所用的 ConfigId
    self.LastConfigId = nil

    -- 隐藏所有模板（列容器模板 + 节点模板）
    for i = 1, 4 do
        local groupTemplate = self[string.format("GridTalentGroup%d", i)]
        if groupTemplate then
            groupTemplate.gameObject:SetActiveEx(false)
        end
    end
    for i = 1, 2 do
        local nodeTemplate = self[string.format("GridTalent%d", i)]
        if nodeTemplate then
            nodeTemplate.gameObject:SetActiveEx(false)
        end
    end
end

---@param characterId number 角色Id
---@param styleType number 风格类型
---@param treeId number 天赋树Id
---@param configId number 天赋数配置Id
---@param selectTalentId number 当前选中的天赋Id
---@param showSection boolean 是否显示分区分隔线
function XUiGridDlcRelinkCharacterTalentGroup:Refresh(characterId, styleType, treeId, configId, selectTalentId, showSection)
    self.CharacterId = characterId
    self.StyleType = styleType
    self.TreeId = treeId
    self.ConfigId = configId
    self:RefreshSection(showSection)
    self:RefreshNodes(selectTalentId)
end

-- 分区
function XUiGridDlcRelinkCharacterTalentGroup:RefreshSection(showSection)
    self.SectionInactiveLine.gameObject:SetActiveEx(showSection)
    local unlockPoint = self._Control:GetTalentTreeUnlockPoint(self.ConfigId)
    self.CurRowUnlockPoint = unlockPoint

    -- 缓存 TxtSection 引用，避免每次刷新重复 GetObject 查找
    if not self.TxtSectionInactive then
        self.TxtSectionInactive = self.PanelSectionInactive:GetObject("TxtSection")
        self.TxtSection = self.PanelSection:GetObject("TxtSection")
    end
    self.TxtSectionInactive.text = unlockPoint
    self.TxtSection.text = unlockPoint

    self.IsRowUnlocked = self._Control:CheckTalentRowUnlock(self.CharacterId, self.StyleType, unlockPoint)
    self.ImageLock.gameObject:SetActiveEx(not self.IsRowUnlocked)
    self.PanelSectionInactive.gameObject:SetActiveEx(not self.IsRowUnlocked)
    self.PanelSection.gameObject:SetActiveEx(self.IsRowUnlocked)
end

-- 节点
function XUiGridDlcRelinkCharacterTalentGroup:RefreshNodes(selectTalentId)
    if self.ConfigId == self.LastConfigId and not XTool.IsTableEmpty(self.TalentNodeGridList) then
        self:UpdateNodes(selectTalentId)
        return
    end

    -- 结构变化(切到不同结构的天赋组)：全量重建
    self:ClearNodes()
    self.LastConfigId = self.ConfigId
    local talentTreeInfo = self:GetTalentGroupTalentTree()
    for _, info in ipairs(talentTreeInfo) do
        local talentCount = #info.ChildTalentIds + 1
        if talentCount > 4 then
            XLog.Error("天赋组配置错误，节点数超过4个, TalentTree ConfigId:", self.ConfigId)
        else
            self:CreateColumn(info, talentCount, selectTalentId)
        end
    end
end

-- 结构不变时的幂等刷新：只刷状态/等级/连线/选中，无销毁重建
function XUiGridDlcRelinkCharacterTalentGroup:UpdateNodes(selectTalentId)
    for _, grid in ipairs(self.TalentNodeGridList) do
        local talentId = grid:GetTalentId()
        grid:SetRowUnlockPoint(self.CurRowUnlockPoint)
        grid:Refresh(self.CharacterId, self.StyleType, talentId, self.IsRowUnlocked)
        grid:SetSelect(talentId == selectTalentId)
        if self.Parent and self.Parent.AddTalentNodeGrid then
            self.Parent:AddTalentNodeGrid(talentId, grid)
        end
    end
    -- 连线重刷
    for _, colInfo in ipairs(self.ColumnInfoList) do
        local talentCount = #colInfo.Info.ChildTalentIds + 1
        for index = 2, talentCount do
            self:RefreshLine(colInfo.Column, index, colInfo.Info.ParentTalentId)
        end
    end
end

-- 清理已实例化的节点与列容器
function XUiGridDlcRelinkCharacterTalentGroup:ClearNodes()
    for _, grid in ipairs(self.TalentNodeGridList) do
        grid:Close()
    end
    self.TalentNodeGridList = {}
    for _, go in ipairs(self.ColumnGoList) do
        XUiHelper.Destroy(go)
    end
    self.ColumnGoList = {}
    self.ColumnInfoList = {}
    self.LastConfigId = nil
end

--- 创建一列（1个父 + 0~多个子）
---@param info { ParentTalentId:number, ChildTalentIds:number[] }
---@param talentCount number 本列天赋总数
---@param selectTalentId number 当前选中的天赋Id
function XUiGridDlcRelinkCharacterTalentGroup:CreateColumn(info, talentCount, selectTalentId)
    local groupTemplate = self[string.format("GridTalentGroup%d", talentCount)]
    if not groupTemplate then
        XLog.Error("找不到对应的列容器 GridTalentGroup" .. tostring(talentCount))
        return
    end
    local column = XUiHelper.Instantiate(groupTemplate, self.Content)
    column.gameObject:SetActiveEx(true)
    column.transform:SetAsLastSibling()
    self.ColumnGoList[#self.ColumnGoList + 1] = column.gameObject
    self.ColumnInfoList[#self.ColumnInfoList + 1] = { Column = column, Info = info }

    -- 设置列容器宽度
    local width = self._Control:GetTonumberClientConfig("CharacterTalentGroupColumnWidth", talentCount == 1 and 1 or 2)
    column.transform.sizeDelta = CS.UnityEngine.Vector2(width, column.transform.sizeDelta.y)

    for index = 1, talentCount do
        local talentId = index == 1 and info.ParentTalentId or info.ChildTalentIds[index - 1]
        -- 节点
        local nodeSlot = column:GetObject(string.format("TalentNode%d", index))
        if nodeSlot then
            self:CreateNode(talentId, nodeSlot, selectTalentId)
        end
        -- 连线（TalentNode2~4 对应 TalentLine2~4）
        if index > 1 then
            self:RefreshLine(column, index, info.ParentTalentId)
        end
    end
end

-- 创建单个节点
function XUiGridDlcRelinkCharacterTalentGroup:CreateNode(talentId, nodeSlot, selectTalentId)
    local btnType = self._Control:GetTalentBottomType(talentId)
    local nodeTemplate = self[string.format("GridTalent%d", btnType)]
    if not nodeTemplate then
        XLog.Error("找不到节点模板 GridTalent" .. tostring(btnType))
        return
    end
    local nodeGo = XUiHelper.Instantiate(nodeTemplate, nodeSlot)

    -- 节点在槽位内居中，锚点/中心点居中且坐标归零
    local center = CS.UnityEngine.Vector2(0.5, 0.5)
    nodeGo.transform.anchorMin = center
    nodeGo.transform.anchorMax = center
    nodeGo.transform.pivot = center
    nodeGo.transform.anchoredPosition3D = CS.UnityEngine.Vector3.zero

    ---@type XUiGridDlcRelinkCharacterTalentNode
    local nodeGrid = XUiGridDlcRelinkCharacterTalentNode.New(nodeGo, self, handler(self, self.OnNodeClick))
    nodeGrid:SetRowUnlockPoint(self.CurRowUnlockPoint)
    nodeGrid:Open()
    nodeGrid:Refresh(self.CharacterId, self.StyleType, talentId, self.IsRowUnlocked)
    nodeGrid:SetSelect(talentId == selectTalentId)
    self.TalentNodeGridList[#self.TalentNodeGridList + 1] = nodeGrid
    -- 注册到面板的节点映射
    if self.Parent and self.Parent.AddTalentNodeGrid then
        self.Parent:AddTalentNodeGrid(talentId, nodeGrid)
    end
end

--- 连线状态（Lock/Inactive/Active）
---@param column UiObject 列容器
---@param nodeIndex number 节点序号（>=2）
---@param parentTalentId number 该列父天赋Id
function XUiGridDlcRelinkCharacterTalentGroup:RefreshLine(column, nodeIndex, parentTalentId)
    local talentLine = column:GetObject(string.format("TalentLine%d", nodeIndex))
    if not talentLine then
        return
    end
    -- 连线依据父天赋状态：行未解锁=Lock；父已激活=Active；否则=Inactive
    local uiState = self._Control:GetTalentNodeUiState(self.CharacterId, self.StyleType, parentTalentId, self.IsRowUnlocked)
    local isActive = uiState == self._Control.TalentNodeUiState.Active
    local isSpecial = self._Control:GetTalentBottomType(parentTalentId) == 1

    local imgLock = talentLine:GetObject("ImageLock")
    local imgInactive = talentLine:GetObject("ImageInactive")
    local imgActive = talentLine:GetObject("ImageActive")
    local imgAppliedSpecial = talentLine:GetObject("ImageAppliedSpecial")
    if imgLock then
        imgLock.gameObject:SetActiveEx(uiState == self._Control.TalentNodeUiState.Lock)
    end
    if imgInactive then
        imgInactive.gameObject:SetActiveEx(uiState == self._Control.TalentNodeUiState.Inactive or uiState == self._Control.TalentNodeUiState.NoApplied)
    end
    if imgActive then
        imgActive.gameObject:SetActiveEx(isActive and not isSpecial)
    end
    if imgAppliedSpecial then
        imgAppliedSpecial.gameObject:SetActiveEx(isActive and isSpecial)
    end
end

-- 获取本天赋组的天赋结构
---@return { ParentTalentId:number, ChildTalentIds:number[] }[]
function XUiGridDlcRelinkCharacterTalentGroup:GetTalentGroupTalentTree()
    local talentGroupId = self._Control:GetTalentTreeTalentGroup(self.ConfigId)
    local configIds = self._Control:GetTalentGroupNodeIds(talentGroupId)
    if XTool.IsTableEmpty(configIds) then
        return {}
    end

    local sortedConfigIds = XTool.CloneEx(configIds)
    table.sort(sortedConfigIds, function(a, b)
        local povA = self._Control:GetTalentGroupPov(a)
        local povB = self._Control:GetTalentGroupPov(b)
        if povA ~= povB then
            return povA < povB
        end
        return a < b
    end)

    local result = {}
    local parentMap = {}
    for _, configId in ipairs(sortedConfigIds) do
        local preTalentId = self._Control:GetTalentGroupPreTalentId(configId)
        if not XTool.IsNumberValid(preTalentId) then
            local talentId = self._Control:GetTalentGroupTalentId(configId)
            local column = { ParentTalentId = talentId, ChildTalentIds = {} }
            result[#result + 1] = column
            parentMap[talentId] = column
        end
    end

    for _, configId in ipairs(sortedConfigIds) do
        local preTalentId = self._Control:GetTalentGroupPreTalentId(configId)
        if XTool.IsNumberValid(preTalentId) then
            local column = parentMap[preTalentId]
            if column then
                local talentId = self._Control:GetTalentGroupTalentId(configId)
                table.insert(column.ChildTalentIds, talentId)
            end
        end
    end

    return result
end

---@param nodeGrid XUiGridDlcRelinkCharacterTalentNode
function XUiGridDlcRelinkCharacterTalentGroup:OnNodeClick(nodeGrid)
    if self.NodeClickCb then
        self.NodeClickCb(nodeGrid)
    end
end

return XUiGridDlcRelinkCharacterTalentGroup
