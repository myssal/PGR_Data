---
---@class XUiMainLineBWPopupExplore: XLuaUi
---@field protected _Control XMainLineBWControl
---@field MessagePosId number 消息位置标识
---@field CurContentId number 当前展示的内容标识
---@field NextContentId number 下一条内容标识
---@field private _ChoiceGridList table<UnityEngine.GameObject, XUiGridMainLineBWPopupExploreChoice> 选项节点缓存
---@field ItemPanel XUiPanelMainLineBWPopupExploreGoods
---@field RolePanel XUiPanelMainLineBWPopupExploreRole
---@field SoundPanel XUiPanelMainLineBWPopupExploreSound
---@field InputSignalMediator XUiInputSignalMediator
---@field PanelGoods UnityEngine.RectTransform
---@field PanelCharacter UnityEngine.RectTransform
---@field PanelSoundWave UnityEngine.RectTransform
---@field BtnChoice XUiButton
---@field BtnTanchuangClose XUiButton
---@field ListChoice UnityEngine.RectTransform
---@field private _ChoiceGridClickHandler fun(index: number) BW 选项输入处理
local XUiMainLineBWPopupExplore = XLuaUiManager.Register(XLuaUi, "UiMainLineBWPopupExplore")

local XUiGridMainLineBWPopupExploreChoice = require("XUi/XUiMainLineBW/UiMainLineBWPopupExplore/XUiGridMainLineBWPopupExploreChoice")
local XUiPanelMainLineBWPopupExploreGoods = require("XUi/XUiMainLineBW/UiMainLineBWPopupExplore/XUiPanelMainLineBWPopupExploreGoods")
local XUiPanelMainLineBWPopupExploreRole = require("XUi/XUiMainLineBW/UiMainLineBWPopupExplore/XUiPanelMainLineBWPopupExploreRole")
local XUiPanelMainLineBWPopupExploreSound = require("XUi/XUiMainLineBW/UiMainLineBWPopupExplore/XUiPanelMainLineBWPopupExploreSound")
local XUiInputSignalMediator = require("XUi/XUiCommon/XUiInputSignalMediator")
local InputSignalType = {
    SelectChoice = 1,
}

--region Ui生命周期

--- 建立消息与选项缓存，再初始化预制体组件。
function XUiMainLineBWPopupExplore:OnAwake()
    self.MessagePosId = 0
    self.CurContentId = 0
    self.NextContentId = 0
    self._ChoiceGridList = {}
    self:InitComponents()
end

--- 新版预制体的三种内容面板由 BW 自己的节点类管理。
function XUiMainLineBWPopupExplore:InitComponents()
    self.BtnTanchuangClose:AddEventListener(function()
        self:Close()
    end)

    self.BtnChoice.gameObject:SetActiveEx(false)
    self.PanelGoods.gameObject:SetActiveEx(false)
    self.PanelCharacter.gameObject:SetActiveEx(false)
    self.PanelSoundWave.gameObject:SetActiveEx(false)
    self.ItemPanel = XUiPanelMainLineBWPopupExploreGoods.New(self.PanelGoods, self)
    self.RolePanel = XUiPanelMainLineBWPopupExploreRole.New(self.PanelCharacter, self)
    self.SoundPanel = XUiPanelMainLineBWPopupExploreSound.New(self.PanelSoundWave, self)
    ---@type XUiInputSignalMediator
    self.InputSignalMediator = XUiInputSignalMediator.New(self.GameObject, self, InputSignalType)
    self.InputSignalMediator:RegisterSignalHandler(InputSignalType.SelectChoice, handler(self, self.OnSelectChoiceSignal))
    self._ChoiceGridClickHandler = function(index)
        self.InputSignalMediator:ReceiveInputSignal(InputSignalType.SelectChoice, index)
    end
end

--- 从 BW 消息配置进入内容链。
---@param messagePosId number 消息位置标识
function XUiMainLineBWPopupExplore:OnStart(messagePosId)
    self.MessagePosId = messagePosId
    self.CurContentId = 0
    self.NextContentId = self._Control.MessageControl:GetMessageBeginContentId(self.MessagePosId)
    self:ShowNextContent()
end

function XUiMainLineBWPopupExplore:OnEnable()
    self.InputSignalMediator:StartInputSignalUpdateTimer()
end

function XUiMainLineBWPopupExplore:OnDisable()
    self.InputSignalMediator:StopInputSignalUpdateTimer()

    -- 关闭的时候检查是否全部选项点完
    self:_TrySetMessageAllRead()
end

--endregion

function XUiMainLineBWPopupExplore:ShowNextContent()
    local contentCfg = self._Control.MessageControl:GetMessageContentConfig(self.NextContentId)
    if contentCfg then
        self.CurContentId = self.NextContentId
        self:_UpdateContentShow(contentCfg)
    end
end

--- 按 BW 内容类型切换专属面板，选项仍使用 BW 配置和阅读缓存。
---@param contentCfg XTableBigWorldMainlineMessageContents
function XUiMainLineBWPopupExplore:_UpdateContentShow(contentCfg)
    local contentType = XMVCA.XMainLineBW.EnumConst.MESSAGE_CONTENT_TYPE
    if contentCfg.Type == contentType.NORMAL then
        self.ItemPanel:Close()
        self.SoundPanel:Close()
        self.RolePanel:Open()
        self.RolePanel:Refresh(contentCfg)
    elseif contentCfg.Type == contentType.ITEM_SHOW then
        self.SoundPanel:Close()
        self.RolePanel:Close()
        self.ItemPanel:Open()
        self.ItemPanel:Refresh(contentCfg)
    elseif contentCfg.Type == contentType.WITH_AUDIO then
        self.ItemPanel:Close()
        self.RolePanel:Close()
        self.SoundPanel:Open()
        self.SoundPanel:Refresh(contentCfg)
    else
        XLog.Error("[主线BWMessage][配置错误]内容类型无效，contentId=" .. tostring(contentCfg.Id) .. ", Type=" .. tostring(contentCfg.Type))
        return
    end

    if not XTool.IsTableEmpty(self._ChoiceGridList) then
        for i, v in pairs(self._ChoiceGridList) do
            v:Close()
        end
    end

    local count = #contentCfg.ConfirmContents
    XUiHelper.RefreshCustomizedList(self.ListChoice.transform, self.BtnChoice, count, function(index, go)
        local grid = self._ChoiceGridList[go]
        if not grid then
            grid = XUiGridMainLineBWPopupExploreChoice.New(go, self, self._ChoiceGridClickHandler, self.MessagePosId)
            self._ChoiceGridList[go] = grid
        end

        grid:Open()
        grid:Refresh(index, contentCfg.Id, contentCfg.ConfirmContents[index] or '')
    end)
end

function XUiMainLineBWPopupExplore:_TrySetMessageAllRead()
    local curState = self._Control.MessageControl:GetMessageStateById(self.MessagePosId)
    local allReadState = XMVCA.XMainLineBW.EnumConst.MESSAGE_STATE.ALL_READ
    if curState < allReadState and self._Control.MessageControl:CheckMessageAllReadFromCache(self.MessagePosId) then
        self._Control.MessageControl:DoMainLineBWMessageStateUpdateRequest(self.MessagePosId, allReadState)
    end
end

--region 信号处理

--- 信号处理：选择选项
function XUiMainLineBWPopupExplore:OnSelectChoiceSignal(index)
    -- 更新内容
    local contentCfg = self._Control.MessageControl:GetMessageContentConfig(self.CurContentId)
    if contentCfg then
        if XTool.IsTableEmpty(contentCfg.NextContentIds) then
            -- 约定配空表示结束
            self:Close()
            return
        end

        local nextId = contentCfg.NextContentIds[index]
        if not XTool.IsNumberValidEx(nextId) then
            XLog.Error("[主线Message][配置错误]messageContentId：" .. tostring(self.CurContentId) .. '文本内容选项索引：' .. tostring(index) .. '对应的下一个配置不存在')
            return
        end

        self.NextContentId = nextId
        self:ShowNextContent()
    end
end

--endregion

return XUiMainLineBWPopupExplore
