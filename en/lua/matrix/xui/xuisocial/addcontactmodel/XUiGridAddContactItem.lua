local XUiPlayerLevel = require("XUi/XUiCommon/XUiPlayerLevel")
local hasColor, hexColor = CS.XGame.ClientConfig:TryGetString("SocialOfflineHeadColor", false)
local OFFLINE_HEAD_COLOR = XUiHelper.Hexcolor2Color(hasColor and string.match(hexColor, "^%x%x%x%x%x%x$") or "828282")
local XUiGridAddContactItem = XClass(nil, "XUiGridAddContactItem")

function XUiGridAddContactItem:Ctor(ui)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.Parent = nil
    XTool.InitUiObject(self)
    self:InitAutoScript()
    self.GameObject:SetActive(false)
end

function XUiGridAddContactItem:Init(parent)
    self.Parent = parent
    self.RootUi = parent.RootUi
end

-- auto
-- Automatic generation of code, forbid to edit
function XUiGridAddContactItem:InitAutoScript()
    self.SpecialSoundMap = {}
    self:AutoAddListener()
end

function XUiGridAddContactItem:GetAutoKey(uiNode, eventName)
    if not uiNode then
        return
    end
    return eventName .. uiNode:GetHashCode()
end

function XUiGridAddContactItem:RegisterListener(uiNode, eventName, func)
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
            XLog.Error("XUiGridAddContactItem:RegisterListener函数错误, 参数func需要是function类型, func的类型是" .. type(func))
        end

        listener = function(...)
            XLuaAudioManager.PlayBtnMusic(self.SpecialSoundMap[key], eventName)
            func(self, ...)
        end

        uiNode[eventName]:AddListener(listener)
        self.AutoCreateListeners[key] = listener
    end
end

function XUiGridAddContactItem:AutoAddListener()
    self.AutoCreateListeners = {}
    self.BtnApplyFor.CallBack = function()
        self:OnBtnApplyForClick()
    end
    XUiHelper.RegisterClickEvent(self, self.BtnView, self.OnBtnViewClick)
end
-- auto
function XUiGridAddContactItem:OnBtnApplyForClick()
    local successCallBack = function()
        XDataCenter.SocialManager.RemoveRecommendPlay(self.Id)
        self.Parent:InitDynamicList()
    end
    XDataCenter.SocialManager.ApplyFriend(self.Id, successCallBack, successCallBack)
end

function XUiGridAddContactItem:OnBtnViewClick()
    --个人信息
    XDataCenter.PersonalInfoManager.ReqShowInfoPanel(self.Id)
end

function XUiGridAddContactItem:Hide()
    if self.GameObject:Exist() then
        self.GameObject:SetActive(false)
    end
end

function XUiGridAddContactItem:Show()
    if self.GameObject:Exist() then
        self.GameObject:SetActive(true)
    end
end

function XUiGridAddContactItem:Refresh(info)

    local medalConfig = XMedalConfigs.GetMeadalConfigById(info.CurrMedalId)
    local medalIcon = nil
    if medalConfig then
        medalIcon = medalConfig.MedalIcon
    end
    if medalIcon ~= nil then
        self.MedalRawImage:SetRawImage(medalIcon)
        self.MedalRawImage.gameObject:SetActiveEx(true)
    else
        self.MedalRawImage.gameObject:SetActiveEx(false)
    end

    self.Id = info.FriendId
    self.TxtName.text = info.NickName
    if info.Sign == nil or (string.len(info.Sign) == 0) then
        local text = CS.XTextManager.GetText('CharacterSignTip')
        self.TxtSign.text = text
    else
        self.TxtSign.text = info.Sign
    end

    XUiPlayerLevel.UpdateLevel(info.Level, self.TxtLevel)

    if XDataCenter.SocialManager.CheckIsFriend(self.Id) then
        self.BtnApplyFor:SetName(CS.XTextManager.GetText("ApplyButtonName2"))
        --好友
        self.BtnApplyFor:SetDisable(true, false)
    else
        self.BtnApplyFor:SetName(CS.XTextManager.GetText("ApplyButtonName1"))
        -- 申请
        self.BtnApplyFor:SetDisable(false, true)
    end

    if info.IsOnline then
        self.TxtOnline.gameObject:SetActiveEx(true)
        self.PanelRoleOffLine.gameObject:SetActiveEx(false)
        self.PanelRoleOnLine.gameObject:SetActiveEx(true)
        self.CommonPlayerHeadOn = XUiHelper.RefreshOrInitCommonPlayerHead(self.PanelRoleOnLine, self, self.CommonPlayerHeadOn, info.Icon, info.HeadFrameId, true)
        self.TxtTime.text = ""
    else
        self.TxtOnline.gameObject:SetActiveEx(false)
        self.PanelRoleOnLine.gameObject:SetActiveEx(false)
        self.PanelRoleOffLine.gameObject:SetActiveEx(true)
        self.CommonPlayerHeadOff = XUiHelper.RefreshOrInitCommonPlayerHead(self.PanelRoleOffLine, self, self.CommonPlayerHeadOff, info.Icon, info.HeadFrameId, true)
        self.CommonPlayerHeadOff:SetColor(OFFLINE_HEAD_COLOR)
        self.TxtTime.text = CS.XTextManager.GetText("FriendLatelyLogin") .. XUiHelper.CalcLatelyLoginTime(info.LastLoginTime)
    end

    self:Show()
end

return XUiGridAddContactItem