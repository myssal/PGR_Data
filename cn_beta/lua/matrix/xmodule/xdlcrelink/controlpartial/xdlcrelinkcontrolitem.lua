---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

--region 道具数量
--- 获取拥有的Relink道具数量
function XDlcRelinkControl:GetRelinkItemCount(itemId)
    return self._Model:GetRelinkItemCount(itemId)
end
--endregion

--region 道具配置相关
--- 获取所有类型的道具Id列表
---@return number[]
function XDlcRelinkControl:GetAllItemIds()
    return self._Model:GetAllItemIds()
end

--- 获取指定类型的道具Id列表
---@return number[]
function XDlcRelinkControl:GetItemIdsByType(itemType)
    return self._Model:GetItemIdsByType(itemType)
end

--- 获取所有类型且当前有库存的道具Id列表
---@return number[]
function XDlcRelinkControl:GetOwnedItemIds()
    local itemIds = self:GetAllItemIds()
    if XTool.IsTableEmpty(itemIds) then
        return {}
    end
    local result = {}
    for _, itemId in ipairs(itemIds) do
        if self:GetRelinkItemCount(itemId) > 0 then
            table.insert(result, itemId)
        end
    end
    return result
end

--- 获取指定类型且当前有库存的道具Id列表
---@return number[]
function XDlcRelinkControl:GetOwnedItemIdsByType(itemType)
    local itemIds = self:GetItemIdsByType(itemType)
    if XTool.IsTableEmpty(itemIds) then
        return {}
    end
    local result = {}
    for _, itemId in ipairs(itemIds) do
        if self:GetRelinkItemCount(itemId) > 0 then
            table.insert(result, itemId)
        end
    end
    return result
end

--- 获取道具第一个参数
function XDlcRelinkControl:GetItemFirstParam(itemId)
    local params = self:GetItemParams(itemId)
    local count = params and params[1] or 0
    return tonumber(count) or 0
end

--- 获取Relink道具品质底框图标（复用装备品质底框）
function XDlcRelinkControl:GetItemQualityAssets(itemId)
    local quality = self:GetItemQuality(itemId)
    return self:GetEquipQualityAssets(quality)
end

function XDlcRelinkControl:GetItemBgQualityAssets(itemId)
    local quality = self:GetItemQuality(itemId)
    return self:GetEquipBgQualityAssets(quality)
end
--endregion

--region 装备辅料
--- 获取辅料道具的效果配置列表
---@param itemId number 辅料道具Id
---@return XTableDlcRelinkAbsorbMaterialEffect[]
function XDlcRelinkControl:GetAbsorbMaterialEffectConfigs(itemId)
    local params = self:GetItemParams(itemId)
    if XTool.IsTableEmpty(params) then
        return {}
    end
    local result = {}
    for _, effectId in ipairs(params) do
        local config = self._Model:GetAbsorbMaterialEffectConfig(tonumber(effectId))
        if config then
            table.insert(result, config)
        end
    end
    return result
end

--- 聚合辅料的所有效果
---@param itemId number 辅料道具Id
---@return XDlcRelinkEquipAbsorbMaterialEnhance
function XDlcRelinkControl:GetAbsorbMaterialEnhance(itemId)
    ---@type XDlcRelinkEquipAbsorbMaterialEnhance
    local enhance = {
        AbsorbDoubleProbabilityEnhance = 0,
        FactorLevelUpProbability = 0,
        FactorLevelUp = 0,
        InheritSlotNum = 0,
        IsResetFactorLevel = false,
    }
    for _, config in ipairs(self:GetAbsorbMaterialEffectConfigs(itemId)) do
        local params = config.Params or {}
        if config.EffectType == XEnumConst.DlcRelink.AbsorbMaterialEffectType.DoubleProbabilityEnhance then
            enhance.AbsorbDoubleProbabilityEnhance = enhance.AbsorbDoubleProbabilityEnhance + (params[1] or 0)
        elseif config.EffectType == XEnumConst.DlcRelink.AbsorbMaterialEffectType.FactorLevelUp then
            enhance.FactorLevelUpProbability = params[1] or 0
            enhance.FactorLevelUp = params[2] or 0
        elseif config.EffectType == XEnumConst.DlcRelink.AbsorbMaterialEffectType.InheritSlot then
            enhance.InheritSlotNum = enhance.InheritSlotNum + (params[1] or 0)
        elseif config.EffectType == XEnumConst.DlcRelink.AbsorbMaterialEffectType.ResetFactorLevel then
            enhance.IsResetFactorLevel = true
        end
    end
    return enhance
end

--- 获取辅料效果描述
---@param itemId number 辅料道具Id
function XDlcRelinkControl:GetAbsorbMaterialEffectDesc(itemId)
    if not XTool.IsNumberValid(itemId) then
        return ""
    end
    local descList = {}
    for _, config in ipairs(self:GetAbsorbMaterialEffectConfigs(itemId)) do
        if not string.IsNilOrEmpty(config.Desc) then
            table.insert(descList, config.Desc)
        end
    end
    local desc = table.concat(descList, "\n")
    return XUiHelper.ConvertLineBreakSymbol(desc)
end

--- 获取辅料的自选继承槽位数
function XDlcRelinkControl:GetAbsorbMaterialInheritSlotNum(itemId)
    if not XTool.IsNumberValid(itemId) then
        return 0
    end
    return self:GetAbsorbMaterialEnhance(itemId).InheritSlotNum
end

--- 是否为自选继承类辅料
function XDlcRelinkControl:CheckAbsorbMaterialIsSelfChoose(itemId)
    return self:GetAbsorbMaterialInheritSlotNum(itemId) > 0
end
--endregion

return XDlcRelinkControl
