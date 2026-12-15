---@type XDlcRelinkControl
local XDlcRelinkControl = XClassPartial('XDlcRelinkControl')

local SwitchCharacterCd = 0.6 -- 切换出战角色共用的请求间隔（秒）

--region 请求协议相关

--- 切换角色风格
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param cb function 回调函数
function XDlcRelinkControl:RequestSwitchStyleType(characterId, styleType, cb)
    local request = {
        CharacterId = characterId,
        StyleType = styleType,
    }
    XNetwork.Call(self.RequestName.DlcRelinkSwitchStyleTypeRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetCharacterStyleType(res.CharacterId, res.StyleType)
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_SWITCH_STYLE, res.CharacterId)
        if cb then cb() end
    end)
end

--- 切换出战角色
---@param id number 角色Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestSwitchBattleCharacter(id, cb)
    local nowTime = CS.UnityEngine.Time.realtimeSinceStartup
    if self._LastSwitchCharacterTime and nowTime - self._LastSwitchCharacterTime < SwitchCharacterCd then
        return
    end
    self._LastSwitchCharacterTime = nowTime
    local request = {
        Id = id,
    }
    XNetwork.Call(self.RequestName.DlcRelinkSwitchBattleCharacterRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetFightCharacterId(res.CharacterId)
        if cb then cb() end
    end)
end

--- 设置表情轮盘
---@param emojiWheelIds table<number> 表情轮盘Id列表
---@param cb function 回调函数
function XDlcRelinkControl:RequestSetEmojiWheel(emojiWheelIds, cb)
    local request = {
        EmojiWheelIds = emojiWheelIds,
    }
    XNetwork.Call(self.RequestName.DlcRelinkSetEmojiWheelRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetEmojiWheelIds(emojiWheelIds)
        if cb then cb() end
    end)
end

--- 装备吸收
---@param equipUid number 目标装备Uid
---@param absorbEquipList XDlcRelinkAbsorbEquipInfo[] 被吸收的装备及各自的继承槽位
---@param materialId number 装备辅料
---@param cb function 回调函数
function XDlcRelinkControl:RequestEquipAbsorb(equipUid, absorbEquipList, materialId, cb)
    if #absorbEquipList == 0 then
        self:OpenCommonTipText("EquipReformAbsorbNoEquipTips")
        return
    end
    local request = {
        EquipUid = equipUid,
        MaterialId = materialId or 0,
        AbsorbEquipList = absorbEquipList,
    }
    XNetwork.Call(self.RequestName.DlcRelinkEquipAbsorbRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:AddOrUpdateEquip(res.EquipData)
        XLuaUiManager.Open("UiDlcRelinkPopupEquipReformResult", res.NewFactorSlots)
        -- 装备吸收成功后，自动取消弃置标记
        self._Model:SetEquipIsDiscarded(equipUid, false)
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE, equipUid)
        if cb then cb() end
    end)
end

--- 装备锁定
---@param equipUid number 装备Uid
---@param cb function 回调函数
function XDlcRelinkControl:RequestLockEquip(equipUid, cb)
    local request = {
        EquipUid = equipUid,
    }
    XNetwork.Call(self.RequestName.DlcRelinkLockEquipRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetEquipIsLocked(equipUid, true)
        self._Model:SetEquipIsDiscarded(equipUid, false)
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE, equipUid)
        self:OpenCommonLeftTipDialogByKey("EquipLockTipContent", 1)
        if cb then cb() end
    end)
end

--- 装备自动锁定/弃置标记配置
---@param settings table<{RuleType: number, EquipType: number, EquipQuality: number, EquipFactorIds: table<number>}> 配置列表
---@param cb function 回调函数
function XDlcRelinkControl:RequestSetEquipModRule(settings, cb)
    local request = {
        Settings = settings,
    }
    XNetwork.Call(self.RequestName.DlcRelinkSetEquipModRuleRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        -- 刷新数据
        for _, setting in pairs(settings) do
            self._Model:SetEquipMarkSettingDataByType(setting.RuleType, setting.EquipType, setting.EquipQuality, setting.EquipFactorIds)
        end
        if cb then cb() end
    end)
end

--- 装备解锁
---@param equipUid number 装备Uid
---@param cb function 回调函数
function XDlcRelinkControl:RequestUnlockEquip(equipUid, cb)
    local request = {
        EquipUid = equipUid,
    }
    XNetwork.Call(self.RequestName.DlcRelinkUnlockEquipRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetEquipIsLocked(equipUid, false)
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE, equipUid)
        self:OpenCommonLeftTipDialogByKey("EquipLockTipContent", 2)
        if cb then cb() end
    end)
end

--- 装备弃置标记
---@param equipUid number 装备Uid
---@param sign boolean 弃置标记
---@param cb function 回调函数
function XDlcRelinkControl:RequestEquipDiscardSign(equipUid, sign, cb)
    local request = {
        EquipUid = equipUid,
        Sign = sign,
    }
    XNetwork.Call(self.RequestName.DlcRelinkEquipDiscardSignRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetEquipIsDiscarded(equipUid, sign)
        if sign then
            self._Model:SetEquipIsLocked(equipUid, false)
        end
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE, equipUid)
        self:OpenCommonLeftTipDialogByKey("EquipDiscardTipContent", sign and 1 or 2)
        if cb then cb() end
    end)
end

--- 穿戴装备
---@param characterId number 角色Id
---@param equipSlotIndex number 装备栏位索引
---@param equipUid number 装备Uid
---@param cb function 回调函数
function XDlcRelinkControl:RequestWearEquip(characterId, equipSlotIndex, equipUid, cb)
    local request = {
        CharacterId = characterId,
        SlotIndex = equipSlotIndex,
        EquipUid = equipUid,
    }
    XNetwork.Call(self.RequestName.DlcRelinkWearEquipRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        -- 穿戴装备成功后，自动取消弃置标记
        self._Model:SetEquipIsDiscarded(equipUid, false)
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_CHANGE, equipUid)
        if cb then cb() end
    end)
end

--- 穿戴多件装备
---@param characterId number 角色Id
---@param slotId2EquipUid table<{SlotIndex: number, EquipUid: number}> 装备列表
---@param cb function 回调函数
function XDlcRelinkControl:RequestWearMultiEquip(characterId, slotId2EquipUid, cb)
    XMessagePack.MarkAsTable(slotId2EquipUid)
    local request = {
        CharacterId = characterId,
        SlotId2EquipUid = slotId2EquipUid,
    }
    XNetwork.Call(self.RequestName.DlcRelinkWearMultiEquipRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_WEAR_MULTI_EQUIP, characterId)
        if cb then cb() end
    end)
end

--- 卸下装备
---@param characterId number 角色Id
---@param equipSlotIndex number 装备栏位索引
---@param cb function 回调函数
function XDlcRelinkControl:RequestUnWearEquip(characterId, equipSlotIndex, cb)
    local request = {
        CharacterId = characterId,
        SlotIndex = equipSlotIndex,
    }
    XNetwork.Call(self.RequestName.DlcRelinkUnwearEquipRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 记录装备预设
---@param equipPreset table<number, number> 装备预设
---@param equipPresetId number 预设Id
---@param name string 预设名称
---@param cb function 回调函数
function XDlcRelinkControl:RequestRecordEquipPreset(equipPreset, equipPresetId, name, cb)
    XMessagePack.MarkAsTable(equipPreset)
    local request = {
        EquipPreset = equipPreset,
        EquipPresetId = equipPresetId,
        Name = name,
    }
    XNetwork.Call(self.RequestName.DlcRelinkRecordEquipPresetRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetEquipPresetSetByIndex(equipPresetId, equipPreset, name)
        if cb then cb() end
    end)
end

--- 删除装备预设
---@param equipPresetId number 预设Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestDeleteEquipPreset(equipPresetId, cb)
    local request = {
        EquipPresetId = equipPresetId,
    }
    XNetwork.Call(self.RequestName.DlcRelinkDeleteEquipPresetRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        -- 刷新数据
        if cb then cb() end
    end)
end

--- 使用装备预设
---@param equipPresetId number 预设Id
---@param characterId number 角色Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestUseEquipPreset(equipPresetId, characterId, cb)
    local request = {
        EquipPresetId = equipPresetId,
        CharacterId = characterId,
    }
    XNetwork.Call(self.RequestName.DlcRelinkUseEquipPresetRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_USE_EQUIP_PRESET, characterId)
        if cb then cb() end
    end)
end

--- 置顶装备预设
---@param equipPresetId number 预设Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestPinEquipPreset(equipPresetId, cb)
    local request = {
        EquipPresetId = equipPresetId,
    }
    XNetwork.Call(self.RequestName.DlcRelinkPinEquipPresetRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 装备合成
---@param composeId number 合成Id
---@param count number 合成数量
---@param factorId number 定向合成时选择的词条Id
---@param equipType number 装备类型，0表示不限类型
---@param cb function 回调函数
function XDlcRelinkControl:RequestEquipCompose(composeId, count, factorId, equipType, cb)
    local request = {
        ComposeId = composeId,
        Count = count,
        SelectedFactorId = factorId,
        EquipType = equipType,
    }
    XNetwork.Call(self.RequestName.DlcRelinkEquipComposeRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_EQUIP_COMPOSE_SUCCESS)
        if cb then cb(res.EquipRewardGoodsList) end
    end)
end

--- 装备分解
---@param equipUidList table<number> 装备Uid列表
---@param cb function 回调函数
function XDlcRelinkControl:RequestEquipBreak(equipUidList, cb)
    local request = {
        EquipUidList = equipUidList,
    }
    XNetwork.Call(self.RequestName.DlcRelinkEquipBreakRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb(res.BreakRewardGoodsList) end
    end)
end

--- 装备移除属性
---@param equipUid number 装备Uid
---@param slotIndex number 槽位索引
---@param cb function 回调函数
function XDlcRelinkControl:RequestEquipRemoveFactor(equipUid, slotIndex, cb)
    local request = {
        Uid = equipUid,
        SlotId = slotIndex,
    }
    XNetwork.Call(self.RequestName.DlcRelinkEquipRemoveFactorRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:AddOrUpdateEquip(res.EquipData)
        if cb then cb() end
    end)
end

--- 查询终盘Rank全服排行榜
---@param cb function 回调函数
function XDlcRelinkControl:RequestQueryFinalRankingRank(cb)
    XNetwork.Call(self.RequestName.DlcRelinkFinalRankingQueryRankRequest, {}, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self:UpdateFinalRankingQueryRankData(res)
        if cb then cb() end
    end)
end

--- 点赞
---@param playerId number 玩家Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestLike(playerId, cb)
    local request = {
        PlayerId = playerId,
    }
    XNetwork.Call(self.RequestName.DlcRelinkLikeRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:AddLikeInfoCache(XPlayer.Id, playerId)
        if cb then cb() end
    end)
end

--- 设置当前房间的匹配子模式与偏好关卡
---@param subMode number 匹配子模式
---@param preferredLevelIds number[] Casual 下勾选的偏好关卡；Rank 可传空
---@param cb function 成功回调
function XDlcRelinkControl:RequestSetMatchSubMode(subMode, preferredLevelIds, cb)
    local request = {
        SubMode = subMode,
        PreferredLevelIds = preferredLevelIds or {},
    }
    XNetwork.Call(self.RequestName.DlcRelinkSetMatchSubModeRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 创建新房间，并设置新房间的匹配子模式与偏好关卡。
---@param subMode number 匹配子模式
---@param preferredLevelIds number[] Casual 下勾选的偏好关卡；Rank 可传空
---@param cb function 成功回调
function XDlcRelinkControl:RequestCreateRoomAndSetMatchSubMode(subMode, preferredLevelIds, cb)
    local request = {
        SubMode = subMode,
        PreferredLevelIds = preferredLevelIds or {},
    }
    XNetwork.Call(self.RequestName.DlcRelinkCreateRoomAndSetMatchSubModeRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 退出当前房间并创建新房间，房间数据由 DlcRoomDataNotify 同步。
---@param cb function 成功回调
function XDlcRelinkControl:RequestQuitAndCreateRoom(cb)
    XNetwork.Call(self.RequestName.DlcRelinkQuitAndCreateRoomRequest, {}, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 激活/升级天赋
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestActivateTalent(characterId, styleType, talentId, cb)
    local request = {
        CharacterId = characterId,
        StyleType = styleType,
        TalentId = talentId,
    }
    XNetwork.Call(self.RequestName.DlcRelinkActivateTalentRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 回退天赋（返还天赋点，不返还金币和道具）
---@param characterId number 角色Id
---@param styleType number 风格类型
---@param talentId number 天赋Id
---@param cb function 回调函数
function XDlcRelinkControl:RequestDeactivateTalent(characterId, styleType, talentId, cb)
    local request = {
        CharacterId = characterId,
        StyleType = styleType,
        TalentId = talentId,
    }
    XNetwork.Call(self.RequestName.DlcRelinkDeactivateTalentRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 一键分配天赋
---@param characterId number
---@param styleType number
---@param cb function
function XDlcRelinkControl:RequestOneKeyUpgradeTalent(characterId, styleType, cb)
    local request = {
        CharacterId = characterId,
        StyleType = styleType,
    }
    XNetwork.Call(self.RequestName.DlcRelinkOneKeyUpgradeTalentRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then
            cb(res)
        end
    end)
end

--- 一键重置天赋
---@param characterId number
---@param styleType number
---@param cb function
function XDlcRelinkControl:RequestOneKeyResetTalent(characterId, styleType, cb)
    local request = {
        CharacterId = characterId,
        StyleType = styleType,
    }
    XNetwork.Call(self.RequestName.DlcRelinkOneKeyResetTalentRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then
            cb(res)
        end
    end)
end

--- 使用经验书升级角色
---@param characterId number 角色Id
---@param expBooks table<number, number> 经验书 itemId → 数量
---@param cb function 回调函数
function XDlcRelinkControl:RequestUseExpBooks(characterId, expBooks, cb)
    XMessagePack.MarkAsTable(expBooks)
    local request = {
        CharacterId = characterId,
        ExpBooks = expBooks,
    }
    XNetwork.Call(self.RequestName.DlcRelinkUseExpBooksRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        XEventManager.DispatchEvent(XEventId.EVENT_DLC_RELINK_CHARACTER_LEVEL_CHANGE, characterId)
        if cb then cb(res) end
    end)
end

--- 终盘Rank 备战阶段提交投票
---@param votes XDlcRelinkFinalRankingVoteItem[] 完整投票列表
---@param cb function 回调函数
function XDlcRelinkControl:RequestFinalRankingVoteOrder(votes, cb)
    local request = {
        Votes = votes or {},
    }
    XNetwork.Call(self.RequestName.DlcRelinkFinalRankingVoteOrderRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetFinalRankingHasVoted(true)
        if cb then cb() end
    end)
end

--- 终盘Rank 备战阶段放弃投票
---@param cb function 回调函数
function XDlcRelinkControl:RequestFinalRankingSkipVote(cb)
    XNetwork.Call(self.RequestName.DlcRelinkFinalRankingSkipVoteRequest, {}, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        self._Model:SetFinalRankingHasVoted(true)
        if cb then cb() end
    end)
end

--- 终盘Rank 备战确认/取消确认
---@param confirm boolean true=确认 false=取消确认
---@param cb function 回调函数
function XDlcRelinkControl:RequestFinalRankingPrepConfirm(confirm, cb)
    local request = {
        Confirm = confirm and true or false,
    }
    XNetwork.Call(self.RequestName.DlcRelinkFinalRankingPrepConfirmRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 终盘Rank 房主开/关精确匹配
---@param enable boolean true=开启 false=关闭
---@param cb function 回调函数
function XDlcRelinkControl:RequestFinalRankingSetExactMatch(enable, cb)
    local request = {
        Enable = enable and true or false,
    }
    XNetwork.Call(self.RequestName.DlcRelinkFinalRankingSetExactMatchRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 普通局 备战确认/取消确认
---@param confirm boolean true=确认 false=取消确认
---@param cb function 回调函数
function XDlcRelinkControl:RequestCasualPrepConfirm(confirm, cb)
    local request = {
        Confirm = confirm and true or false,
    }
    XNetwork.Call(self.RequestName.DlcRelinkCasualPrepConfirmRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 设置当前房间是否需要匹配队友
---@param enable boolean true=要匹配队友 false=不匹配队友
---@param cb function 回调函数
function XDlcRelinkControl:RequestSetNeedMatchTeammate(enable, cb)
    local request = {
        Enable = enable and true or false,
    }
    XNetwork.Call(self.RequestName.DlcRelinkSetNeedMatchTeammateRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--- 发布招募信息
function XDlcRelinkControl:RequestAnnounceRecruitment(title, channelList, abilityLimit, subMode, preferredLevelId, cb)
    local request = {
        Title = title,
        ChannelList = channelList,
        AbilityLimit = abilityLimit,
        SubMode = subMode,
        PreferredLevelId = preferredLevelId,
    }
    XNetwork.Call(self.RequestName.DlcRoomAnnounceRecruitRequest, request, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb(res) end
    end)
end

--- 通知服务端发送招募信息（世界频道需先由客户端切换）
function XDlcRelinkControl:RequestAnnounceRecruitmentAct(cb)
    XNetwork.Call(self.RequestName.DlcRoomAnnounceRecruitActRequest, {}, function(res)
        if res.Code ~= XCode.Success then
            self:OpenCommonTipCode(res.Code)
            return
        end
        if cb then cb() end
    end)
end

--endregion

return XDlcRelinkControl
