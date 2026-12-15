---@class XDlcRelinkOtherDataProvider : XControl
---@field private _Model XDlcRelinkModel
---@field _MainControl XDlcRelinkControl
local XDlcRelinkOtherDataProvider = XClass(XControl, "XDlcRelinkOtherDataProvider")
function XDlcRelinkOtherDataProvider:OnInit()
    self._memberData = nil
end

function XDlcRelinkOtherDataProvider:OnRelease()
    self._memberData = nil
end

--region 数据管理
--- 设置其他成员数据
---@param memberData XDlcMember
function XDlcRelinkOtherDataProvider:SetMemberData(memberData)
    self._memberData = memberData
end

--- 清除其他成员数据
function XDlcRelinkOtherDataProvider:ClearMemberData()
    self._memberData = nil
end

--- 检查是否有有效的成员数据
---@return boolean
function XDlcRelinkOtherDataProvider:HasValidMemberData()
    return self._memberData ~= nil
end

--- 获取成员数据
---@return XDlcMember|nil
function XDlcRelinkOtherDataProvider:GetMemberData()
    return self._memberData
end
--endregion

--region 基础信息获取
-- 本类兼任"他人数据源 Provider"（与 XDlcRelinkSelfDataProvider 接口对称，经 XDlcRelinkControl:GetDataProvider 分发），
-- 角色域方法签名与 Self 侧对齐（characterId / styleType 参数仅为接口统一，实现中忽略）。

--- 获取其他成员的角色Id（他人数据为单一成员，无需入参）
---@return number
function XDlcRelinkOtherDataProvider:GetCharacterId()
    if not self:HasValidMemberData() then
        return 0
    end
    return self._memberData:GetCharacterId()
end

--- 获取其他成员风格类型
---@param characterId number 角色Id（接口统一参数，忽略）
---@return number
function XDlcRelinkOtherDataProvider:GetStyleType(characterId)
    if not self:HasValidMemberData() then
        return 0
    end
    return self._memberData:GetStyleType()
end

--- 获取其他成员的Relink角色当前等级
---@param characterId number 角色Id（接口统一参数，忽略）
---@return number
function XDlcRelinkOtherDataProvider:GetCharacterCurLevel(characterId)
    if not self:HasValidMemberData() then
        return 0
    end
    return self._memberData:GetRelinkCharacterLevel()
end

--- 获取其他成员的Relink天赋数据列表
---@param characterId number 角色Id（接口统一参数，忽略）
---@param styleType number 风格类型（接口统一参数，忽略）
---@return table<number, XDlcRelinkTalentData> key: TalentId
function XDlcRelinkOtherDataProvider:GetTalentDataList(characterId, styleType)
    if not self:HasValidMemberData() then
        return {}
    end
    local treeData = self._memberData:GetRelinkTalentTreeData()
    return treeData and treeData.Talents or {}
end
--endregion

--region 装备相关
--- 获取其他成员装备Uid列表
---@param characterId number 角色Id（接口统一参数，忽略）
---@return table<number, number>
function XDlcRelinkOtherDataProvider:GetWearEquipUids(characterId)
    if not self:HasValidMemberData() then
        return {}
    end

    local equips = self._memberData:GetRelinkEquips()
    local equipUids = {}
    for index, equip in pairs(equips) do
        local uid = equip and equip.Uid
        if XTool.IsNumberValid(uid) then
            equipUids[index] = uid
        end
    end
    return equipUids
end

--- 获取其他成员装备的槽位索引（characterId 仅为接口统一参数，忽略）
---@param characterId number 角色Id
---@param equipUid number 装备Uid
---@return number
function XDlcRelinkOtherDataProvider:GetEquipWearSlotIndexByEquipUid(characterId, equipUid)
    if not XTool.IsNumberValid(equipUid) or not self:HasValidMemberData() then
        return 0
    end

    local equips = self._memberData:GetRelinkEquips()
    for index, equip in pairs(equips) do
        if equip and equip.Uid == equipUid then
            return index
        end
    end
    return 0
end

--- 通过装备Uid获取装备数据（与 Self 侧同名）
---@param equipUid number
function XDlcRelinkOtherDataProvider:GetEquipDataByUid(equipUid)
    if not XTool.IsNumberValid(equipUid) or not self:HasValidMemberData() then
        return nil
    end
    return self._memberData:GetRelinkEquipByEquipUid(equipUid)
end

--- 通过槽位索引获取装备数据
---@param slotIndex number
function XDlcRelinkOtherDataProvider:GetEquipBySlot(slotIndex)
    if not XTool.IsNumberValid(slotIndex) or not self:HasValidMemberData() then
        return nil
    end
    return self._memberData:GetRelinkEquipBySlot(slotIndex)
end

function XDlcRelinkOtherDataProvider:GetEquipWearEquipUidBySlot(slotIndex)
    local equip = self:GetEquipBySlot(slotIndex)
    return equip and equip.Uid or 0
end

--- 获取其他成员装备模板Id
---@param equipUid number
---@return number
function XDlcRelinkOtherDataProvider:GetEquipTemplateIdByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    return equip and equip.TemplateId or 0
end

--- 获取其他成员装备战力
---@param equipUid number
---@return number
function XDlcRelinkOtherDataProvider:GetEquipAbilityByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    return equip and equip.EquipAbility or 0
end

--- 获取其他成员装备是否锁定
---@param equipUid number
---@return boolean
function XDlcRelinkOtherDataProvider:GetEquipIsLockedByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    return equip and equip.IsLocked or false
end

--- 获取其他成员装备是否被弃置
---@param equipUid number
---@return boolean
function XDlcRelinkOtherDataProvider:GetEquipIsDiscardedByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    return equip and equip.IsDiscarded or false
end

--- 获取其他成员装备所有主属性
---@param equipUid number
function XDlcRelinkOtherDataProvider:GetEquipAllMainFactorByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    return equip and equip.MainFactors or {}
end

--- 获取其他成员装备所有副属性
---@param equipUid number
function XDlcRelinkOtherDataProvider:GetEquipAllDeputyFactorByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    return equip and equip.AttributeSlots or {}
end

--- 获取其他成员装备指定栏位副属性
---@param equipUid number
---@param slotIndex number
function XDlcRelinkOtherDataProvider:GetEquipDeputyFactorByEquipUid(equipUid, slotIndex)
    if not XTool.IsNumberValid(slotIndex) then
        return nil
    end

    local equip = self:GetEquipDataByUid(equipUid)
    if not equip then
        return nil
    end

    return equip.AttributeSlots and equip.AttributeSlots[slotIndex] or nil
end

--- 获取其他成员装备最大战力
---@param equipUid number
---@return number
function XDlcRelinkOtherDataProvider:GetEquipMaxAbilityByEquipUid(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    if not equip then
        return 0
    end

    local templateId = equip.TemplateId
    local ability = self._MainControl:GetEquipAbility(templateId)

    -- 主属性战力
    for _, attribute in pairs(equip.MainFactors or {}) do
        ability = ability + self._MainControl:GetAttributeAbilityInternal(attribute)
    end

    -- 副属性战力
    for _, slotsValue in pairs(equip.AttributeSlots or {}) do
        for _, attribute in pairs(slotsValue.Attributes) do
            ability = ability + self._MainControl:GetAttributeAbilityInternal(attribute)
        end
    end

    return ability
end

--- 获取装备的副属性槽位当前数量和最大数量
function XDlcRelinkOtherDataProvider:GetEquipDeputyFactorSlotsCurCountAndMaxCount(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    if not equip then
        return 0, 0
    end

    local maxSlotsNum = self._MainControl:GetEquipDeputyFactorMaxSlotCount(equip.TemplateId)
    local curSlotsNum = equip.AttributeSlots and table.nums(equip.AttributeSlots) or 0
    return curSlotsNum, maxSlotsNum
end

--- 获取其他成员装备副词条总数量
function XDlcRelinkOtherDataProvider:GetEquipDeputyAttributeTotalCount(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    if not equip or not equip.AttributeSlots then
        return 0
    end
    local count = 0
    for _, slot in pairs(equip.AttributeSlots) do
        if slot and slot.Attributes then
            count = count + #slot.Attributes
        end
    end
    return count
end

--- 检查装备的副属性槽位是否已满
function XDlcRelinkOtherDataProvider:CheckEquipDeputyFactorSlotsIsFull(equipUid)
    local equip = self:GetEquipDataByUid(equipUid)
    if not equip then
        return false
    end

    local maxSlotsNum = self._MainControl:GetEquipDeputyFactorMaxSlotCount(equip.TemplateId)
    local curSlotsNum = equip.AttributeSlots and table.nums(equip.AttributeSlots) or 0
    return curSlotsNum >= maxSlotsNum
end
--endregion

return XDlcRelinkOtherDataProvider
