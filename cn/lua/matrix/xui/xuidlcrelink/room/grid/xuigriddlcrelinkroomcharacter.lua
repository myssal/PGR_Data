local XUiPanelRoleModel = require("XUi/XUiCharacter/XUiPanelRoleModel")
local XDlcMember = require("XModule/XDlcRoom/XEntity/XDlcMember")

---@class XUiGridDlcRelinkRoomCharacter : XUiNode
---@field private _Control XDlcRelinkControl
---@field Parent XUiDlcRelinkRoom
local XUiGridDlcRelinkRoomCharacter = XClass(XUiNode, "XUiGridDlcRelinkRoomCharacter")

local function SetActive(panel, active)
    if not XTool.UObjIsNil(panel) then
        panel.gameObject:SetActiveEx(active)
    end
end

--region 生命周期
function XUiGridDlcRelinkRoomCharacter:OnStart(index)
    self.Index = index
    self.RoleModelUi = self.Parent[string.format("PanelRoleModel%s", self.Index)]
    ---@type XUiPanelRoleModel
    self.RoleModel = XUiPanelRoleModel.New(self.RoleModelUi, self.Parent.Name, nil, true)
    self:RegisterUiEvents()
    -- 当前角色Id
    self.CurrentCharacterId = 0
end

function XUiGridDlcRelinkRoomCharacter:Refresh()
    local isInRoom = XMVCA.XDlcRoom:IsInRoom()
    -- 教学/木桩关不在房间中，此时只有自己的格位有内容
    if not isInRoom and not self:IsSelfSlot() then
        self:HideSlot()
        return
    end

    ---@type XDlcTeam
    local team = isInRoom and XMVCA.XDlcRoom:GetTeam() or nil
    local member = team and team:GetMember(self.Index)
    local characterId = self:GetCharacterId()
    -- 备战阶段无房主概念，队伍已锁定
    local isPrepareStage = self._Control:IsInPrepProcess()

    self:RefreshSlot(characterId, isPrepareStage, isInRoom)
    self:RefreshPlayerInfo(member, isInRoom)
    self:RefreshLeaderState(team, member, isPrepareStage)
    self:RefreshReadyState(member, isPrepareStage)
    self:RefreshCharacterInfo(member, characterId)
    self:RefreshScore(member, characterId)
    self:RefreshCharacterModel()
end

-- 房间外的非自己格位：整体隐藏
function XUiGridDlcRelinkRoomCharacter:HideSlot()
    SetActive(self.GridAdd, false)
    SetActive(self.BtnInfo, false)
    SetActive(self.PanelInfo, false)
    SetActive(self.ImgLeader, false)
    SetActive(self.BtnExchange, false)
    SetActive(self.BtnKick, false)
    SetActive(self.PanelReady, false)
    SetActive(self.PanelWaiting, false)
    self:StopChatTimer()
    -- 无角色时模型自动隐藏
    self:RefreshCharacterModel()
end

function XUiGridDlcRelinkRoomCharacter:OnDisable()
    self.CurrentCharacterId = 0
    self.RoleModel:HideRoleModel()
    self:StopChatTimer()
end
--endregion

--region 数据获取
-- 是否自己所在的格位（房间外只有该格位有内容）
function XUiGridDlcRelinkRoomCharacter:IsSelfSlot()
    return self.Index == XEnumConst.DlcRelink.DefaultSelfIndex
end

--获取本格位对应的队伍成员
---@return XDlcMember
function XUiGridDlcRelinkRoomCharacter:GetMember()
    local team = XMVCA.XDlcRoom:GetTeam()
    return team and team:GetMember(self.Index)
end

-- 本格位角色的风格
---@param member XDlcMember
function XUiGridDlcRelinkRoomCharacter:GetStyleType(member, characterId)
    if member then
        return member:GetStyleType()
    end
    return self._Control:GetStyleTypeByCharacterId(characterId)
end

-- 本格位角色的战力
---@param member XDlcMember
function XUiGridDlcRelinkRoomCharacter:GetTotalAbility(member, characterId)
    if member then
        return member:GetRelinkTotalScore() or 0
    end
    return self._Control:GetCharacterTotalScore(characterId) or 0
end

function XUiGridDlcRelinkRoomCharacter:GetPlayerId()
    if XMVCA.XDlcRoom:IsInRoom() then
        local member = self:GetMember()
        return member and member:GetPlayerId() or 0
    elseif self:IsSelfSlot() then
        return XPlayer.Id
    else
        return 0
    end
end

function XUiGridDlcRelinkRoomCharacter:GetCharacterId()
    if XMVCA.XDlcRoom:IsInRoom() then
        local member = self:GetMember()
        return member and member:GetCharacterId() or 0
    elseif self:IsSelfSlot() then
        local lockCharacterId = self._Control:GetCurLevelLockCharacterId()
        if XTool.IsNumberValid(lockCharacterId) then
            return lockCharacterId
        end
        return self._Control:GetFightCharacterId()
    else
        return 0
    end
end
--endregion

--region 占位与交互
-- 空位占位、加号、卡片点击区
---@param characterId number 本格位角色，0表示空位
---@param isPrepareStage boolean 备战阶段队伍已锁定
---@param isInRoom boolean 是否在房间中
function XUiGridDlcRelinkRoomCharacter:RefreshSlot(characterId, isPrepareStage, isInRoom)
    local hasCharacter = XTool.IsNumberValid(characterId)
    -- 训练模式（教学/木桩关）为单人且不在房间中
    local isSingle = not isInRoom or self._Control:IsTrainingRoomSubMode()
    local isEmptySlot = not isSingle and not hasCharacter

    SetActive(self.GridAdd, isEmptySlot and not isPrepareStage)
    SetActive(self.BtnInfo, hasCharacter)
    SetActive(self.PanelInfo, hasCharacter)
end
--endregion

--region 玩家信息
-- 玩家名字与段位图标
---@param member XDlcMember
---@param isInRoom boolean
function XUiGridDlcRelinkRoomCharacter:RefreshPlayerInfo(member, isInRoom)
    if member then
        self.TxtName.text = member:GetName() or ""
        self:RefreshRankIcon(member)
    else
        -- 房间外只剩自己的格位，取本地玩家名
        self.TxtName.text = isInRoom and "" or XPlayer.Name
        self.ImgRankIcon.transform.parent.gameObject:SetActiveEx(false)
    end
end

-- 段位图标：仅排位子模式显示
---@param member XDlcMember
function XUiGridDlcRelinkRoomCharacter:RefreshRankIcon(member)
    if not self._Control:IsRankRoomSubMode() then
        self.ImgRankIcon.transform.parent.gameObject:SetActiveEx(false)
        return
    end
    local finalRankingId = member and member:GetRelinkFinalRankingId()
    if not XTool.IsNumberValid(finalRankingId) then
        self.ImgRankIcon.transform.parent.gameObject:SetActiveEx(false)
        return
    end
    self.ImgRankIcon.transform.parent.gameObject:SetActiveEx(true)
    local icon = self._Control:GetFinalRankingIcon(finalRankingId)
    self.ImgRankIcon:SetSprite(icon)
end
--endregion

--region 房主
-- 房主标记与房主操作（换房主/踢人），备战阶段无房主概念
---@param team XDlcTeam
---@param member XDlcMember
---@param isPrepareStage boolean
function XUiGridDlcRelinkRoomCharacter:RefreshLeaderState(team, member, isPrepareStage)
    local isSelfLeader = team and team:IsSelfLeader()
    local isSelf = member and member:IsSelf()
    local isLeader = member and member:IsLeader()
    local hasCharacter = member and member:GetCharacterId() > 0
    -- 队伍人数（用于房主Icon：仅有其他队友时才显示）
    local memberAmount = team and team:GetMemberAmount() or 0
    -- 全员返房且非备战阶段，房主才能踢人或转让房主。
    local canOperate = not isPrepareStage and isSelfLeader and not team:HasInGameMember() and not isSelf and hasCharacter

    SetActive(self.ImgLeader, isLeader and memberAmount > 1 and not isPrepareStage)
    SetActive(self.BtnExchange, canOperate)
    SetActive(self.BtnKick, canOperate)

    self:CheckBecomeLeaderTips(isSelf, isLeader, team and team:GetRoomId())
end

-- 同一房间内，自己由非房主变为房主时提示
---@param isSelf boolean|nil
---@param isLeader boolean|nil
---@param roomId string|number|nil 当前房间Id，无队伍时为空
function XUiGridDlcRelinkRoomCharacter:CheckBecomeLeaderTips(isSelf, isLeader, roomId)
    -- 仅跟踪自己。
    if not isSelf then
        self._LeaderRoomId = nil
        self._IsLeader = nil
        return
    end

    local isSameRoom = roomId and roomId ~= 0 and self._LeaderRoomId == roomId
    local isChanged = self._IsLeader == false and isLeader
    -- 提示前更新状态。
    self._LeaderRoomId = roomId
    self._IsLeader = isLeader

    if isSameRoom and isChanged then
        self._Control:OpenCommonTipText("BecomeLeaderTips")
    end
end
--endregion

--region 准备与备战
-- 准备/备战勾选与备战中提示
---@param member XDlcMember
---@param isPrepareStage boolean
function XUiGridDlcRelinkRoomCharacter:RefreshReadyState(member, isPrepareStage)
    local isTraining = self._Control:IsTrainingRoomSubMode()
    local isLeader = member and member:IsLeader()
    local hasCharacter = member and member:GetCharacterId() > 0
    local isPreparing = member and member:IsPreparing()
    local isInGame = member and member:IsInGame()
    local isChecked = self:IsMemberChecked(member, isPrepareStage)

    -- 备战阶段全员显示备战勾选（无房主概念），非备战阶段仅队员显示准备勾选
    SetActive(self.PanelReady, hasCharacter and (isPrepareStage or not isLeader))
    SetActive(self.ImgReadyOn, isChecked)
    -- 游戏中占位优先于备战显示
    local isWaiting = not isTraining and (isPreparing or isInGame)
    SetActive(self.PanelWaiting, isWaiting)
    if isWaiting and self.TxtWaiting then
        self.TxtWaiting.text = self._Control:GetClientConfig(isInGame and "RoomMemberInGameText" or "RoomMemberPreparingText")
    end
end

-- 勾选态：备战阶段取终盘Rank确认状态，非备战阶段取房间准备状态
---@param member XDlcMember
---@param isPrepareStage boolean
function XUiGridDlcRelinkRoomCharacter:IsMemberChecked(member, isPrepareStage)
    if not member then
        return false
    end
    if isPrepareStage then
        return self._Control:IsPlayerPrepConfirmed(member:GetPlayerId())
    end
    return member:IsReady()
end
--endregion

--region 角色信息
-- 职业图标与角色风格
---@param member XDlcMember
---@param characterId number
function XUiGridDlcRelinkRoomCharacter:RefreshCharacterInfo(member, characterId)
    if not XTool.IsNumberValid(characterId) then
        return
    end
    local styleType = self:GetStyleType(member, characterId)
    -- 职业图标
    self.RImgOccupation:SetRawImageEx(self._Control:GetCharacterOccupationIcon(characterId, styleType))
    -- 角色风格图标与名称
    self.RImgType:SetRawImageEx(self._Control:GetCharacterStyleIcon(characterId, styleType))
    self.TxtType.text = self._Control:GetCharacterStyleName(characterId, styleType)
end

-- 角色评分与是否满足关卡推荐
---@param member XDlcMember
---@param characterId number
function XUiGridDlcRelinkRoomCharacter:RefreshScore(member, characterId)
    if not XTool.IsNumberValid(characterId) then
        return
    end
    -- 角色评分
    local totalAbility = self:GetTotalAbility(member, characterId)
    self.TxtLv1.text = totalAbility
    self.TxtLv2.text = totalAbility
    -- 所选关卡的推荐战力，多选时需全部满足
    local isEnough = true
    for _, levelId in ipairs(self._Control:GetCurrentSelectLevelIds()) do
        if totalAbility < self._Control:GetLevelAbilityLimit(levelId) then
            isEnough = false
            break
        end
    end
    SetActive(self.LvNormal, isEnough)
    SetActive(self.LvNotEnough, not isEnough)
end
--endregion

--region 角色模型
function XUiGridDlcRelinkRoomCharacter:RefreshCharacterModel()
    local characterId = self:GetCharacterId()
    if self.CurrentCharacterId == characterId then
        return
    end
    self.CurrentCharacterId = characterId

    if characterId > 0 then
        self.RoleModel:ShowRoleModel()
        local fashionId = XMVCA.XDlcRelink:GetCharacterFashionId(characterId)
        local weaponId = XMVCA.XDlcRelink:GetCharacterWeaponId(characterId)
        self.RoleModel:UpdateRobotModel(nil, characterId, nil, fashionId, weaponId, nil, nil, self.RoleModelUi, self.Parent.Name)
    else
        self.RoleModel:HideRoleModel()
    end
end
--endregion

--region 聊天气泡
function XUiGridDlcRelinkRoomCharacter:RefreshChat(chatData, receiveTime)
    local isEmoji = chatData.MsgType == ChatMsgType.Emoji
    local nowTime = XTime.GetServerNowTimestamp()
    local leftTime = (receiveTime or nowTime) + XFubenConfigs.ROOM_WORLD_TIME - nowTime

    self:StopChatTimer()

    if leftTime > 0 then
        if isEmoji then
            local icon = XDataCenter.ChatManager.GetEmojiIcon(chatData.Content)
            self.RImgEmoji:SetRawImage(icon)
        else
            self.TxtDesc.text = chatData.Content or ""
        end

        self.ChatTimer = XScheduleManager.ScheduleOnce(function()
            if XTool.UObjIsNil(self.GameObject) then
                return
            end
            self.ChatTimer = nil
            self.PanelChatEnable.gameObject:SetActiveEx(false)
            self.PanelChat.gameObject:SetActiveEx(false)
        end, XScheduleManager.SECOND * leftTime)

        self.PanelChat.gameObject:SetActiveEx(true)
        self.PanelDailog.gameObject:SetActiveEx(not isEmoji)
        self.PanelEmoji.gameObject:SetActiveEx(isEmoji)
        self.PanelChatEnable.gameObject:SetActiveEx(true)
        self.PanelChatEnable:PlayTimelineAnimation()
    else
        self.PanelChat.gameObject:SetActiveEx(false)
    end
end

function XUiGridDlcRelinkRoomCharacter:StopChatTimer()
    if self.ChatTimer then
        XScheduleManager.UnSchedule(self.ChatTimer)
        self.ChatTimer = nil
    end
    self.PanelChatEnable.gameObject:SetActiveEx(false)
    self.PanelChat.gameObject:SetActiveEx(false)
end
--endregion

--region 房间进出
-- 任何一种方式离开房间时执行
function XUiGridDlcRelinkRoomCharacter:RefreshOnRoomLeave()
    self._LeaderRoomId = nil
    self._IsLeader = nil
end

-- 任何一种方式进入房间时执行
function XUiGridDlcRelinkRoomCharacter:RefreshBeforeIntoRoom()
    self._LeaderRoomId = nil
    self._IsLeader = nil
end
--endregion

--region UI事件
function XUiGridDlcRelinkRoomCharacter:RegisterUiEvents()
    self.BtnExchange:AddEventListener(handler(self, self.OnBtnExchangeClick))
    self.BtnKick:AddEventListener(handler(self, self.OnBtnKickClick))
    self.BtnInfo:AddEventListener(handler(self, self.OnCardClick))
    self.BtnAdd:AddEventListener(handler(self, self.OnCardClick))
end

-- 备战阶段的操作限制：锁定后屏蔽所有跳转，已备战完成后不可再修改
---@return boolean 是否允许操作
function XUiGridDlcRelinkRoomCharacter:CheckCanOperateInPrepareStage()
    if not self._Control:IsInPrepProcess() then
        return true
    end
    -- 锁定阶段（正在前往战场）屏蔽所有跳转
    if self._Control:IsPrepLocked() then
        return false
    end
    -- 已点击备战完成，不可再修改
    if self._Control:IsSelfPrepConfirmed() then
        self._Control:OpenCommonTipText("RoomCharacterInPrepInReady")
        return false
    end
    return true
end

-- 自己 -> 角色养成；空位 -> 邀请好友；队友 -> 查看信息
function XUiGridDlcRelinkRoomCharacter:OnCardClick()
    if not self:CheckCanOperateInPrepareStage() then
        return
    end

    -- 房间外只有自己，无邀请与查看他人
    if not XMVCA.XDlcRoom:IsInRoom() then
        -- 仅当前关卡配置了锁定角色时禁止换角
        if self._Control:IsCurLevelCharacterLocked() then
            if self:IsSelfSlot() then
                self._Control:OpenCommonTipText("ForbidSelectRoleTip")
            end
            return
        end
        self:OpenSelfRole(self:GetCharacterId())
        return
    end

    local member = self:GetMember()
    local characterId = member and member:GetCharacterId() or 0

    if member and member:IsSelf() then
        self:OpenSelfRole(characterId)
        return
    end

    -- 没有人或没有角色 -> 邀请好友（备战阶段队伍已锁定，不可再邀请）
    if not XTool.IsNumberValid(characterId) then
        if not self._Control:IsInPrepProcess() then
            if self._Control:IsRoomWaitingForFight() then
                self._Control:OpenCommonTipText("RoomWaitingForFightTips")
                return
            end
            self._Control:OpenFriendInviteUi("UiDlcRelinkPopupPlayerInvite")
        end
        return
    end

    self:OpenOtherRole(member)
end

-- 查看自己角色
---@param characterId number
function XUiGridDlcRelinkRoomCharacter:OpenSelfRole(characterId)
    if not XTool.IsNumberValid(characterId) then
        return
    end
    XLuaUiManager.Open("UiDlcRelinkCharacter", characterId)
end

-- 查看他人角色
---@param member XDlcMember
function XUiGridDlcRelinkRoomCharacter:OpenOtherRole(member)
    if not member then
        return
    end
    ---@type XDlcMember
    local cloneMember = XDlcMember.New()
    cloneMember:Clone(member)
    XLuaUiManager.Open("UiDlcRelinkCharacterOther", cloneMember)
end

-- 房主对本格位队员的操作（换房主/踢人）前置校验
-- 确认弹窗回调必须按原 playerId 重查，不能按可能已换人的槽位重新选目标。
---@param playerId number|nil
---@return XDlcMember|nil
function XUiGridDlcRelinkRoomCharacter:GetLeaderOperateTarget(playerId)
    if self._Control:IsInPrepProcess() then
        return nil
    end
    local team = XMVCA.XDlcRoom:GetTeam()
    if not team or not team:IsSelfLeader() or team:HasInGameMember() then
        return nil
    end
    local member
    if playerId then
        member = team:GetMemberById(playerId)
    else
        member = team:GetMember(self.Index)
    end
    -- 目标必须是已选角色的其他队员
    if not member or member:IsEmpty() or member:IsSelf() or not XTool.IsNumberValid(member:GetCharacterId()) then
        return nil
    end
    return member
end

function XUiGridDlcRelinkRoomCharacter:OnBtnExchangeClick()
    if XMVCA.XDlcRoom:IsMatching() then
        self._Control:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return
    end
    local member = self:GetLeaderOperateTarget()
    if not member then
        return
    end

    local playerId = member:GetPlayerId()
    local title = self._Control:GetClientConfig("TipTitle")
    local data = self._Control:GetClientConfigParams("ChangeLeaderConfirmTipContent")
    local content = data[1] or ""
    local extraData = { ConfirmText = data[2] or "", CancelText = data[3] or "", TipsKey = "ChangeLeaderConfirm", }
    self._Control:OpenCommonTipDialog(title, content, nil, function()
        if XTool.UObjIsNil(self.GameObject) or not self:GetLeaderOperateTarget(playerId) then
            return
        end
        XMVCA.XDlcRoom:ChangeLeader(playerId)
    end, extraData)
end

function XUiGridDlcRelinkRoomCharacter:OnBtnKickClick()
    if XMVCA.XDlcRoom:IsMatching() then
        self._Control:OpenCommonTipCode(XCode.MatchPlayerIsMatching)
        return
    end
    local member = self:GetLeaderOperateTarget()
    if not member then
        return
    end

    local playerId = member:GetPlayerId()
    local title = XUiHelper.GetText("TipTitle")
    local kickOutMessage = XUiHelper.GetText("DlcRoomKickOutTip")
    self._Control:OpenCommonTipDialog(title, kickOutMessage, nil, function()
        if XTool.UObjIsNil(self.GameObject) or not self:GetLeaderOperateTarget(playerId) then
            return
        end
        XMVCA.XDlcRoom:KickOut(playerId, function()
            if XTool.UObjIsNil(self.GameObject) then
                return
            end
            self:Refresh()
        end)
    end, { TipsKey = "DlcRoomKickOut" })
end
--endregion

return XUiGridDlcRelinkRoomCharacter
