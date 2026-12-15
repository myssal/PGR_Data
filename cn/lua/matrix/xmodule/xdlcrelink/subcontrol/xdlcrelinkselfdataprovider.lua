---@class XDlcRelinkSelfDataProvider : XControl
---@field private _Model XDlcRelinkModel
---@field _MainControl XDlcRelinkControl
local XDlcRelinkSelfDataProvider = XClass(XControl, "XDlcRelinkSelfDataProvider")

-- 自己角色的数据源 Provider，接口与 XDlcRelinkOtherDataProvider（他人数据源）对称，
-- 通过 XDlcRelinkControl:GetDataProvider(isNotSelf) 统一分发

function XDlcRelinkSelfDataProvider:OnInit()
end

function XDlcRelinkSelfDataProvider:OnRelease()
end

--region 角色数据
--- 获取自己角色风格类型
---@param characterId number 角色Id
---@return number
function XDlcRelinkSelfDataProvider:GetStyleType(characterId)
    local characterData = self._Model:GetCharacterDataByCharacterId(characterId)
    if not characterData then
        return 0
    end
    return characterData.StyleType or 0
end

--- 获取自己角色当前等级
---@param characterId number 角色Id
---@return number
function XDlcRelinkSelfDataProvider:GetCharacterCurLevel(characterId)
    return self._Model:GetCharacterCurLevel(characterId)
end

--- 获取自己角色天赋数据列表
---@param characterId number 角色Id
---@param styleType number 风格类型
---@return table<number, XDlcRelinkTalentData> key: TalentId
function XDlcRelinkSelfDataProvider:GetTalentDataList(characterId, styleType)
    return self._Model:GetTalentDataList(characterId, styleType)
end

--- 获取自己角色穿戴装备Uid列表
---@param characterId number 角色Id
---@return table<number, number> key: 装备栏位索引 value: 装备Uid
function XDlcRelinkSelfDataProvider:GetWearEquipUids(characterId)
    local characterData = self._Model:GetCharacterDataByCharacterId(characterId)
    if not characterData then
        return {}
    end
    return characterData.Equip or {}
end
--endregion

--region 装备数据
--- 获取装备所穿戴的栏位索引（自己角色数据按 characterId 查询；他人实现忽略该参数）
---@param characterId number 角色Id
---@param equipUid number 装备Uid
---@return number
function XDlcRelinkSelfDataProvider:GetEquipWearSlotIndexByEquipUid(characterId, equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return 0
    end
    return self._Model:GetCharacterEquipSlotId(characterId, equipUid)
end

--- 获取装备数据
---@param equipUid number 装备Uid
---@return XDlcRelinkEquipData
function XDlcRelinkSelfDataProvider:GetEquipDataByUid(equipUid)
    return self._Model:GetEquipsDataByUid(equipUid)
end

--- 获取装备配置Id
---@param equipUid number 装备Uid
---@return number
function XDlcRelinkSelfDataProvider:GetEquipTemplateIdByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return 0
    end
    return equipData.TemplateId
end

--- 获取装备是否锁定
---@param equipUid number 装备Uid
---@return boolean
function XDlcRelinkSelfDataProvider:GetEquipIsLockedByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return false
    end
    return equipData.IsLocked
end

--- 获取装备是否弃置
---@param equipUid number 装备Uid
---@return boolean
function XDlcRelinkSelfDataProvider:GetEquipIsDiscardedByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return false
    end
    return equipData.IsDiscarded
end

--- 获取装备副词条总数量
---@param equipUid number 装备Uid
---@return number
function XDlcRelinkSelfDataProvider:GetEquipDeputyAttributeTotalCount(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return 0
    end
    return self._Model:GetEquipAttributeTotalCount(equipData)
end

--- 获取装备所有主属性
---@param equipUid number 装备Uid
---@return XDlcRelinkEquipAttribute[]
function XDlcRelinkSelfDataProvider:GetEquipAllMainFactorByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return {}
    end
    return equipData.MainFactors
end

--- 获取装备所有副属性
---@param equipUid number 装备Uid
---@return XDlcRelinkEquipAttributeSlot[]
function XDlcRelinkSelfDataProvider:GetEquipAllDeputyFactorByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return {}
    end
    return equipData.AttributeSlots
end

--- 获取装备副属性
---@param equipUid number 装备Uid
---@param slotIndex number 副属性槽位索引，从1开始
---@return XDlcRelinkEquipAttributeSlot
function XDlcRelinkSelfDataProvider:GetEquipDeputyFactorByEquipUid(equipUid, slotIndex)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return nil
    end

    return equipData.AttributeSlots and equipData.AttributeSlots[slotIndex]
end

--- 获取装备战力
---@param equipUid number 装备Uid
---@return number
function XDlcRelinkSelfDataProvider:GetEquipAbilityByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return 0
    end
    return equipData.EquipAbility
end

--- 获取装备最大战力
---@param equipUid number 装备Uid
---@return number
function XDlcRelinkSelfDataProvider:GetEquipMaxAbilityByEquipUid(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return 0
    end

    local ability = self._MainControl:GetEquipAbility(equipData.TemplateId)

    -- 主属性战力
    for _, attribute in pairs(equipData.MainFactors) do
        ability = ability + self._MainControl:GetAttributeAbilityInternal(attribute)
    end

    -- 副属性战力
    for _, slotsValue in pairs(equipData.AttributeSlots) do
        for _, attribute in pairs(slotsValue.Attributes) do
            ability = ability + self._MainControl:GetAttributeAbilityInternal(attribute)
        end
    end

    return ability
end

--- 获取装备的副属性槽位当前数量和最大数量
---@param equipUid number 装备Uid
---@return number, number 当前数量, 最大数量
function XDlcRelinkSelfDataProvider:GetEquipDeputyFactorSlotsCurCountAndMaxCount(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return 0, 0
    end

    local maxSlotsNum = self._MainControl:GetEquipDeputyFactorMaxSlotCount(equipData.TemplateId)
    local curSlotsNum = self._Model:GetEquipAttributeSlotCount(equipData)
    return curSlotsNum, maxSlotsNum
end

--- 检查装备的副属性槽位是否已满
---@param equipUid number 装备Uid
---@return boolean
function XDlcRelinkSelfDataProvider:CheckEquipDeputyFactorSlotsIsFull(equipUid)
    local equipData = self:GetEquipDataByUid(equipUid)
    if not equipData then
        return false
    end

    local maxSlotsNum = self._MainControl:GetEquipDeputyFactorMaxSlotCount(equipData.TemplateId)
    local curSlotsNum = self._Model:GetEquipAttributeSlotCount(equipData)
    return curSlotsNum >= maxSlotsNum
end
--endregion

return XDlcRelinkSelfDataProvider
