local XUiDlcRelinkBubbleTip = require("XUi/XUiDlcRelink/Common/XUiDlcRelinkBubbleTip")
local XUiPanelRoleModel = require("XUi/XUiCharacter/XUiPanelRoleModel")
local XUiGridDlcRelinkCharacter = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacter")
---@class XUiDlcRelinkCharacter : XLuaUi
---@field private _Control XDlcRelinkControl
---@field PanelDrag XDrag
local XUiDlcRelinkCharacter = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkCharacter")

-- 养成模块页签：1详情 2装备 3天赋
local TabIndex = { Info = 1, Equip = 2, Talent = 3 }

function XUiDlcRelinkCharacter:OnAwake()
    self.PanelEmptyList.gameObject:SetActiveEx(false)
    self.GridCharacter.gameObject:SetActiveEx(false)
    self.PanelInfo.gameObject:SetActiveEx(false)
    self.PanelEquip.gameObject:SetActiveEx(false)
    self.PanelTalent.gameObject:SetActiveEx(false)
    self.PanelLevelUpDetail.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    local itemIds = { XDataCenter.ItemManager.ItemId.DlcRelinkGameplayCoin }
    ---@type XUiPanelActivityAsset
    self.AssetPanel = XUiHelper.NewPanelActivityAssetSafe(itemIds, self.PanelSpecialTool, self, nil, function(data, index)
        local itemId = itemIds[index]
        XLuaUiManager.Open("UiDlcRelinkPopupItemDetail", itemId)
    end)
end

function XUiDlcRelinkCharacter:OnStart(characterId)
    -- 设置自动关闭
    self:SetAutoCloseInfo(self._Control:GetActivityEndTime(), function(isClose)
        if isClose then
            self._Control:HandleActivityEnd()
        end
    end)

    self.OriginalCharacterId = characterId
    self.CurSelectCharacterId = characterId
    self.CurGrowthTabIndex = TabIndex.Info
    self.IsLevelUpDetailShow = false -- 是否处于等级升级详情页

    self:InitSceneModel()
    self:InitDynamicTable()
    self:InitGrowthTab()
end

function XUiDlcRelinkCharacter:OnEnable()
    self:SetupDynamicTable()
end

function XUiDlcRelinkCharacter:OnDisable()
    self:StopTalentDetailLayoutAnimation()
end

function XUiDlcRelinkCharacter:InitSceneModel()
    ---@type UnityEngine.Transform
    local root = self.UiModelGo.transform
    self.PanelRoleModel1 = XUiHelper.TryGetComponent(root, "UiNearRoot/PanelRoleModel1")
    self.UiCamFarCharacter = XUiHelper.TryGetComponent(root, "UiFarRoot/UiCamFarCharacter")
    self.UiCamNearCharacter = XUiHelper.TryGetComponent(root, "UiNearRoot/UiCamNearCharacter")
    if self.UiCamFarCharacter then
        self.UiCamFarCharacter.gameObject:SetActiveEx(true)
    end
    if self.UiCamNearCharacter then
        self.UiCamNearCharacter.gameObject:SetActiveEx(true)
    end
end

function XUiDlcRelinkCharacter:InitDynamicTable()
    local XDynamicTableNormal = require("XUi/XUiCommon/XUiDynamicTable/XDynamicTableNormal")
    self.DynamicTable = XDynamicTableNormal.New(self.ScrollView)
    self.DynamicTable:SetProxy(XUiGridDlcRelinkCharacter, self, handler(self, self.OnCharacterGridClick))
    self.DynamicTable:SetDelegate(self)
end

function XUiDlcRelinkCharacter:InitGrowthTab()
    self.PanelTabAll:Init({ self.BtnInfo, self.BtnEquip, self.BtnTalent }, handler(self, self.OnGrowthTabClick))
end

function XUiDlcRelinkCharacter:SetupDynamicTable()
    self.GrowthTabInit = false -- 每次重新进入/刷新，养成页签需重新触发选中
    self.CharacterIds = self._Control:GetCharacterIdList()
    local isEmpty = XTool.IsTableEmpty(self.CharacterIds)
    self.PanelEmptyList.gameObject:SetActiveEx(isEmpty)
    self.PanelCharacter.gameObject:SetActiveEx(not isEmpty)
    if isEmpty then
        return
    end
    -- 无效、不在列表或角色已锁定时，默认选择第一个已解锁角色
    if not XTool.IsNumberValid(self.CurSelectCharacterId) or not table.indexof(self.CharacterIds, self.CurSelectCharacterId) or not self._Control:CheckCharacterUnlock(self.CurSelectCharacterId) then
        self.CurSelectCharacterId = 0
        for _, characterId in ipairs(self.CharacterIds) do
            if self._Control:CheckCharacterUnlock(characterId) then
                self.CurSelectCharacterId = characterId
                break
            end
        end
    end
    local selectIndex = table.indexof(self.CharacterIds, self.CurSelectCharacterId) or 1
    self.DynamicTable:SetDataSource(self.CharacterIds)
    self.DynamicTable:ReloadDataASync(selectIndex)
end

---@param grid XUiGridDlcRelinkCharacter
function XUiDlcRelinkCharacter:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        local characterId = self.CharacterIds[index]
        grid:Refresh(characterId)
        grid:SetSelect(characterId == self.CurSelectCharacterId)
        grid:SetNow(self.OriginalCharacterId == characterId)
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        if not XTool.IsNumberValid(self.CurSelectCharacterId) then
            return
        end
        self:RefreshModel()
        self:RefreshGrowthPanel()
    end
end

---@param grid XUiGridDlcRelinkCharacter
function XUiDlcRelinkCharacter:OnCharacterGridClick(grid)
    local characterId = grid:GetCharacterId()
    -- 未解锁角色点击时，弹出解锁条件提示
    local isUnlock, desc = self._Control:CheckCharacterUnlock(characterId)
    if not isUnlock then
        self._Control:OpenCommonTipMsg(desc)
        return
    end
    if characterId == self.CurSelectCharacterId then
        return
    end
    self.CurSelectCharacterId = characterId
    -- 更新可见格子的选中态
    ---@type XUiGridDlcRelinkCharacter[]
    local grids = self.DynamicTable:GetGrids() or {}
    for _, visibleGrid in pairs(grids) do
        visibleGrid:SetSelect(visibleGrid:GetCharacterId() == characterId)
    end
    self:RefreshModel()
    -- 处于等级升级详情页时，点击左侧角色刷新详情页；否则刷新养成区
    if self.IsLevelUpDetailShow then
        self:RefreshPanelLevelUpDetail()
    else
        self:RefreshGrowthPanel()
    end
end

function XUiDlcRelinkCharacter:RefreshModel()
    if not self.RoleModel then
        ---@type XUiPanelRoleModel
        self.RoleModel = XUiPanelRoleModel.New(self.PanelRoleModel1, self.Name, nil, true)
    end
    self.RoleModel:ShowRoleModel()
    self.LevelUpEffectAnchor = nil
    local fashionId = XMVCA.XDlcRelink:GetCharacterFashionId(self.CurSelectCharacterId)
    local weaponId = XMVCA.XDlcRelink:GetCharacterWeaponId(self.CurSelectCharacterId)
    self.RoleModel:UpdateRobotModel(nil, self.CurSelectCharacterId, nil, fashionId, weaponId, function(model)
        self.PanelDrag.Target = model.transform
        self.LevelUpEffectAnchor = model.transform:FindTransform("Bip001Pelvis")
    end, nil, self.PanelRoleModel1, self.Name)
end

function XUiDlcRelinkCharacter:SyncLevelUpEffectPosition(effect)
    -- 起播时模型仍在加载，就用展示挂点定位。
    local anchor = self.LevelUpEffectAnchor
    if XTool.UObjIsNil(anchor) then
        anchor = self.PanelRoleModel1
    end
    XUiHelper.SetUiObjectPositionTo3D(nil, effect, self.UiModel.UiNearCamera, anchor)
end

-- 选中角色后刷新养成区（养成模块页签：详情/装备/天赋）
function XUiDlcRelinkCharacter:RefreshGrowthPanel()
    if not self.GrowthTabInit then
        self.GrowthTabInit = true
        self.PanelTabAll:SelectIndex(self.CurGrowthTabIndex or TabIndex.Info) -- 首次触发页签回调
    else
        self:RefreshCurGrowthPage() -- 切换角色：保持当前页签选中项，刷新当前页
    end
end

-- 养成页签点击
function XUiDlcRelinkCharacter:OnGrowthTabClick(index)
    self.CurGrowthTabIndex = index
    if index == TabIndex.Info then
        self:ClosePanelEquip()
        self:ClosePanelTalent()
    elseif index == TabIndex.Equip then
        self:ClosePanelInfo()
        self:ClosePanelTalent()
    elseif index == TabIndex.Talent then
        self:ClosePanelInfo()
        self:ClosePanelEquip()
    end
    if self.IsLevelUpDetailShow then
        self:ClosePanelLevelUpDetail()
    end
    self:RefreshCurGrowthPage()
end

-- 切换到角色装备页签
function XUiDlcRelinkCharacter:SwitchToEquipTab()
    if self.CurGrowthTabIndex == TabIndex.Equip then
        return
    end
    self.PanelTabAll:SelectIndex(TabIndex.Equip)
end

-- 切换到角色天赋页签
function XUiDlcRelinkCharacter:SwitchToTalentTab()
    if self.CurGrowthTabIndex == TabIndex.Talent then
        return
    end
    self.PanelTabAll:SelectIndex(TabIndex.Talent)
end

function XUiDlcRelinkCharacter:RefreshCurGrowthPage()
    local index = self.CurGrowthTabIndex or TabIndex.Info
    if index == TabIndex.Info then
        self:RefreshPanelInfo()
    elseif index == TabIndex.Equip then
        self:RefreshPanelEquip()
    elseif index == TabIndex.Talent then
        self:RefreshPanelTalent()
    end
end

-- 详情页
function XUiDlcRelinkCharacter:RefreshPanelInfo()
    if not self.PanelInfoNode then
        local XUiPanelDlcRelinkCharacterInfo = require("XUi/XUiDlcRelink/Room/Character/Panel/XUiPanelDlcRelinkCharacterInfo")
        ---@type XUiPanelDlcRelinkCharacterInfo
        self.PanelInfoNode = XUiPanelDlcRelinkCharacterInfo.New(self.PanelInfo, self)
    end
    self.PanelInfoNode:Open()
    self.PanelInfoNode:Refresh(self.CurSelectCharacterId)
end

function XUiDlcRelinkCharacter:ClosePanelInfo()
    if self.PanelInfoNode then
        self.PanelInfoNode:Close()
    else
        self.PanelInfo.gameObject:SetActiveEx(false)
    end
end

-- 装备页
function XUiDlcRelinkCharacter:RefreshPanelEquip()
    if not self.PanelEquipNode then
        local XUiPanelDlcRelinkCharacterEquip = require("XUi/XUiDlcRelink/Room/Character/Panel/XUiPanelDlcRelinkCharacterEquip")
        ---@type XUiPanelDlcRelinkCharacterEquip
        self.PanelEquipNode = XUiPanelDlcRelinkCharacterEquip.New(self.PanelEquip, self)
    end
    self.PanelEquipNode:Open()
    self.PanelEquipNode:Refresh(self.CurSelectCharacterId)
end

function XUiDlcRelinkCharacter:ClosePanelEquip()
    if self.PanelEquipNode then
        self.PanelEquipNode:Close()
    else
        self.PanelEquip.gameObject:SetActiveEx(false)
    end
end

-- 天赋页
function XUiDlcRelinkCharacter:RefreshPanelTalent()
    if not self.PanelTalentNode then
        local XUiPanelDlcRelinkCharacterTalent = require("XUi/XUiDlcRelink/Room/Character/Panel/XUiPanelDlcRelinkCharacterTalent")
        ---@type XUiPanelDlcRelinkCharacterTalent
        self.PanelTalentNode = XUiPanelDlcRelinkCharacterTalent.New(self.PanelTalent, self)
    end
    self.PanelTalentNode:Open()
    self.PanelTalentNode:Refresh(self.CurSelectCharacterId)
    self:ResetTalentDetailLayout()
end

function XUiDlcRelinkCharacter:ClosePanelTalent()
    if self.PanelTalentNode then
        local wasShown = self.PanelTalentNode:IsNodeShow()
        self.PanelTalentNode:Close()
        if wasShown then
            self:ResetTalentDetailLayout()
        end
    else
        self.PanelTalent.gameObject:SetActiveEx(false)
    end
end

-- 等级升级详情页
function XUiDlcRelinkCharacter:RefreshPanelLevelUpDetail()
    self.IsLevelUpDetailShow = true
    self.PanelRight.gameObject:SetActiveEx(false)
    if not self.PanelLevelUpDetailNode then
        local XUiPanelDlcRelinkCharacterLevelUpDetail = require("XUi/XUiDlcRelink/Room/Character/Panel/XUiPanelDlcRelinkCharacterLevelUpDetail")
        ---@type XUiPanelDlcRelinkCharacterLevelUpDetail
        self.PanelLevelUpDetailNode = XUiPanelDlcRelinkCharacterLevelUpDetail.New(self.PanelLevelUpDetail, self)
    end
    self.PanelLevelUpDetailNode:Open()
    self.PanelLevelUpDetailNode:Refresh(self.CurSelectCharacterId)
end

function XUiDlcRelinkCharacter:ClosePanelLevelUpDetail()
    self.IsLevelUpDetailShow = false
    self.PanelRight.gameObject:SetActiveEx(true)
    if self.PanelLevelUpDetailNode then
        self.PanelLevelUpDetailNode:Close()
    else
        self.PanelLevelUpDetail.gameObject:SetActiveEx(false)
    end
end

--region 天赋详情布局
-- 进入天赋详情：隐藏养成模块页签，角色列表整体向左移动
---@param isShow boolean 是否处于天赋详情
---@param callback function 动画结束回调，参数为是否正常完成
---@param beginCallback function 动画开始回调
function XUiDlcRelinkCharacter:SetTalentDetailLayout(isShow, callback, beginCallback)
    self:StopTalentDetailLayoutAnimation()
    self.PanelTabAll.gameObject:SetActiveEx(not isShow)
    local animName = isShow and "PanelMoveToLeft" or "PanelMoveToRight"
    -- 排队期间也拦截输入，起播后由 PlayAnimationWithMask 接管。
    XLuaUiManager.SetMask(true, self.Name)
    self._TalentDetailLayoutTimerId = XScheduleManager.ScheduleNextFrame(function()
        self._TalentDetailLayoutTimerId = nil
        if not XTool.UObjIsNil(self.GameObject) then
            self:PlayAnimationWithMask(animName, callback, beginCallback)
        end
        XLuaUiManager.SetMask(false, self.Name)
    end)
end

-- 停止天赋详情布局动画
function XUiDlcRelinkCharacter:StopTalentDetailLayoutAnimation()
    if self._TalentDetailLayoutTimerId then
        XScheduleManager.UnSchedule(self._TalentDetailLayoutTimerId)
        self._TalentDetailLayoutTimerId = nil
        XLuaUiManager.SetMask(false, self.Name)
    end
    self:StopAnimation("PanelMoveToLeft", false, false)
    self:StopAnimation("PanelMoveToRight", false, false)
end

-- 重置天赋详情布局
function XUiDlcRelinkCharacter:ResetTalentDetailLayout()
    self:StopTalentDetailLayoutAnimation()
    self.PanelTabAll.gameObject:SetActiveEx(true)
    self:ForceSkipToEndAnimation("PanelMoveToRight")
end
--endregion

function XUiDlcRelinkCharacter:RegisterUiEvents()
    self.BtnBack:AddEventListener(handler(self, self.OnBtnBackClick))
    if self.BtnDetailClose then
        self.BtnDetailClose:AddEventListener(handler(self, self.OnBtnDetailCloseClick))
    end
end

function XUiDlcRelinkCharacter:OnBtnBackClick()
    -- 天赋页签且打开了天赋详情时，先关闭天赋详情
    if self.CurGrowthTabIndex == TabIndex.Talent and self.PanelTalentNode and self.PanelTalentNode:IsTalentDetailShow() then
        self.PanelTalentNode:CloseTalentDetail()
        return
    end
    self:Close()
end

--region 气泡详情
-- 显示说明气泡
---@param targetTransform UnityEngine.RectTransform
---@param desc string|nil 说明文本
function XUiDlcRelinkCharacter:OnShowPanelDetail(targetTransform, desc)
    XUiDlcRelinkBubbleTip.Show(self, targetTransform, desc)
end

function XUiDlcRelinkCharacter:OnBtnDetailCloseClick()
    XUiDlcRelinkBubbleTip.Hide(self)
end
--endregion

return XUiDlcRelinkCharacter
