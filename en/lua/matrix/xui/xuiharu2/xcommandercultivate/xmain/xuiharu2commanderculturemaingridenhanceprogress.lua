-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainGridEnhanceProgress: XUiNode
---@field ImgCowndown UnityEngine.UI.Image
---@field RImgPartIcon UnityEngine.UI.RawImage
---@field TxtProgress UnityEngine.UI.Text
---@field TxtMax UnityEngine.UI.Text
---@field Grid2 XUiComponent.XUiStateControl
---@field Grid1 XUiComponent.XUiStateControl
---@field BtnClick XUiComponent.XUiButton
---@field GridBar UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainGridEnhanceProgress = XClass(XUiNode, "XUiHaru2CommanderCultureMainGridEnhanceProgress")

function XUiHaru2CommanderCultureMainGridEnhanceProgress:OnStart(index)
    self._Index = index
    self._Grids = {}

    -- Grid1/Grid2只作为克隆模板，本体隐藏（否则会以默认状态残留在条上）
    self.Grid1.gameObject:SetActiveEx(false)
    self.Grid2.gameObject:SetActiveEx(false)
    self.Grid3.gameObject:SetActiveEx(false)

    self.BtnClick:AddEventListener(Handler(self, self.OnBtnClick))
end

function XUiHaru2CommanderCultureMainGridEnhanceProgress:OnEnable()
end

function XUiHaru2CommanderCultureMainGridEnhanceProgress:OnDisable()
end

function XUiHaru2CommanderCultureMainGridEnhanceProgress:OnDestroy()
end

function XUiHaru2CommanderCultureMainGridEnhanceProgress:OnBtnClick()
    self.Parent:OnGridProgressClick(self._Index, self.Transform)
end

---@param entity XCommanderModuleEntity
function XUiHaru2CommanderCultureMainGridEnhanceProgress:Refresh(entity)
    if not entity then
        return
    end

    local level = entity:GetLevel()
    local maxLevel = entity:GetMaxLevel()
    local icon = entity:GetIcon()

    if not string.IsNilOrEmpty(icon) then
        self.RImgPartIcon:SetImage(icon)
    end

    self.TxtProgress.text = level
    self.TxtMax.text = string.format("/%s", tostring(maxLevel))
    self:RefreshFillAmount(level, maxLevel, entity)
end

function XUiHaru2CommanderCultureMainGridEnhanceProgress:RefreshFillAmount(level, maxLevel, entity)
    for i = 1, maxLevel do
        local grid = self._Grids[i]

        if not grid then
            -- 奇偶交替使用两种样式模板；克隆后必须写入缓存，否则每次刷新都会重复克隆叠加
            local templateUi = i % 2 == 1 and self.Grid1 or self.Grid2

            if entity:IsShowSkillLevel(i) and self.Grid3 then
                templateUi = self.Grid3
            end

            grid = XUiHelper.Instantiate(templateUi, self.GridBar)
            self._Grids[i] = grid
        end

        grid.gameObject:SetActiveEx(true)

        if i <= level then
            grid:ChangeState("Normal")
        else
            grid:ChangeState("Empty")
        end
    end

    -- 超出当前模块上限的格子隐藏（版本切换复用节点时防残留）
    for i = maxLevel + 1, #self._Grids do
        self._Grids[i].gameObject:SetActiveEx(false)
    end
end

return XUiHaru2CommanderCultureMainGridEnhanceProgress
