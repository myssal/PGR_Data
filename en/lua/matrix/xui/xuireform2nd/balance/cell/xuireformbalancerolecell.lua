-- ======== AUTO FIELDS BEGIN ========
---@class XUiReformBalanceRoleCell : XUiNode
---@field private _Control XReformControl
---@field BtnRoleBalance XUiComponent.XUiButton
---@field GoPanelNor UnityEngine.RectTransform
---@field RImgHead UnityEngine.UI.RawImage
---@field ImgRoleEnhance UnityEngine.RectTransform
---@field BalanceHightGlow UnityEngine.RectTransform
---@field ImgSelect UnityEngine.RectTransform
---@field ImgRoleLock UnityEngine.RectTransform
---@field TagWeight UnityEngine.RectTransform
---@field TxtWeightNum UnityEngine.UI.Text
---@field TxtName UnityEngine.UI.Text
---@field TagPower UiObject
-- ======== AUTO FIELDS END ========
--- 4.9 天平角色砝码格（我方角色 / 敌方怪物共用，靠 side 区分取数据源）
local XUiReformBalanceRoleCell = XClass(XUiNode, "XUiReformBalanceRoleCell")

function XUiReformBalanceRoleCell:OnStart()
    self.BtnRoleBalance:AddEventListener(handler(self, self.OnBtnRoleBalanceClick))
    -- 播放动效的时候会添加一个Mask，添加完Mask后EventSystem下一轮射线发现按钮点不到了，然后触发OnPointerEx，
    -- OnPointerExit 会切按钮状态 -> ResetButtonObj 关掉 GoPanelNor -> 正在播的强化动效被 Stop，太抽象了这个Bug
    self.BtnRoleBalance.ExitCheck = false
end

--- 由 XTool.UpdateDynamicItem 驱动
---@param massId number
function XUiReformBalanceRoleCell:Update(massId)
    self._MassId = massId
    local balanceControl = self._Control:GetBalanceControl()
    local massConfig = balanceControl:GetBalanceMass(massId)

    self.TxtWeightNum.text = balanceControl:GetWeightMass(massId)
    self:RefreshTarget(massConfig.TargetId)
    self:RefreshSelectState()
end

--- 我方角色显示单条战力，敌方怪物按 Label 克隆多条特性标签
function XUiReformBalanceRoleCell:RefreshTarget(targetId)
    local configControl = self._Control:GetBalanceControl()
    if self.Parent:IsCostSide() then
        local mobConfig = configControl:GetBalanceMob(targetId)
        self.RImgHead:SetRawImage(mobConfig.HeadIcon)
        self.TxtName.text = mobConfig.Name
        self:RefreshTags(mobConfig.Label)
        return
    end

    local characterConfig = configControl:GetBalanceCharacter(targetId)
    self.RImgHead:SetRawImage(configControl:GetCharacterShowHeadIcon(characterConfig))
    self.TxtName.text = XMVCA.XCharacter:GetCharacterLogName(XRobotManager.GetCharacterId(characterConfig.RobotId))
    self:RefreshTags({ configControl:GetCharacterShowAbility(characterConfig) })
end

---@param labels string[]|nil
function XUiReformBalanceRoleCell:RefreshTags(labels)
    labels = labels or table.empty
    self._TagGrids = XUiHelper.RefreshUiObjectList(self._TagGrids, self.TagPower.transform.parent, self.TagPower, #labels,
        function(index, grid)
            grid.TxtPower.text = labels[index]
        end)
end

function XUiReformBalanceRoleCell:RefreshSelectState()
    local balanceControl = self._Control:GetBalanceControl()
    local isSelected = balanceControl:IsWeightSelected(self._MassId)
    self.ImgRoleLock.gameObject:SetActiveEx(balanceControl:IsFixedWeight(self._MassId))
    self.ImgSelect.gameObject:SetActiveEx(isSelected)
end

--- 强化标：完美配平时亮（由所在列表统一驱动）
---@param isEnhanced boolean
function XUiReformBalanceRoleCell:SetEnhanced(isEnhanced)
    self.ImgRoleEnhance.gameObject:SetActiveEx(isEnhanced)
end

--- 高亮动效（完美配平时由所在列表统一触发）
--- 播放期间上遮罩防点击/拖动打断；遮罩是计数开关，结束回调里必须配对关掉
function XUiReformBalanceRoleCell:PlayHightGlow()
    XLuaUiManager.SetMask(true)
    self.BalanceHightGlow:PlayTimelineAnimation(function()
        XLuaUiManager.SetMask(false)
    end)
end

function XUiReformBalanceRoleCell:GetMassId()
    return self._MassId
end

function XUiReformBalanceRoleCell:OnBtnRoleBalanceClick()
    self.Parent:OnRoleCellClick(self)
end

return XUiReformBalanceRoleCell
