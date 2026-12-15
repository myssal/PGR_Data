---@class XUiMainLineBWSetPanelOperation : XUiNode
---@field Parent XUiMainLineBWSetPanelStageInfo
---@field _Control XMainLineBWControl
---@field PanelSkillInfos UnityEngine.UI.ScrollRect 技能说明滚动区域
---@field Content UnityEngine.RectTransform 技能条目容器
---@field GridSkillInfo UnityEngine.Component 技能说明模板
---@field PanelNpc XUiButtonGroup 角色选择按钮组
---@field Npc UiObject 角色条目模板
---@field private _NpcGrids table[] 动态角色条目UiObject缓存
---@field private _NpcConfigs XTableBigWorldNpcSkillDisplay[] 当前队伍的展示配置
---@field private _SelectedNpcIndex number 当前角色索引，空队伍仍保持首位索引
---@field private _SkillInfoGrids table[] 技能条目UiObject缓存
local XUiMainLineBWSetPanelOperation = XClass(XUiNode, "XUiMainLineBWSetPanelOperation")

---建立运行时状态，角色与技能条目缓存随面板复用。
function XUiMainLineBWSetPanelOperation:OnStart()
    self._NpcGrids = {}
    self._NpcConfigs = {}
    self._SelectedNpcIndex = 1
    self._SkillInfoGrids = {}
    self:InitComponents()
end

---首次刷新前隐藏模板及占位区域，按钮组随当前角色列表更新。
function XUiMainLineBWSetPanelOperation:InitComponents()
    self.Npc.gameObject:SetActiveEx(false)
    self.PanelSkillInfos.gameObject:SetActiveEx(false)
    self.PanelNpc.gameObject:SetActiveEx(false)
end

---每次显示时读取最新队伍，默认展示第一位角色。
function XUiMainLineBWSetPanelOperation:OnEnable()
    self._NpcConfigs = self._Control:QueryTeamNpcSkillDisplayConfigs()
    self._SelectedNpcIndex = 1

    self:Refresh()
end

---分别刷新角色入口和当前角色技能说明。
function XUiMainLineBWSetPanelOperation:Refresh()
    self:RefreshNpcButtons()
    self:RefreshSkillInfo()
end

---按配置数量复用角色条目，按钮组只登记本次有效按钮。
function XUiMainLineBWSetPanelOperation:RefreshNpcButtons()
    local npcCount = #self._NpcConfigs
    ---@type XUiComponent.XUiButton[]
    local buttons = {}
    local refreshGrid = function(index, grid)
        local config = self._NpcConfigs[index]
        grid.TogPortrait:SetSprite(config.HeadIcon)
        buttons[index] = grid.Button
    end
    self._NpcGrids = XUiHelper.RefreshUiObjectList(self._NpcGrids, self.PanelNpc.transform, self.Npc, npcCount, refreshGrid)

    local onNpcClick = handler(self, self.OnNpcClick)
    self.PanelNpc:Init(buttons, onNpcClick)
    local hasNpcs = npcCount > 0
    self.PanelNpc.gameObject:SetActiveEx(hasNpcs)
    if hasNpcs then
        -- 只设置选中态，详情由Refresh显式刷新。
        self.PanelNpc:SelectIndex(self._SelectedNpcIndex, false)
    end
end

---切换说明内容，不修改战斗操控角色。
---@param index number 角色按钮索引
function XUiMainLineBWSetPanelOperation:OnNpcClick(index)
    if not self._NpcConfigs[index] then
        local message = string.format("主线操作说明：角色按钮索引%s无对应配置", index)
        XLog.Error(message)
        return
    end
    if self._SelectedNpcIndex == index then
        return
    end

    self._SelectedNpcIndex = index
    self:RefreshSkillInfo()
end

---转换技能文案中的换行标记并刷新条目和滚动位置，空队伍时清除旧内容。
function XUiMainLineBWSetPanelOperation:RefreshSkillInfo()
    local config = self._NpcConfigs[self._SelectedNpcIndex]
    local skillCount = config and #config.SkillTitles or 0

    local refreshGrid = function(index, grid)
        local skillTitle = XUiHelper.ReplaceTextNewLine(config.SkillTitles[index])
        local skillContent = XUiHelper.ReplaceTextNewLine(config.SkillContents[index])
        grid.TxtSkillName.text = skillTitle
        grid.TxtSkillbrief.text = skillContent
    end
    self._SkillInfoGrids = XUiHelper.RefreshUiObjectList(self._SkillInfoGrids, self.Content, self.GridSkillInfo, skillCount, refreshGrid)

    local hasSkills = skillCount > 0
    self.PanelSkillInfos.gameObject:SetActiveEx(hasSkills)
    self.PanelSkillInfos:StopMovement()
    if hasSkills then
        CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.Content)
        self.PanelSkillInfos.verticalNormalizedPosition = 1
    end
end

return XUiMainLineBWSetPanelOperation
