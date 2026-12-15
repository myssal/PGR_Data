local XUiButtonLongClick = require("XUi/XUiCommon/XUiButtonLongClick")
---@class XUiPanelWorldChatMyMsgItem : XUiNode
---@field PanelRaceNameplate UnityEngine.RectTransform 赛事铭牌容器节点
---@field PanelNameGroup UnityEngine.UI.HorizontalLayoutGroup 名字行布局组件
---@field PanelRaceNameplateGroup XAutoLayoutGroup 赛事铭牌布局组件
---@field private _RaceNameplate XUiPanelChatRaceNameplate 赛事铭牌组件
local XUiPanelWorldChatMyMsgItem = XClass(XUiNode, "XUiPanelWorldChatMyMsgItem")
local XUiPanelNameplate = require("XUi/XUiNameplate/XUiPanelNameplate")
local XUiPanelChatRaceNameplate = require("XUi/XUiChatServe/Item/XUiPanelChatRaceNameplate")

local DEFAULT_TEXT_COLOR = XUiHelper.Hexcolor2Color("000000")

function XUiPanelWorldChatMyMsgItem:OnStart()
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
    
    -- 聊天文本复制功能
    ---@type XUiChatMsgCopy
    self._CopyCom = require('XUi/XUiChatServe/XUiChatMsgCopy').New(self.GameObject, self.Parent)

    self:InitAutoScript()
end
-- auto
-- Automatic generation of code, forbid to edit
function XUiPanelWorldChatMyMsgItem:InitAutoScript()
    self.SpecialSoundMap = {}
    self:AutoAddListener()
end

function XUiPanelWorldChatMyMsgItem:GetAutoKey(uiNode, eventName)
    if not uiNode then
        return
    end
    return eventName .. uiNode:GetHashCode()
end

function XUiPanelWorldChatMyMsgItem:RegisterListener(uiNode, eventName, func)
    local key = self:GetAutoKey(uiNode, eventName)
    if not key then
        return
    end
    local listener = self.AutoCreateListeners[key]
    if listener ~= nil then
        uiNode[eventName]:RemoveListener(listener)
    end

    if func ~= nil then
        if type(func) ~= "function" then
            XLog.Error("XUiPanelWorldChatMyMsgItem:RegisterListener函数错误, 参数func需要是function类型, func的类型是" .. type(func))
        end

        listener = function(...)
            XLuaAudioManager.PlayBtnMusic(self.SpecialSoundMap[key], eventName)
            func(self, ...)
        end

        uiNode[eventName]:AddListener(listener)
        self.AutoCreateListeners[key] = listener
    end
end

function XUiPanelWorldChatMyMsgItem:AutoAddListener()
    self.AutoCreateListeners = {}
    XUiHelper.RegisterClickEvent(self, self.BtnView, self.OnBtnViewClick)
    self:RegisterListener(self.TxtWord, "onHrefClick", self.OnBtnHrefClick)

    -- 添加长按事件
    if self.BtnClickPointer then
        ---@type XUiButtonLongClick
        self.CommonBtnLongLick = XUiButtonLongClick.New(self.BtnClickPointer, XScheduleManager.SECOND, self, nil, self.OnBtnLongClick, nil, true)
        
        -- 通用点击的层级比复制要高，需要将事件穿透给复制点击
        self.CommonBtnLongLick.Widget:AddTransmitWidget(self._CopyCom.ContentPointer.Widget)
    end
end

function XUiPanelWorldChatMyMsgItem:OnBtnLongClick()
    if self.LongClickCallBack then
        self.LongClickCallBack(self)
    end
end

-- auto
function XUiPanelWorldChatMyMsgItem:OnBtnViewClick()
    if XDataCenter.RoomManager.RoomData and self.playerId == XPlayer.Id then
        --在房间中不能在聊天打开自己详情面板
        return
    end
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(self.playerId, nil, nil, self.ChatContent)
end

function XUiPanelWorldChatMyMsgItem:OnBtnHrefClick(param)
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    XDataCenter.RoomManager.ClickEnterRoomHref(param, self.CreateTime)
end

function XUiPanelWorldChatMyMsgItem:RefreshBabelTowerLevel(chatData)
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

function XUiPanelWorldChatMyMsgItem:RefreshGuildRankLevel(chatData)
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

function XUiPanelWorldChatMyMsgItem:Refresh(chatData, longClickCb)
    self.LongClickCallBack = longClickCb
    self.CreateTime = chatData.CreateTime
    self.playerId = chatData.SenderId
    self.ChatContent = chatData.Content
    local playerName = XDataCenter.SocialManager.GetPlayerRemark(chatData.SenderId, chatData.NickName)
    self.TxtName.text = playerName
    
    self:RefreshBabelTowerLevel(chatData)
    self:RefreshGuildRankLevel(chatData)
    self.TxtWord.text = chatData.Content

    if not string.IsNilOrEmpty(chatData.CustomContent) then
        self.TxtWord.supportRichText = true
    else
        self.TxtWord.supportRichText = false
    end

    local medalConfig = XMedalConfigs.GetMeadalConfigById(chatData.CurrMedalId)
    local medalIcon = nil

    if medalConfig then
        medalIcon = medalConfig.MedalIcon
    end
    
    self.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Head, self, self.CommonPlayerHead, chatData.Icon, chatData.HeadFrameId, chatData.SenderId ~= XPlayer.Id)

    if medalIcon ~= nil then
        self.ImgMedalIcon:SetRawImage(medalIcon)
        self.ImgMedalIcon.gameObject:SetActiveEx(true)

        XDataCenter.MedalManager.LoadMedalEffect(self, self.ImgMedalIcon, chatData.CurrMedalId)
    else
        self.ImgMedalIcon.gameObject:SetActiveEx(false)
    end
    
    self:RefreshNameplate(chatData)

    -- 设置聊天框
    self._PanelChatBoard:Refresh(chatData.ChatBoardId, chatData.SenderId == XPlayer.Id)
    self:RefreshTextColor()

    -- 缓存待复制的文本
    self._CopyCom:SetMsg(chatData.Content)
end

--活动频道内整体按赛事铭牌渲染，与普通铭牌互斥
function XUiPanelWorldChatMyMsgItem:RefreshNameplate(chatData)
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
function XUiPanelWorldChatMyMsgItem:OnRaceNameplateClick(raceTitle, isSelf)
    if not self.RootUi then
        return
    end
    self.RootUi:OpenRaceNameplateDetail(raceTitle, isSelf, self.PanelBg)
end

function XUiPanelWorldChatMyMsgItem:RefreshTextColor()
    self.TxtWord.color = self._PanelChatBoard:GetTextColor() or DEFAULT_TEXT_COLOR
end

function XUiPanelWorldChatMyMsgItem:GetPlayerId()
    return self.playerId
end

function XUiPanelWorldChatMyMsgItem:GetContent()
    return self.Content
end

function XUiPanelWorldChatMyMsgItem:GetChatContent()
    return self.ChatContent
end

return XUiPanelWorldChatMyMsgItem