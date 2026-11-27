--region 声明

-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridPredictionNameplate : XUiNode
---@field ImgRoleSelect UnityEngine.RectTransform
---@field PanelNameplate UnityEngine.RectTransform
---@field TxtDangqian UnityEngine.RectTransform
---@field Red UnityEngine.RectTransform
---@field BtnRole XUiComponent.XUiButton
---@field SelIconTime UnityEngine.RectTransform
---@field GridNameplate XUiComponent.XUiButton
---@field GridNameplate_Champion XUiComponent.XUiButton
---@field SelIconResident UnityEngine.RectTransform
-- ======== AUTO FIELDS END ========
---@field private _TitleId number|nil 当前显示的铭牌Id，供点击回调取用
local XUiGridPredictionNameplate = XClass(XUiNode, "XUiGridPredictionNameplate")

--endregion 声明

--region 铭牌显示

function XUiGridPredictionNameplate:OnStart()
    self.GridNameplate.gameObject:SetActiveEx(false)
    self.GridNameplate_Champion.gameObject:SetActiveEx(false)
    self.Red.gameObject:SetActiveEx(false)
    self.SelIconResident.gameObject:SetActiveEx(false)
    --点击由动态列表的DYNAMIC_GRID_TOUCHED统一处理，关闭模板按钮防止拦截。
    self.BtnRole.gameObject:SetActiveEx(false)
    self:InitButtonListeners()
end

function XUiGridPredictionNameplate:Refresh(config)
    self._TitleId = config.TitleId
    local titleType = XMVCA.XRace.Enum.TitleType
    self.SelIconResident.gameObject:SetActiveEx(config.Type == titleType.SupportTeam or config.Type == titleType.Guess)
    local isChampion = self.Parent:IsChampionNameplate(config)
    local hasIcon = not string.IsNilOrEmpty(config.Icon)
    self.GridNameplate.gameObject:SetActiveEx(not isChampion and hasIcon)
    self.GridNameplate_Champion.gameObject:SetActiveEx(isChampion and hasIcon)
    if hasIcon then
        local grid = isChampion and self.GridNameplate_Champion or self.GridNameplate
        grid:SetRawImage(config.Icon)
    end
    self.ImgRoleSelect.gameObject:SetActiveEx(self.Parent:GetSelectedTitleId() == config.TitleId)
    self.TxtDangqian.gameObject:SetActiveEx(XMVCA.XRace:IsTitleWorn(config.TitleId))
    self.Red.gameObject:SetActiveEx(self.Parent:IsTitleUnread(config.TitleId))
end

--endregion 铭牌显示

--region 铭牌点击

---铭牌按钮覆盖在格子上，命中后事件在按钮层终止，格子根节点的点击组件收不到；
---故两个铭牌各自绑定点击并转接到宿主，与DYNAMIC_GRID_TOUCHED走同一处理。
function XUiGridPredictionNameplate:InitButtonListeners()
    self.GridNameplate:AddEventListener(handler(self, self.OnGridNameplateClick))
    self.GridNameplate_Champion:AddEventListener(handler(self, self.OnGridNameplateChampionClick))
end

function XUiGridPredictionNameplate:OnGridNameplateClick()
    self:_OnNameplateClick()
end

function XUiGridPredictionNameplate:OnGridNameplateChampionClick()
    self:_OnNameplateClick()
end

---两种样式的点击行为一致，统一转接宿主的铭牌点击处理
function XUiGridPredictionNameplate:_OnNameplateClick()
    if not XTool.IsNumberValid(self._TitleId) then
        return
    end
    self.Parent:OnTitleClicked(self._TitleId)
end

--endregion 铭牌点击

return XUiGridPredictionNameplate
