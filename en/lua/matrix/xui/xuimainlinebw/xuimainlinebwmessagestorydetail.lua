---@class XUiMainLineBWMessageStoryDetail : XLuaUi
---@field private _Control XMainLineBWControl
---@field private _PositionId number 当前交互点位置标识
---@field private _PlaybackPending boolean 本次播放是否正在提交
---@field BtnClose XUiComponent.XUiButton
---@field BtnPlay XUiComponent.XUiButton
---@field TxtName UnityEngine.UI.Text
---@field TxtDesc UnityEngine.UI.Text
---@field PanelMovie UnityEngine.Component
---@field PanelCG UnityEngine.Component
---@field RImgMovie UnityEngine.UI.RawImage
---@field ClearTag UnityEngine.Component
local XUiMainLineBWMessageStoryDetail = XLuaUiManager.Register(XLuaUi, "UiMainLineBWMessageStoryDetail")

local STORY_COVER = "Assets/Product/Texture/Image/UiFubenMainLineNew/UiFubenMainLineNewStoryBg1.png"

---初始化固定的 AVG 面板。
function XUiMainLineBWMessageStoryDetail:OnAwake()
    self:InitComponents()
end

---复用剧情详情预制体已有的按钮与 AVG 封面区域。
function XUiMainLineBWMessageStoryDetail:InitComponents()
    self.BtnClose:AddEventListener(handler(self, self.Close))
    self.BtnPlay:AddEventListener(handler(self, self.OnBtnPlayClick))
    self.PanelMovie.gameObject:SetActiveEx(true)
    self.PanelCG.gameObject:SetActiveEx(false)
    self.RImgMovie:SetRawImage(STORY_COVER)
end

---初始化本次打开的交互点，复用界面时也允许重新播放。
---@param positionId number 交互点位置标识
function XUiMainLineBWMessageStoryDetail:OnStart(positionId)
    self._PositionId = positionId
    self._PlaybackPending = false
    self:RefreshContent()
end

---每次显示时读取服务端确认的完成态。
function XUiMainLineBWMessageStoryDetail:OnEnable()
    self.Super.OnEnable(self)
    self:RefreshCompletion()
end

---按位置显示 AVG 的标题与描述。
function XUiMainLineBWMessageStoryDetail:RefreshContent()
    local config = self._Control.MessageControl:GetMessageBeginContentConfig(self._PositionId)
    if not config then
        self.TxtName.text = ""
        self.TxtDesc.text = ""
        local positionIdText = tostring(self._PositionId)
        XLog.Error("MainLineBW AVG 交互点缺少首条内容，PositionId=" .. positionIdText)
        return
    end

    self.TxtName.text = config.Name
    self.TxtDesc.text = config.Desc
end

---仅显示服务端已确认的完成标记。
function XUiMainLineBWMessageStoryDetail:RefreshCompletion()
    local state = self._Control.MessageControl:GetMessageStateById(self._PositionId)
    local completedState = XMVCA.XMainLineBW.EnumConst.MESSAGE_STATE.ALL_READ
    local isCompleted = state >= completedState
    self.ClearTag.gameObject:SetActiveEx(isCompleted)
end

---播放被受理才关闭详情；未受理时允许玩家重新尝试。
function XUiMainLineBWMessageStoryDetail:OnBtnPlayClick()
    if self._PlaybackPending then
        return
    end

    self._PlaybackPending = true
    local accepted = XMVCA.XMainLineBW:TryPlayMessageStory(self._PositionId)
    if not accepted then
        self._PlaybackPending = false
        XUiManager.TipCode(XCode.Fail)
        return
    end

    self:Close()
end

return XUiMainLineBWMessageStoryDetail
