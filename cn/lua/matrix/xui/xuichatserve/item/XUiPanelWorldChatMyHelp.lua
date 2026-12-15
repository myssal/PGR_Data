---@class XUiPanelWorldChatMyHelp : XUiNode
---@field PanelRaceNameplate UnityEngine.RectTransform 赛事铭牌容器节点
---@field PanelNameGroup UnityEngine.UI.HorizontalLayoutGroup 名字行布局组件
---@field PanelRaceNameplateGroup XAutoLayoutGroup 赛事铭牌布局组件
---@field private _RaceNameplate XUiPanelChatRaceNameplate 赛事铭牌组件
local XUiPanelWorldChatMyHelp = XClass(XUiNode, "XUiPanelWorldChatMyHelp")
local XUiPanelNameplate = require("XUi/XUiNameplate/XUiPanelNameplate")
local XUiPanelChatRaceNameplate = require("XUi/XUiChatServe/Item/XUiPanelChatRaceNameplate")

local DEFAULT_TEXT_COLOR = XUiHelper.Hexcolor2Color("000000")

function XUiPanelWorldChatMyHelp:OnStart()
    if self.BtnGive then
        self.BtnGive.CallBack = function()
            self:OnClickBtnGive()
        end
    end
    if self.BtnView then
        XUiHelper.RegisterClickEvent(self, self.BtnView, self.OnBtnViewClick)
    end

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

function XUiPanelWorldChatMyHelp:OnClickBtnGive()
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    if self.SenderId and self.WordId then
        XDataCenter.SpringFestivalActivityManager.CollectWordsGiveWordToOthersRequest(self.WordId,self.SenderId,true,function(rewards)
            XUiManager.TipText("SpringFestivalSendWordSuccess")
            if not rewards then return end
            XUiManager.OpenUiTipReward(rewards)
        end)
    end
end

function XUiPanelWorldChatMyHelp:Refresh(chatData)
    self.ChatContent = chatData
    self.CreateTime = chatData.CreateTime
    self.SenderId = chatData.SenderId
    self.WordId = chatData.CollectWordId
    self.TxtWord.text = chatData.Content
    if self.TxtName then
        self.TxtName.text = chatData.NickName
    end
    if self.TxtNameGuild then
        self.TxtNameGuild.text = chatData.GuildName
    end
    local medalConfig = XMedalConfigs.GetMeadalConfigById(chatData.CurrMedalId)
    local medalIcon = nil
    if medalConfig then
        medalIcon = medalConfig.MedalIcon
    end
    if medalIcon ~= nil then
        self.ImgMedalIcon:SetRawImage(medalIcon)
        self.ImgMedalIcon.gameObject:SetActiveEx(true)
    else
        self.ImgMedalIcon.gameObject:SetActiveEx(false)
    end

    self.CommonPlayerHead = XUiHelper.RefreshOrInitCommonPlayerHead(self.Head, self, self.CommonPlayerHead, chatData.Icon, chatData.HeadFrameId, chatData.SenderId ~= XPlayer.Id)
    
    self:RefreshNameplate(chatData)

    -- 设置聊天框
    self._PanelChatBoard:Refresh(chatData.ChatBoardId, chatData.SenderId == XPlayer.Id)
    if self.TxtWord then
        self.TxtWord.color = self._PanelChatBoard:GetTextColor() or DEFAULT_TEXT_COLOR
    end
end

--活动频道内整体按赛事铭牌渲染，与普通铭牌互斥
function XUiPanelWorldChatMyHelp:RefreshNameplate(chatData)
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
function XUiPanelWorldChatMyHelp:OnRaceNameplateClick(raceTitle, isSelf)
    if not self.RootUi then
        return
    end
    self.RootUi:OpenRaceNameplateDetail(raceTitle, isSelf, self.PanelBg)
end

function XUiPanelWorldChatMyHelp:OnBtnViewClick()
    if XDataCenter.RoomManager.RoomData and self.playerId == XPlayer.Id then
        --在房间中不能在聊天打开自己详情面板
        return
    end
    if not XMVCA.XDlcRelink:CheckCanOpenOtherFunction() then
        return
    end
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(self.SenderId, nil, nil, self.ChatContent)
end

return XUiPanelWorldChatMyHelp