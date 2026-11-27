local XUiGridDlcRelinkChooseModeBoss = require("XUi/XUiDlcRelink/Room/ChooseMode/Grid/XUiGridDlcRelinkChooseModeBoss")

---@class XUiGridDlcRelinkChooseModeBossLayout : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiPanelDlcRelinkChooseModeFight
local XUiGridDlcRelinkChooseModeBossLayout = XClass(XUiNode, "XUiGridDlcRelinkChooseModeBossLayout")

function XUiGridDlcRelinkChooseModeBossLayout:OnStart()
    self.GridBoss.gameObject:SetActiveEx(false)
    self.PanelLock.gameObject:SetActiveEx(false)
    ---@type XUiGridDlcRelinkChooseModeBoss[]
    self.BossGridList = {}
end

---@param chapterId number 章节Id
function XUiGridDlcRelinkChooseModeBossLayout:Refresh(chapterId)
    self.ChapterId = chapterId
    -- 背景图
    self.Bg:SetRawImageEx(self._Control:GetClientConfig("ChooseModeBossLayoutBg", chapterId))
    self.BgTitle:SetRawImageEx(self._Control:GetClientConfig("ChooseModeBossLayoutBgTitle", chapterId))
    -- 章节标题
    self.TxtName.text = self._Control:GetChapterName(chapterId)
    local txtColor = self._Control:GetClientConfig("ChooseModeBossLayoutTitleColor", chapterId)
    self.TxtName.color = XUiHelper.Hexcolor2Color(txtColor)
    self:RefreshBossGridList()
    self:RefreshLockState()
end

function XUiGridDlcRelinkChooseModeBossLayout:RefreshBossGridList()
    local levelIds = self._Control:GetChapterLevelIds(self.ChapterId)
    if XTool.IsTableEmpty(levelIds) then
        self.PanelBoss.gameObject:SetActiveEx(false)
        return
    end
    self.PanelBoss.gameObject:SetActiveEx(true)
    for index, levelId in ipairs(levelIds) do
        local grid = self.BossGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridBoss, self.Content)
            grid = XUiGridDlcRelinkChooseModeBoss.New(go, self)
            self.BossGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(levelId)
    end
    for index = #levelIds + 1, #self.BossGridList do
        local grid = self.BossGridList[index]
        if grid then
            grid:Close()
        end
    end
end

function XUiGridDlcRelinkChooseModeBossLayout:RefreshLockState()
    local isUnlock, desc = self._Control:CheckChapterUnlock(self.ChapterId)
    self.PanelLock.gameObject:SetActiveEx(not isUnlock)
    if not isUnlock then
        self.TxtCompletedNum.text = desc
    end
end

-- 按关卡Id取本章节的卡片
---@return XUiGridDlcRelinkChooseModeBoss
function XUiGridDlcRelinkChooseModeBossLayout:GetBossGridByLevelId(levelId)
    for _, grid in pairs(self.BossGridList) do
        if grid:IsNodeShow() and grid:GetLevelId() == levelId then
            return grid
        end
    end
    return nil
end

-- 按选中列表刷新本章节所有关卡卡片的选中态
---@param levelIds number[] 当前选中的关卡Id列表
---@param isMultiMode boolean 是否多选模式
function XUiGridDlcRelinkChooseModeBossLayout:SetSelect(levelIds, isMultiMode)
    levelIds = levelIds or {}
    for _, grid in pairs(self.BossGridList) do
        local isSelect = table.contains(levelIds, grid:GetLevelId())
        grid:SetSelect(isSelect, isMultiMode)
    end
end

return XUiGridDlcRelinkChooseModeBossLayout
