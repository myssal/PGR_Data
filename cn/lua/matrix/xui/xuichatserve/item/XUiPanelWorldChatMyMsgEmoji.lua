---@class XUiPanelWorldChatMyMsgEmoji : XUiNode
---@field PanelRaceNameplate UnityEngine.RectTransform 赛事铭牌容器节点
---@field PanelNameGroup UnityEngine.UI.HorizontalLayoutGroup 名字行布局组件
---@field PanelRaceNameplateGroup XAutoLayoutGroup 赛事铭牌布局组件
---@field private _RaceNameplate XUiPanelChatRaceNameplate 赛事铭牌组件
local XUiPanelWorldChatMyMsgEmoji = XClass(XUiNode, "XUiPanelWorldChatMyMsgEmoji")
local XUiPanelNameplate = require("XUi/XUiNameplate/XUiPanelNameplate")
local XUiPanelChatRaceNameplate = require("XUi/XUiChatServe/Item/XUiPanelChatRaceNameplate")

function XUiPanelWorldChatMyMsgEmoji:OnStart()
    self:InitAutoScript()

    local prefab = self.PanelMsg:Find("PanelName"):LoadPrefab(XMedalConfigs.XNameplatePanelPath)
    self.UiPanelNameplate = XUiPanelNameplate.New(prefab, self)
    -- self.UiPanelNameplate = XUiPanelNameplate.New(self.PanelNameplate, self)
    --赛事铭牌与普通铭牌互斥显示，节点由预制体提供，缺失时不构建
    if not XTool.UObjIsNil(self.PanelRaceNameplate) then
        self._RaceNameplate = XUiPanelChatRaceNameplate.New(self.PanelRaceNameplate, self)
        self._RaceNameplate:SetClickCallback(handler(self, self.OnRaceNameplateClick))
    end
    if self.PanelBg then
        self._PanelChatBoard = require('XUi/XUiChatServe/XUiChatBoard').New(self.PanelBg, self)
    end
end

-- auto
-- Automatic generation of code, forbid to edit
function XUiPanelWorldChatMyMsgEmoji:InitAutoScript()
    self.SpecialSoundMap = {}
    self:AutoAddListener()
end

function XUiPanelWorldChatMyMsgEmoji:GetAutoKey(uiNode, eventName)
    if not uiNode then return end
    return eventName .. uiNode:GetHashCode()
end

function XUiPanelWorldChatMyMsgEmoji:RegisterListener(uiNode, eventName, func)
    local key = self:GetAutoKey(uiNode, eventName)
    if not key then return end
    local listener = self.AutoCreateListeners[key]
    if listener ~= nil then
        uiNode[eventName]:RemoveListener(listener)
    end

    if func ~= nil then
        if type(func) ~= "function" then
            XLog.Error("XUiPanelWorldChatMyMsgEmoji:RegisterListener函数错误, 参数func需要是function类型, func的类型是" .. type(func))
        end

        listener = function(...)
            XLuaAudioManager.PlayBtnMusic(self.SpecialSoundMap[key], eventName)
            func(self, ...)
        end

        uiNode[eventName]:AddListener(listener)
        self.AutoCreateListeners[key] = listener
    end
end

function XUiPanelWorldChatMyMsgEmoji:AutoAddListener()
    self.AutoCreateListeners = {}
    XUiHelper.RegisterClickEvent(self, self.BtnView, self.OnBtnViewClick)
end
-- auto
function XUiPanelWorldChatMyMsgEmoji:OnBtnViewClick()
    if XDataCenter.RoomManager.RoomData and self.playerId == XPlayer.Id then
        --在房间中不能在聊天打开自己详情面板
        return
    end
    if XMVCA.XDlcRoom:IsInRoom() and self.playerId == XPlayer.Id then
        --在房间中不能在聊天打开自己详情面板
        return
    end
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(self.playerId)
end

function XUiPanelWorldChatMyMsgEmoji:RefreshBabelTowerLevel(chatData)
    local babelTowerIcon = XDataCenter.MedalManager.GetScoreTitleIconById(chatData.BabelTowerTitleId)
    local babelTowerLevel = chatData.BabelTowerLevel

    if babelTowerIcon then
        self.ImgBabelTowerLv:SetRawImage(babelTowerIcon)
        self.TxtBabelTowerLv.text = babelTowerLevel
        self.ImgBabelTowerLv.gameObject:SetActiveEx(true)
    else
        self.ImgBabelTowerLv.gameObject:SetActiveEx(false)
    end

end

function XUiPanelWorldChatMyMsgEmoji:RefreshGuildRankLevel(chatData)
    local rankLevel = chatData.GuildRankLevel
    local isJoin = XDataCenter.GuildManager.IsJoinGuild()
    
    if isJoin and chatData.ChannelType == ChatChannelType.Guild and rankLevel > 0 then
        self.TxtGuildPosition.text = XDataCenter.GuildManager.GetRankNameByLevel(rankLevel)
        self.RImgGuildPosition.gameObject:SetActiveEx(true)
        -- self.RImgGuildPosition:SetRawImage(XGuildConfig.GUildRankIcon[rankLevel])
    else
        self.RImgGuildPosition.gameObject:SetActiveEx(false)
    end
    local guildName = chatData.GuildName
    if chatData.ChannelType ~= ChatChannelType.Guild and guildName and guildName ~= "" then
        self.TxtNameGuild.gameObject:SetActiveEx(true)
        self.TxtNameGuild.text = string.format("[%s]", guildName)
    else
        self.TxtNameGuild.gameObject:SetActiveEx(false)
    end
end

function XUiPanelWorldChatMyMsgEmoji:Refresh(chatData)
    self.playerId = chatData.SenderId
    self.TxtName.text = XDataCenter.SocialManager.GetPlayerRemark(chatData.SenderId, chatData.NickName)

    self.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Head, self, self.CommonPlayerHead, chatData.Icon, chatData.HeadFrameId, chatData.SenderId ~= XPlayer.Id)
    
    self:RefreshBabelTowerLevel(chatData)
    self:RefreshGuildRankLevel(chatData)

    local icon = XDataCenter.ChatManager.GetEmojiIcon(chatData.Content)
    local medalConfig = XMedalConfigs.GetMeadalConfigById(chatData.CurrMedalId)
    local medalIcon = nil

    if medalConfig then
        medalIcon = medalConfig.MedalIcon
    end

    if icon ~= nil then
        local isDynamicEmoji = XDataCenter.ChatManager.IsDynamicEmoji(chatData.Content)
        self.RImgEmoji.gameObject:SetActiveEx(not isDynamicEmoji)
        self.ImgEmojiSprite.gameObject:SetActiveEx(isDynamicEmoji)
        if isDynamicEmoji then
            -- 刷新动态表情
            self:RefreshDynamicFace(chatData)
        else
            -- 静态表情
            self.RImgEmoji:SetRawImage(icon)
        end
    end
    if medalIcon ~= nil then
        self.ImgMedalIcon:SetRawImage(medalIcon)
        self.ImgMedalIcon.gameObject:SetActiveEx(true)
    else
        self.ImgMedalIcon.gameObject:SetActiveEx(false)
    end

    self:RefreshNameplate(chatData)

    if self._PanelChatBoard then
        -- 设置聊天框
        self._PanelChatBoard:Refresh(chatData.ChatBoardId, chatData.SenderId == XPlayer.Id)
        --表情Ui翻转
        self.RImgEmoji.transform.localScale = self._PanelChatBoard._IsMirror and Vector3(-1, 1, 1) or Vector3(1, 1, 1)
    end
end

--活动频道内整体按赛事铭牌渲染，与普通铭牌互斥
function XUiPanelWorldChatMyMsgEmoji:RefreshNameplate(chatData)
    if chatData.ChannelType == ChatChannelType.Activity then
        self.UiPanelNameplate.GameObject:SetActiveEx(false)
        if self._RaceNameplate then
            self._RaceNameplate:Refresh(chatData.RaceTitle, chatData:CheckIsSelfChat())
            if self.PanelRaceNameplateGroup and self.PanelRaceNameplateGroup.gameObject.activeInHierarchy then
                self.PanelRaceNameplateGroup:SetAllDirty()
            end
        end
    else
        if self._RaceNameplate then
            self._RaceNameplate:Close()
        end

        if XTool.IsNumberValid(chatData.NameplateId) then
            self.UiPanelNameplate:UpdateDataById(chatData.NameplateId)
            self.UiPanelNameplate.GameObject:SetActiveEx(true)
        else
            self.UiPanelNameplate.GameObject:SetActiveEx(false)
        end
    end

    if self.PanelNameGroup then
        CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelNameGroup.transform)
    end
end

---赛事铭牌点击：转交主界面打开详情，详情内容由主界面向赛事模块取
---@param raceTitle table 该气泡的赛事头衔快照
---@param isSelf boolean 该气泡是否由自己发送
function XUiPanelWorldChatMyMsgEmoji:OnRaceNameplateClick(raceTitle, isSelf)
    if not self.RootUi then
        return
    end
    self.RootUi:OpenRaceNameplateDetail(raceTitle, isSelf, self.PanelBg)
end

--刷新动态表情
function XUiPanelWorldChatMyMsgEmoji:RefreshDynamicFace(chatData)
    local emojiId = chatData.Content
    if not self.dynamicFaceId then
        self.dynamicFaceId = XDataCenter.ChatManager.CreateDynamicFace(self.ImgEmojiSprite, emojiId)
    else
        XDataCenter.ChatManager.SetDynamicFaceAtlas(self.dynamicFaceId, emojiId)
    end
end

--释放动态表情
function XUiPanelWorldChatMyMsgEmoji:ReleaseDynamicFace()
    if self.dynamicFaceId then
        XDataCenter.ChatManager.ReleaseDynamicFace(self.dynamicFaceId)
        self.dynamicFaceId = nil
    end
end

--重写父类释放
function XUiPanelWorldChatMyMsgEmoji:OnRelease()
    self:ReleaseDynamicFace()
end

return XUiPanelWorldChatMyMsgEmoji