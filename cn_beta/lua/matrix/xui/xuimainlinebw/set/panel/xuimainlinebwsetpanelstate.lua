---@class XMainLineBWSetStateGrid
---@field TxtName UnityEngine.UI.Text 状态名称
---@field TxtSkillDesc UnityEngine.UI.Text 基础状态说明
---@field Image UnityEngine.UI.RawImage 状态图标

---@class XUiMainLineBWSetPanelState : XUiNode
---@field Parent XUiMainLineBWSetPanelStageInfo
---@field _Control XMainLineBWControl
---@field PanelStateOwn UnityEngine.RectTransform 我方状态区域
---@field PanelStateEnemy UnityEngine.RectTransform 敌方状态区域
---@field PanelNoneOwn UnityEngine.RectTransform 我方无状态提示
---@field PanelNoneEnemy UnityEngine.RectTransform 敌方无状态提示
---@field GridStateOwn UnityEngine.Component 我方状态模板
---@field GridStateEnemy UnityEngine.Component 敌方状态模板
---@field private _OwnStateGrids XMainLineBWSetStateGrid[] 可复用的我方状态UiObject绑定表
---@field private _EnemyStateGrids XMainLineBWSetStateGrid[] 可复用的敌方状态UiObject绑定表
local XUiMainLineBWSetPanelState = XClass(XUiNode, "XUiMainLineBWSetPanelState")

---当前接口没有层数，使用首个非空配置描述作为基础说明。
---@param descriptions userdata C# IReadOnlyList<string>
---@return string
local function GetBaseDescription(descriptions)
    for index = 0, descriptions.Count - 1 do
        local description = descriptions[index]
        if not string.IsNilOrEmpty(description) then
            return description
        end
    end
    return ""
end

---建立条目缓存，组件显隐在初始化阶段设置。
function XUiMainLineBWSetPanelState:OnStart()
    self._OwnStateGrids = {}
    self._EnemyStateGrids = {}
    self:InitComponents()
end

---保留两侧标题，隐藏条目模板和首次查询前的空提示。
function XUiMainLineBWSetPanelState:InitComponents()
    self.PanelStateOwn.gameObject:SetActiveEx(true)
    self.PanelStateEnemy.gameObject:SetActiveEx(true)
    self.GridStateOwn.gameObject:SetActiveEx(false)
    self.GridStateEnemy.gameObject:SetActiveEx(false)
    self.PanelNoneOwn.gameObject:SetActiveEx(false)
    self.PanelNoneEnemy.gameObject:SetActiveEx(false)
end

---每次进入页签重新获取状态快照。
function XUiMainLineBWSetPanelState:OnEnable()
    self:Refresh()
end

---两侧分别查询，避免绑定当前角色与锁定目标的旧状态。
function XUiMainLineBWSetPanelState:Refresh()
    self:RefreshOwnStates()
    self:RefreshEnemyStates()
end

---查询并刷新当前角色的状态列表。
function XUiMainLineBWSetPanelState:RefreshOwnStates()
    local configs = self._Control:QueryCurrentPlayerBuffDisplayConfigs()
    self:_RefreshStateList(configs, self._OwnStateGrids, self.GridStateOwn, self.PanelNoneOwn)
end

---刷新锁定敌人的状态列表，未锁定时显示现有空提示。
function XUiMainLineBWSetPanelState:RefreshEnemyStates()
    local configs = self._Control:QueryLockTargetBuffDisplayConfigs()
    self:_RefreshStateList(configs, self._EnemyStateGrids, self.GridStateEnemy, self.PanelNoneEnemy)
end

---列表工具原地更新已初始化的缓存；空列表仍需刷新，以隐藏旧条目。
---@param configs XMainLineBWBuffDisplayConfig[]
---@param grids XMainLineBWSetStateGrid[]
---@param gridTemplate UnityEngine.Component
---@param emptyPanel UnityEngine.RectTransform
function XUiMainLineBWSetPanelState:_RefreshStateList(configs, grids, gridTemplate, emptyPanel)
    local refreshGrid = function(index, grid)
        local config = configs[index]
        self:RefreshStateGrid(grid, config)
    end
    local configCount = #configs
    local isEmpty = configCount == 0
    XUiHelper.RefreshUiObjectList(grids, gridTemplate.transform.parent, gridTemplate, configCount, refreshGrid)
    emptyPanel.gameObject:SetActiveEx(isEmpty)
end

---覆盖复用条目的文本和图标显隐，避免空配置残留旧内容。
---@param grid XMainLineBWSetStateGrid 状态条目UiObject绑定表
---@param config XMainLineBWBuffDisplayConfig
function XUiMainLineBWSetPanelState:RefreshStateGrid(grid, config)
    local description = GetBaseDescription(config.DetailDesc)
    local hasIcon = not string.IsNilOrEmpty(config.Icon)
    grid.TxtName.text = config.Name
    grid.TxtSkillDesc.text = description
    grid.Image.gameObject:SetActiveEx(hasIcon)
    if hasIcon then
        grid.Image:SetRawImage(config.Icon)
    end
end

return XUiMainLineBWSetPanelState
