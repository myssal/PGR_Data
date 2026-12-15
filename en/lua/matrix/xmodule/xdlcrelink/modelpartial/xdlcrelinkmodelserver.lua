---@type XDlcRelinkModel
local XDlcRelinkModel = XClassPartial('XDlcRelinkModel')

--region 服务端信息更新和获取

--- 属性数据变化通知（装备/角色/天赋/等级等影响属性计算的数据写入Model后调用）
function XDlcRelinkModel:NotifyAttributeDataChange()
    XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_ATTRIBUTE_DATA_CHANGE)
end

function XDlcRelinkModel:NotifyActivityData(data)
    if not XTool.IsNumberValid(data.ActivityId) then
        return
    end

    local oldData = self.ActivityData
    local isRankingChanged = not oldData
        or (oldData.FinalRankingId or 0) ~= (data.FinalRankingId or 0)
        or (oldData.FinalRankingScore or 0) ~= (data.FinalRankingScore or 0)
        or (oldData.FinalRankingProtectNum or 0) ~= (data.FinalRankingProtectNum or 0)

    local isFinishedTutorial = false
    if self.ActivityData and not self.ActivityData.FinishedTutorial and data.FinishedTutorial then
        isFinishedTutorial = true
    end
    self.ActivityData = data

    -- 整包数据覆盖角色/装备/天赋/等级，属性全部失效
    self:NotifyAttributeDataChange()

    -- 先更新数据，再通知界面刷新。
    if isRankingChanged then
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_FINAL_RANKING_DATA_CHANGE)
    end
    --通关教学关
    if isFinishedTutorial then
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_TEACHING_LEVEL_PASS)
    end
end

--- 检查关卡是否通关
---@param levelId number 关卡Id
---@return boolean 是否通关
function XDlcRelinkModel:CheckLevelPassed(levelId)
    if not XTool.IsNumberValid(levelId) then
        return false
    end
    if levelId == self:GetTeachingLevelId() then
        return self:IsTutorialPassed()
    end
    return self:IsLevelPassed(levelId)
end

function XDlcRelinkModel:IsTutorialPassed()
    return self.ActivityData and self.ActivityData.FinishedTutorial or false
end

--endregion

--region ActivityData 字段读取

function XDlcRelinkModel:GetActivityId()
    return self.ActivityData and self.ActivityData.ActivityId or 0
end

function XDlcRelinkModel:GetFightCharacterId()
    return self.ActivityData and self.ActivityData.FightCharacterId or 0
end

---@return table<number, XDlcRelinkCharacter>
function XDlcRelinkModel:GetCharacterDataList()
    return self.ActivityData and self.ActivityData.Characters or {}
end

---@return XDlcRelinkCharacter
function XDlcRelinkModel:GetCharacterDataByCharacterId(characterId)
    if not XTool.IsNumberValid(characterId) then
        return nil
    end
    return self:GetCharacterDataList()[characterId]
end

---@return XDlcRelinkEquipData[]
function XDlcRelinkModel:GetEquipsDataList()
    return self.ActivityData and self.ActivityData.EquipsDatas or {}
end

---@return XDlcRelinkEquipData
function XDlcRelinkModel:GetEquipsDataByUid(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return nil
    end
    for _, equipData in pairs(self:GetEquipsDataList()) do
        if equipData.Uid == equipUid then
            return equipData
        end
    end
    return nil
end

function XDlcRelinkModel:GetEquipsDataCount()
    return table.size(self:GetEquipsDataList())
end

function XDlcRelinkModel:GetEquipsMarkSettingDataList()
    return self.ActivityData and self.ActivityData.EquipsMarkSettingDatas or {}
end

function XDlcRelinkModel:GetLevelDict()
    return self.ActivityData and self.ActivityData.LevelDict or {}
end

function XDlcRelinkModel:GetLevelFinishTime(levelId)
    local levelDict = self:GetLevelDict()
    local levelInfo = levelDict and levelDict[levelId]
    return levelInfo and levelInfo.GoodFinishTime or 0
end

function XDlcRelinkModel:GetLevelPassCount(levelId)
    local levelDict = self:GetLevelDict()
    local levelInfo = levelDict and levelDict[levelId]
    return levelInfo and levelInfo.PassCount or 0
end

function XDlcRelinkModel:IsLevelPassed(levelId)
    local levelDict = self:GetLevelDict()
    local levelInfo = levelDict and levelDict[levelId]
    return levelInfo and levelInfo.FirstPass or false
end

function XDlcRelinkModel:GetEmojiWheelIds()
    return self.ActivityData and self.ActivityData.EmojiWheelIds or {}
end

function XDlcRelinkModel:GetEquipPresetSetDataList()
    return self.ActivityData and self.ActivityData.EquipPresetSets or {}
end

function XDlcRelinkModel:GetEquipPresetSetDataByIndex(presetIndex)
    if not XTool.IsNumberValid(presetIndex) then
        return nil
    end
    return self:GetEquipPresetSetDataList()[presetIndex]
end

--endregion

--region ActivityData 字段写入

function XDlcRelinkModel:SetFightCharacterId(characterId)
    if not self.ActivityData or not XTool.IsNumberValid(characterId) then
        return
    end
    self.ActivityData.FightCharacterId = characterId
end

function XDlcRelinkModel:SetEmojiWheelIds(emojiWheelIds)
    if not self.ActivityData then
        return
    end
    self.ActivityData.EmojiWheelIds = emojiWheelIds or {}
end

function XDlcRelinkModel:SetEquipPresetSets(presetSets)
    if not self.ActivityData then
        return
    end
    self.ActivityData.EquipPresetSets = presetSets or {}
end

--- 设置角色风格类型
function XDlcRelinkModel:SetCharacterStyleType(characterId, styleType)
    local character = self:GetCharacterDataByCharacterId(characterId)
    if character then
        character.StyleType = styleType
        -- 切风格 → NpcId变 → 角色基础属性变
        self:NotifyAttributeDataChange()
    end
end

--- 设置装备锁定状态
function XDlcRelinkModel:SetEquipIsLocked(equipUid, isLock)
    local equipData = self:GetEquipsDataByUid(equipUid)
    if equipData then
        equipData.IsLocked = isLock
    end
end

--- 设置装备弃置状态
function XDlcRelinkModel:SetEquipIsDiscarded(equipUid, isDiscarded)
    local equipData = self:GetEquipsDataByUid(equipUid)
    if equipData then
        equipData.IsDiscarded = isDiscarded
    end
end

--- 设置装备预设（单个）
function XDlcRelinkModel:SetEquipPresetSetByIndex(presetIndex, presetEquip, presetName)
    if not self.ActivityData or not XTool.IsNumberValid(presetIndex) then
        return
    end
    self.ActivityData.EquipPresetSets = self.ActivityData.EquipPresetSets or {}
    self.ActivityData.EquipPresetSets[presetIndex] = self.ActivityData.EquipPresetSets[presetIndex] or {}
    self.ActivityData.EquipPresetSets[presetIndex].Slot2EquipUid = presetEquip or {}
    self.ActivityData.EquipPresetSets[presetIndex].Name = presetName or ""
end

--- 设置装备 锁定/舍弃 配置
function XDlcRelinkModel:SetEquipMarkSettingDataByType(ruleType, equipType, equipQuality, equipFactorIds)
    if not self.ActivityData or not XTool.IsNumberValid(ruleType) then
        return
    end
    self.ActivityData.EquipsMarkSettingDatas = self.ActivityData.EquipsMarkSettingDatas or {}
    self.ActivityData.EquipsMarkSettingDatas[ruleType] = self.ActivityData.EquipsMarkSettingDatas[ruleType] or {}
    self.ActivityData.EquipsMarkSettingDatas[ruleType].EquipTypes = equipType or 0
    self.ActivityData.EquipsMarkSettingDatas[ruleType].QualityTypes = equipQuality or 0
    self.ActivityData.EquipsMarkSettingDatas[ruleType].FactorIds = equipFactorIds or {}
end

--endregion

--region 角色数据相关

--- 新增或更新角色数据
---@param data XDlcRelinkCharacter
function XDlcRelinkModel:AddOrUpdateCharacter(data)
    if not self.ActivityData or not data or not XTool.IsNumberValid(data.CharacterId) then
        return
    end
    self.ActivityData.Characters = self.ActivityData.Characters or {}
    self.ActivityData.Characters[data.CharacterId] = data
    -- 角色整包更新（含等级/穿戴/天赋树），属性失效
    self:NotifyAttributeDataChange()
end

--- 获取角色风格的通关信息
function XDlcRelinkModel:GetCharacterStyleTypePassInfoDict(characterId)
    local character = self:GetCharacterDataByCharacterId(characterId)
    return character and character.CharacterStyleTypePassInfoDict or {}
end

--- 通过角色Id和装备槽位获取角色已穿戴的装备Uid
function XDlcRelinkModel:GetEquipUidByCharacterIdAndSlot(characterId, slotId)
    local character = self:GetCharacterDataByCharacterId(characterId)
    if not character or not character.Equip then
        return 0
    end
    return character.Equip[slotId] or 0
end

--- 通过角色Id和装备Uid获取角色身上该装备的栏位
function XDlcRelinkModel:GetCharacterEquipSlotId(characterId, equipUid)
    local character = self:GetCharacterDataByCharacterId(characterId)
    if not character or not character.Equip then
        return 0
    end
    for k, v in pairs(character.Equip) do
        if v == equipUid then
            return k
        end
    end
    return 0
end

--- 通过装备Uid获取穿戴该装备的角色Id（如果有的话）
function XDlcRelinkModel:GetEquipWearCharacterIdByEquipUid(equipUid)
    if not XTool.IsNumberValid(equipUid) then
        return 0
    end
    for _, character in pairs(self:GetCharacterDataList()) do
        if character and character.Equip then
            for _, v in pairs(character.Equip) do
                if v == equipUid then
                    return character.CharacterId
                end
            end
        end
    end
    return 0
end

--endregion

--region 装备数据相关

--- 新增或更新单条装备数据
---@param data XDlcRelinkEquipData
function XDlcRelinkModel:AddOrUpdateEquip(data)
    if not self.ActivityData or not data or not XTool.IsNumberValid(data.Uid) then
        return
    end
    self.ActivityData.EquipsDatas = self.ActivityData.EquipsDatas or {}
    local equipsDataList = self.ActivityData.EquipsDatas
    for i = 1, #equipsDataList do
        if equipsDataList[i].Uid == data.Uid then
            equipsDataList[i] = data
            self:NotifyAttributeDataChange()
            return
        end
    end
    table.insert(equipsDataList, data)
    self:NotifyAttributeDataChange()
end

--- 删除装备数据
function XDlcRelinkModel:RemoveEquip(equipUid)
    if not self.ActivityData or not self.ActivityData.EquipsDatas or not XTool.IsNumberValid(equipUid) then
        return
    end
    local equipsDataList = self.ActivityData.EquipsDatas
    for i = 1, #equipsDataList do
        if equipsDataList[i].Uid == equipUid then
            table.remove(equipsDataList, i)
            self:NotifyAttributeDataChange()
            return
        end
    end
end

--- 获取副词条槽位数量
---@param equipData XDlcRelinkEquipData
function XDlcRelinkModel:GetEquipAttributeSlotCount(equipData)
    if not equipData or not equipData.AttributeSlots then
        return 0
    end
    return table.size(equipData.AttributeSlots)
end

--- 获取副词条总数量
---@param equipData XDlcRelinkEquipData
function XDlcRelinkModel:GetEquipAttributeTotalCount(equipData)
    if not equipData or not equipData.AttributeSlots then
        return 0
    end
    local count = 0
    for _, slot in pairs(equipData.AttributeSlots) do
        if slot and slot.Attributes then
            count = count + #slot.Attributes
        end
    end
    return count
end

--- 装备是否已改造过（副词缀组大于0）
---@param equipData XDlcRelinkEquipData
---@return number 1 已改造 2 未改造
function XDlcRelinkModel:GetEquipReformedFlag(equipData)
    if self:GetEquipAttributeSlotCount(equipData) > 0 then
        return 1
    end
    return 2
end

--- 装备是否已弃置
---@param equipData XDlcRelinkEquipData
---@return number 1 已弃置 2 未弃置
function XDlcRelinkModel:GetEquipDiscardedFlag(equipData)
    if equipData and equipData.IsDiscarded then
        return 1
    end
    return 2
end

--endregion

--region 天赋数据相关
--- 获取指定角色某形态的天赋树数据
---@param characterId number 角色Id
---@param styleType number 风格类型
---@return XDlcRelinkTalentTreeData
function XDlcRelinkModel:GetTalentTreeData(characterId, styleType)
    local character = self:GetCharacterDataByCharacterId(characterId)
    if not character or not character.TalentTreeDataDict or not XTool.IsNumberValid(styleType) then
        return nil
    end
    return character.TalentTreeDataDict[styleType]
end

--- 获取指定天赋树已使用的天赋点总数
function XDlcRelinkModel:GetTalentTreeUsedPoints(characterId, styleType)
    local treeData = self:GetTalentTreeData(characterId, styleType)
    return treeData and treeData.UsedTalentPoints or 0
end

--- 获取天赋数据列表
function XDlcRelinkModel:GetTalentDataList(characterId, styleType)
    local treeData = self:GetTalentTreeData(characterId, styleType)
    return treeData and treeData.Talents or {}
end

--- 获取单个天赋数据
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@return XDlcRelinkTalentData
function XDlcRelinkModel:GetTalentData(characterId, styleType, talentId)
    local treeData = self:GetTalentTreeData(characterId, styleType)
    if not treeData or not treeData.Talents or not XTool.IsNumberValid(talentId) then
        return nil
    end
    return treeData.Talents[talentId]
end

--- 检查天赋指定等级是否已支付过金币和道具
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@param level number 目标等级
---@return boolean
function XDlcRelinkModel:CheckTalentCostPaid(characterId, styleType, talentId, level)
    if level <= 0 then
        return false
    end
    local talentData = self:GetTalentData(characterId, styleType, talentId)
    local paidCostBitmap = talentData and talentData.PaidCostBitmap
    if not paidCostBitmap then
        return false
    end

    local byteIndex = ((level - 1) >> 3) + 1
    if byteIndex > #paidCostBitmap then
        return false
    end
    local bitIndex = (level - 1) & 7
    return (string.byte(paidCostBitmap, byteIndex) & (1 << bitIndex)) ~= 0
end

--- 获取天赋当前等级
function XDlcRelinkModel:GetTalentLevel(characterId, styleType, talentId)
    local talentData = self:GetTalentData(characterId, styleType, talentId)
    return talentData and talentData.Level or 0
end

--- 获取天赋状态
function XDlcRelinkModel:GetTalentState(characterId, styleType, talentId)
    local talentData = self:GetTalentData(characterId, styleType, talentId)
    return talentData and talentData.State or XEnumConst.DlcRelink.TalentState.Inactive
end

--- 获取天赋实际消耗的天赋点累计
function XDlcRelinkModel:GetTalentUsedPoints(characterId, styleType, talentId)
    local talentData = self:GetTalentData(characterId, styleType, talentId)
    return talentData and talentData.UsedPoints or 0
end

--- 更新单个天赋树数据
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param treeData XDlcRelinkTalentTreeData
function XDlcRelinkModel:SetTalentTreeData(characterId, styleType, treeData)
    local character = self:GetCharacterDataByCharacterId(characterId)
    if not character or not XTool.IsNumberValid(styleType) or not treeData then
        return
    end
    character.TalentTreeDataDict = character.TalentTreeDataDict or {}
    character.TalentTreeDataDict[styleType] = treeData
    -- 天赋数据更新，属性失效
    self:NotifyAttributeDataChange()
end
--endregion

--region Relink道具数据相关
--- 获取Relink道具仓库数据字典
---@return table<number, XDlcRelinkItem>
function XDlcRelinkModel:GetRelinkItemDatas()
    return self.ActivityData and self.ActivityData.RelinkItemDatas or {}
end

--- 获取指定Relink道具的拥有数量
function XDlcRelinkModel:GetRelinkItemCount(itemId)
    if not XTool.IsNumberValid(itemId) then
        return 0
    end
    local itemData = self:GetRelinkItemDatas()[itemId]
    return itemData and itemData.Count or 0
end

--- 设置指定Relink道具的数量
function XDlcRelinkModel:SetRelinkItemCount(itemId, count)
    if not self.ActivityData or not XTool.IsNumberValid(itemId) then
        return
    end
    self.ActivityData.RelinkItemDatas = self.ActivityData.RelinkItemDatas or {}
    local itemData = self.ActivityData.RelinkItemDatas[itemId]
    if itemData then
        itemData.Count = count or 0
    else
        self.ActivityData.RelinkItemDatas[itemId] = { Id = itemId, Count = count or 0 }
    end
end
--endregion

--region 角色等级数据相关
--- 获取角色当前等级（无数据默认1级）
function XDlcRelinkModel:GetCharacterCurLevel(characterId)
    local character = self:GetCharacterDataByCharacterId(characterId)
    return character and character.Level or 1
end

--- 获取角色当前经验
function XDlcRelinkModel:GetCharacterCurExp(characterId)
    local character = self:GetCharacterDataByCharacterId(characterId)
    return character and character.Exp or 0
end

--- 获取角色累计获得的天赋点
function XDlcRelinkModel:GetCharacterTotalTalentPoint(characterId)
    local character = self:GetCharacterDataByCharacterId(characterId)
    return character and character.TotalTalentPoint or 0
end
--endregion

--region 段位数据相关
function XDlcRelinkModel:GetFinalRankingId()
    return self.ActivityData and self.ActivityData.FinalRankingId or 0
end

function XDlcRelinkModel:GetFinalRankingHistoryMaxRankId()
    return self.ActivityData and self.ActivityData.FinalRankingHistoryMaxRankId or 0
end

function XDlcRelinkModel:GetFinalRankingScore()
    return self.ActivityData and self.ActivityData.FinalRankingScore or 0
end

--- 剩余降段保护次数
function XDlcRelinkModel:GetFinalRankingProtectNum()
    return self.ActivityData and self.ActivityData.FinalRankingProtectNum or 0
end

---@return XDlcRelinkFinalRankingRankTeamInfo[]
function XDlcRelinkModel:GetFinalRankingTopRankTeamInfoList()
    return self.ActivityData and self.ActivityData.FinalRankingTopRankTeamInfoList or {}
end

--- 常规模式本周期已用掉落Up次数
function XDlcRelinkModel:GetCasualDropUpTimesUsed()
    return self.ActivityData and self.ActivityData.CasualDropUpTimesUsed or 0
end

--- Rank模式本周期已用掉落Up次数
function XDlcRelinkModel:GetRankDropUpTimesUsed()
    return self.ActivityData and self.ActivityData.RankDropUpTimesUsed or 0
end

function XDlcRelinkModel:SetFinalRankingData(rankId, score, protectNum)
    if not self.ActivityData then
        return
    end
    self.ActivityData.FinalRankingId = rankId or 0
    self.ActivityData.FinalRankingScore = score or 0
    self.ActivityData.FinalRankingProtectNum = protectNum or 0
end
--endregion

return XDlcRelinkModel
