local XUiGridDlcRelinkEquipSlot = require("XUi/XUiDlcRelink/Equip/Grid/XUiGridDlcRelinkEquipSlot")
local XUiGridDlcRelinkCharacterEquipAttribute = require("XUi/XUiDlcRelink/Room/Character/Grid/XUiGridDlcRelinkCharacterEquipAttribute")
local XUiCommonRollingNumber = require("XUi/XUiCommon/XUiCommonRollingNumber")
---@class XUiPanelDlcRelinkCharacterEquip : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkCharacter
local XUiPanelDlcRelinkCharacterEquip = XClass(XUiNode, "XUiPanelDlcRelinkCharacterEquip")

function XUiPanelDlcRelinkCharacterEquip:OnStart()
    self.GridAttribute.gameObject:SetActiveEx(false)
    self.NoneAttr.gameObject:SetActiveEx(false)

    ---@type XUiGridDlcRelinkEquipSlot[]
    self.EquipSlotGridList = {}
    ---@type XUiGridDlcRelinkCharacterEquipAttribute[]
    self.EquipAttributeGridList = {}

    -- 当前装备评分（作为下次滚动的起始值）
    self.CurAbility = 0
    -- 评分滚动时长（秒）
    self.AbilityRollingDuration = self._Control:GetTonumberClientConfig("AbilityRollingDuration")
    ---@type XUiCommonRollingNumber
    self.AbilityRolling = XUiCommonRollingNumber.New(nil, handler(self, self.OnAbilityRollingRefresh), nil)

    self:RegisterUiEvents()
end

function XUiPanelDlcRelinkCharacterEquip:OnDestroy()
    if self.AbilityRolling then
        self.AbilityRolling:Kill()
        self.AbilityRolling = nil
    end
end

function XUiPanelDlcRelinkCharacterEquip:Refresh(characterId)
    -- 切换角色时直接显示评分（不滚动），同一角色养成变化时滚动
    local isSameCharacter = self.CharacterId == characterId
    self.CharacterId = characterId
    self:RefreshEquipSlots()
    self:RefreshTotalAbility(isSameCharacter)
    self:RefreshAttributes()
    self:RefreshBtn()
end

function XUiPanelDlcRelinkCharacterEquip:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_USE_EQUIP_PRESET,
    }
end

function XUiPanelDlcRelinkCharacterEquip:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_DLC_RELINK_USE_EQUIP_PRESET then
        if args[1] == self.CharacterId then
            self:Refresh(self.CharacterId)
        end
    end
end

--region 装备槽（固定 5 槽位 GridEquipSlot1~5）
function XUiPanelDlcRelinkCharacterEquip:RefreshEquipSlots()
    for index = 1, XEnumConst.DlcRelink.MaxEquipSlotIndex do
        local grid = self.EquipSlotGridList[index]
        if not grid then
            local slotGo = self[string.format("GridEquipSlot%d", index)]
            if not slotGo then
                XLog.Error("XUiPanelDlcRelinkCharacterInfo:RefreshPanelEquipment - GridEquipSlot" .. index .. " not found")
                return
            end
            grid = XUiGridDlcRelinkEquipSlot.New(slotGo, self, handler(self, self.OnEquipSlotGridClick))
            self.EquipSlotGridList[index] = grid
        end
        grid:Open()
        local equipUid = self._Control:GetEquipUidByCharacterId(self.CharacterId, index)
        grid:Refresh(equipUid, index)
        -- 存在"未查看且更强"的可穿戴装备时显示红点
        local hasRedDot = self._Control:CheckEquipSlotHasStrongerUnviewed(self.CharacterId, index)
        grid:SetRedDot(hasRedDot)
    end
end

---@param grid XUiGridDlcRelinkEquipSlot
function XUiPanelDlcRelinkCharacterEquip:OnEquipSlotGridClick(grid)
    local curCount = self._Control:GetEquipBagCurCountAndMaxCount()
    if curCount <= 0 then
        self._Control:OpenCommonTipText("EquipBagEmpty")
        return
    end
    XLuaUiManager.Open("UiDlcRelinkChangeEquipment", self.CharacterId, grid:GetSlotIndex())
end
--endregion

--region 装备评分
--- 刷新装备评分
---@param isRolling boolean 是否播放数字滚动效果
function XUiPanelDlcRelinkCharacterEquip:RefreshTotalAbility(isRolling)
    local ability = self._Control:GetEquipTotalAbilityByCharacterId(self.CharacterId)
    if isRolling and ability ~= self.CurAbility then
        self.TxtScore.text = self.CurAbility
        self.AbilityRolling:Play(self.CurAbility, ability, self.AbilityRollingDuration)
    else
        self.AbilityRolling:Kill()
        self.TxtScore.text = ability
    end
    self.CurAbility = ability
end

-- 评分数字滚动刷新回调
function XUiPanelDlcRelinkCharacterEquip:OnAbilityRollingRefresh(value)
    self.TxtScore.text = value
end
--endregion

--region 特性加成总览
function XUiPanelDlcRelinkCharacterEquip:RefreshAttributes()
    local equipDict = self._Control:GetWearEquipUidsByCharacterId(self.CharacterId)
    local totalAttributes = self._Control:GetEquipTotalAttributeList(self.CharacterId, XTool.CloneEx(equipDict))
    local isEmpty = XTool.IsTableEmpty(totalAttributes)
    self.NoneAttr.gameObject:SetActiveEx(isEmpty)

    for index, attribute in ipairs(totalAttributes) do
        local grid = self.EquipAttributeGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridAttribute, self.Attribute)
            grid = XUiGridDlcRelinkCharacterEquipAttribute.New(go, self)
            self.EquipAttributeGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(attribute, index)
    end

    for index = #totalAttributes + 1, #self.EquipAttributeGridList do
        local grid = self.EquipAttributeGridList[index]
        if grid then
            grid:Close()
        end
    end
end
--endregion

--region 刷新按钮
function XUiPanelDlcRelinkCharacterEquip:RefreshBtn()
    local isLocked = self._Control:IsPrepLocked()
    self.BtnCompose:SetDisable(isLocked)

    local equipInfoList = self._Control:CalcOneKeyEquipPlan(self.CharacterId)
    local _, hasAnyChange = self._Control:CheckOneKeyEquipPlanChanged(equipInfoList)
    self.BtnOneClickEquip:SetDisable(not hasAnyChange)
    self.BtnOneClickEquip:ShowReddot(hasAnyChange)
end

--endregion

--region 按钮
function XUiPanelDlcRelinkCharacterEquip:RegisterUiEvents()
    self.BtnLv:AddEventListener(handler(self, self.OnBtnLvClick))
    self.BtnCompose:AddEventListener(handler(self, self.OnBtnComposeClick))
    self.BtnPresets:AddEventListener(handler(self, self.OnBtnPresetsClick))
    self.BtnReplace:AddEventListener(handler(self, self.OnBtnReplaceClick))
    self.BtnOneClickEquip:AddEventListener(handler(self, self.OnBtnOneClickEquipClick))
end

-- 特性加成详情
function XUiPanelDlcRelinkCharacterEquip:OnBtnLvClick()
    local equipDict = self._Control:GetWearEquipUidsByCharacterId(self.CharacterId)
    if XTool.IsTableEmpty(equipDict) then
        self._Control:OpenCommonTipText("WearEquipEmpty")
        return
    end
    local totalAttributes = self._Control:GetEquipTotalAttributeList(self.CharacterId, XTool.CloneEx(equipDict))
    if XTool.IsTableEmpty(totalAttributes) then
        return
    end
    XLuaUiManager.Open("UiDlcRelinkPopupEquipAttributeDetail", self.CharacterId, totalAttributes)
end

-- 铸造装备
function XUiPanelDlcRelinkCharacterEquip:OnBtnComposeClick()
    if self._Control:IsPrepLocked() then
        self._Control:OpenCommonTipCode(XCode.RelinkPrepareLocked)
        return
    end
    XLuaUiManager.Open("UiDlcRelinkEquipCompose", true)
end

-- 装备预设
function XUiPanelDlcRelinkCharacterEquip:OnBtnPresetsClick()
    XLuaUiManager.Open("UiDlcRelinkPopupEquipPresets", self.CharacterId)
end

-- 更换
function XUiPanelDlcRelinkCharacterEquip:OnBtnReplaceClick()
    local curCount = self._Control:GetEquipBagCurCountAndMaxCount()
    if curCount <= 0 then
        self._Control:OpenCommonTipText("EquipBagEmpty")
        return
    end
    XLuaUiManager.Open("UiDlcRelinkChangeEquipment", self.CharacterId, XEnumConst.DlcRelink.EquipSlotIndex.FirstSlot)
end

-- 一键装配
function XUiPanelDlcRelinkCharacterEquip:OnBtnOneClickEquipClick()
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end

    local equipInfoList = self._Control:CalcOneKeyEquipPlan(self.CharacterId)
    local hasReplace, hasAnyChange = self._Control:CheckOneKeyEquipPlanChanged(equipInfoList)

    -- 没有任何变化时提示并返回
    if not hasAnyChange then
        self._Control:OpenCommonLeftTipDialog(self._Control:GetClientConfig("EquipOneClickWearNoChangeTip"))
        return
    end

    if hasReplace then
        local title = self._Control:GetClientConfig("TipTitle")
        local data = self._Control:GetClientConfigParams("EquipOneClickWearTipContent")
        local content = data[1] or ""
        local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "EquipOneClickWearTip" }
        self._Control:OpenCommonTipDialog(title, content, nil, function()
            self:DoOneClickEquip(equipInfoList, true)
        end, extraData)
        return
    end

    self:DoOneClickEquip(equipInfoList, true)
end

--- 根据一键装备计划构建槽位->装备Uid的映射
---@param equipInfoList table[] 装备计划列表
---@param isReplace boolean 是否替换已有装备
---@return table<number, number> slotIndex -> equipUid
function XUiPanelDlcRelinkCharacterEquip:BuildOneKeyEquipMap(equipInfoList, isReplace)
    local slotId2EquipUid = {}
    -- 已分配的装备Uid集合
    local usedEquipUids = {}
    for _, info in ipairs(equipInfoList) do
        local equipUid
        if not XTool.IsNumberValid(info.NewEquipUid) then
            -- 无新装备可分配，保留当前装备
            equipUid = info.CurrentEquipUid
        elseif not XTool.IsNumberValid(info.CurrentEquipUid) then
            -- 槽位无当前装备，直接穿戴新装备
            equipUid = info.NewEquipUid
        elseif info.NewEquipUid ~= info.CurrentEquipUid then
            -- 新旧装备不同，根据isReplace决定是否替换
            equipUid = isReplace and info.NewEquipUid or info.CurrentEquipUid
        else
            -- 新旧装备相同，保持不变
            equipUid = info.NewEquipUid
        end
        -- 同一装备只能分配给一个槽位，如果已被分配则该槽位不穿戴任何装备
        if XTool.IsNumberValid(equipUid) and usedEquipUids[equipUid] then
            equipUid = 0
        end
        if XTool.IsNumberValid(equipUid) then
            usedEquipUids[equipUid] = true
            slotId2EquipUid[info.SlotIndex] = equipUid
        end
    end
    return slotId2EquipUid
end

--- 执行一键穿戴请求
---@param equipInfoList table[] 装备计划列表
---@param isReplace boolean 是否替换已有装备
function XUiPanelDlcRelinkCharacterEquip:DoOneClickEquip(equipInfoList, isReplace)
    if XTool.UObjIsNil(self.GameObject) then
        return
    end
    if not self._Control:AbleSyncDataToMatchServer() then
        return
    end
    local slotId2EquipUid = self:BuildOneKeyEquipMap(equipInfoList, isReplace)
    self._Control:RequestWearMultiEquip(self.CharacterId, slotId2EquipUid, function()
        self:Refresh(self.CharacterId)
    end)
end
--endregion

return XUiPanelDlcRelinkCharacterEquip
