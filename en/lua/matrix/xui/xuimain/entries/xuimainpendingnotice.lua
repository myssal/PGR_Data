---@class XUiMainPendingNotice : XUiNode
local XUiMainPendingNotice = XClass(XUiNode, "XUiMainPendingNotice")

local PendingType = {
    None = 0,
    Mail = 1,
    Notice = 2,
}

-- 文案节点跨 prefab 版本的两种落点：BtnNotice 三态子节点内各一份 / 旧 prefab 的 PanelNotice 直属单份
local TextSource = {
    None = 0,
    ButtonTxtGroup = 1,
    PanelDirect = 2,
}

local NOTICE_TEXT_NAME = "TxtNoticeContent"

-- BtnNotice 子树内的文案路径（相对 BtnNotice，按新到旧排列）：
-- 新版把 Normal 态文案包进 TxtMask 裁剪层；过渡版 Normal 直属。三态（Normal/Press/Disable）同名的 Text 由 SetTxtByObjName 一次同刷
local BTN_NOTICE_TEXT_PATHS = {
    "Normal/TxtMask/" .. NOTICE_TEXT_NAME,
    "Normal/" .. NOTICE_TEXT_NAME,
}

-- 滚动只认新版包进 TxtMask 的那份文案：旧 prefab 没有裁剪层，横移会露到框外
local TEXT_MASK_PATH = "Normal/TxtMask"

-- 文案滚动速度（像素/秒）：与终端音乐播放入口同一节奏——最后一个字出框后从头再来
local NOTICE_TEXT_SCROLL_SPEED = 40
local TEXT_SCROLL_PAUSE_INTERVAL = CS.XGame.ClientConfig:GetFloat("TipsMainViewTextMovePauseInterval")
local CsTween = CS.DG.Tweening
local HorizontalWrapMode = CS.UnityEngine.HorizontalWrapMode

local PENDING_EVENTS = {
    XAgencyEventId.EVENT_MAIL_SYNC,
    XAgencyEventId.EVENT_MAIL_READ,
    XAgencyEventId.MAIL_STATUS_GETREWARD,
    XAgencyEventId.EVENT_MAIL_DELETE,
    XAgencyEventId.EVENT_MAIL_GET_MAIL_REWARD,
    XAgencyEventId.EVENT_MAIL_GET_ALL_MAIL_REWARD,
    XAgencyEventId.EVENT_MAIL_COUNT_CHANGE,
    XAgencyEventId.EVENT_FAVORITE_MAIL_SYNC,
    XAgencyEventId.EVENT_GET_FAVORITE_MAIL_SYNC,
    XEventId.EVENT_ACTIVITY_NOTICE_READ_CHANGE,
}

function XUiMainPendingNotice:OnStart()
    self.BtnNotice = self.Transform:Find("BtnNotice"):GetComponent(typeof(CS.XUiComponent.XUiButton))
    self._TextSource, self.PanelTxtNoticeContent = self:_ResolveTextSource()
    if self._TextSource == TextSource.None then
        -- 新 Lua 与旧预制体过渡期可能完全对不上：公告条不再有文案，但不影响按钮/红点等其余行为
        XLog.Error("[XUiMainPendingNotice] prefab 内未找到文案节点 " .. NOTICE_TEXT_NAME .. "，公告条文案停更")
    end
    self:_InitTextScroll()
    self.BtnNotice:AddLuaEventListener(self.OnBtnNoticeClick, self)
end

---文案节点按 prefab 版本探测（新 prefab 提交后 AB 未扩散前，旧 prefab 仍在跑）
---@return number TextSource, UnityEngine.UI.Text|nil 旧布局时一并返回根下那份文案组件
function XUiMainPendingNotice:_ResolveTextSource()
    for _, path in ipairs(BTN_NOTICE_TEXT_PATHS) do
        if XUiHelper.TryGetComponent(self.BtnNotice.transform, path) then
            return TextSource.ButtonTxtGroup, nil
        end
    end
    -- 旧 prefab：文案挂在 PanelNotice 根下且未进 UiObject NameList，走双源（条目优先 + 路径兜底）；
    -- 顺带把组件类型校验掉，只判节点存在会让 half-broken prefab 在写文案时才崩
    local panelText = XUiObjectUtil.GetOrFindText(self, NOTICE_TEXT_NAME)
    if not panelText then
        return TextSource.None, nil
    end
    return TextSource.PanelDirect, panelText
end

---绑定滚动所需的文案与裁剪框（旧 prefab 无 TxtMask，两个字段留空即不滚）
function XUiMainPendingNotice:_InitTextScroll()
    local maskRect = XUiHelper.TryGetComponent(self.BtnNotice.transform, TEXT_MASK_PATH, typeof(CS.UnityEngine.RectTransform))
    if not maskRect then
        return
    end
    local text = XUiHelper.TryGetComponent(maskRect, NOTICE_TEXT_NAME, typeof(CS.UnityEngine.UI.Text))
    if not text then
        return
    end
    self._ScrollMaskRect = maskRect
    self._ScrollText = text
    self._ScrollTextRect = text.rectTransform
    -- 滚动的两个不变量在绑定期取一次：起滚/停滚都按 anchoredPosition 相对位移写回，
    -- 停滚时还原美术在 prefab 上配的排版模式；裁剪层无 LayoutGroup 驱动，基准不会运行期变化
    self._ScrollTextBaseX = self._ScrollTextRect.anchoredPosition.x
    self._ScrollTextDefaultOverflow = text.horizontalOverflow
end

function XUiMainPendingNotice:OnEnable()
    self:Refresh()
end

function XUiMainPendingNotice:OnDisable()
    self.Parent:SetNoticeBellPlaying(false)
    self:_StopTextScroll()
end

function XUiMainPendingNotice:OnDestroy()
    -- 无待处理关闭后节点停在 Disable 态，OnEnableUi 派发链会被 _IsNodeShow 门挡住、
    -- 收尾注册的监听没有配对的 OnDisableUi 注销；销毁时在此兜底注销（Remove 幂等）
    if self._LuaEvents then
        for i = 1, #self._LuaEvents do
            XUIEventBind.RemoveEventListener(self._LuaEvents[i], self.OnNotify, self)
        end
    end
    self:_StopTextScroll()
end

function XUiMainPendingNotice:OnGetLuaEvents()
    return PENDING_EVENTS
end

function XUiMainPendingNotice:OnNotify()
    self:Refresh()
end

function XUiMainPendingNotice:GetPendingType()
    local isMailShielded = XFunctionManager.CheckFunctionFitter(XFunctionManager.FunctionName.Mail)
    local isMailAvailable = not isMailShielded and not XUiManager.IsHideFunc
    if isMailAvailable and XMVCA.XMail:HasPendingMail() then
        return PendingType.Mail, nil
    end

    if not XUiManager.IsHideFunc then
        local noticeType = XDataCenter.NoticeManager.GetFirstPendingInGameNoticeType()
        if noticeType ~= nil then
            return PendingType.Notice, noticeType
        end
    end

    return PendingType.None, nil
end

function XUiMainPendingNotice:Refresh()
    self._PendingType, self._NoticeType = self:GetPendingType()
    if self._PendingType == PendingType.None then
        self:_SetStripActive(false)
        return
    end

    local textKey = "MainPendingNoticeText"
    if self._PendingType == PendingType.Mail then
        textKey = "MainPendingMailText"
    end
    local text = XUiHelper.GetText(textKey)
    -- 文案每次刷新都写（与改版前一致；Text.text 同值写入内部直接短路，不产生重建）
    self:_SetText(text)
    -- 只有文案真变了才重排滚动：事件驱动的刷新不该把正在滚的文案打断重来
    if text ~= self._NoticeText then
        self._NoticeText = text
        self:_StopTextScroll()
        -- 排版宽度等公告条显示后再量（隐藏状态下量文本宽度不可靠）
        self._ScrollTextWidth = nil
    end
    self:_SetStripActive(true)
end

---公告条显隐的唯一落点：走框架 Open/Close 同步节点状态与 GO 显隐
---（裸 SetActiveEx 会留下 _IsNodeShow=true 的脱钩态，UiMain 栈恢复派发 OnEnableUi 时
---_CheckUIActive 必报 activeInHierarchy 依旧为 false）；铃铛循环动效与文案滚动跟着显隐启停
---@param isActive boolean
function XUiMainPendingNotice:_SetStripActive(isActive)
    -- 铃铛动效归皮肤 Anim 系统，本节点只上报"有无内容"，由所属面板转达
    self.Parent:SetNoticeBellPlaying(isActive)
    -- 外层闸门：本节点 GO 上还挂着 C# XFunctionShowControl（Id=1003，Enable Lua Proxy 未开、
    -- Auto Init 开启），它自判 ShowCondition 后直接改 PanelNotice 的 activeSelf，绕过 XUiNode 的
    -- Open/Close，也不受 _IsNodeShow 约束；关掉父级 Panel 后 activeInHierarchy 恒为 false，
    -- 它把 PanelNotice 点亮也不可见。Panel 下只有 PanelNotice 一个子节点，不会误伤聊天入口
    local outer = self.Transform.parent
    if outer then
        outer.gameObject:SetActiveEx(isActive)
    end
    if isActive then
        self:Open()
        self:_StartTextScroll()
    else
        self:Close()
        for i = 1, #PENDING_EVENTS do
            XUIEventBind.AddEventListener(PENDING_EVENTS[i], self.OnNotify, self)
        end
    end
end

-- TextSource.None 时无文案可刷（OnStart 已记日志）
function XUiMainPendingNotice:_SetText(text)
    if self._TextSource == TextSource.ButtonTxtGroup then
        self.BtnNotice:SetTxtByObjName(NOTICE_TEXT_NAME, text, true)
    elseif self._TextSource == TextSource.PanelDirect then
        self.PanelTxtNoticeContent.text = text
    end
end

---文案超出裁剪框时返回滚动距离（= 文案渲染宽度）；未绑定、框宽为 0 或不超框返 0（即不需要滚）
---@return number
function XUiMainPendingNotice:_GetOverflowTextWidth()
    if not self._ScrollText then
        return 0
    end
    -- 裁剪框没排上（宽度 0）时滚动没有意义，直接当作不需要滚（同 XUiTaikoMasterFlowText 的口径）
    local frameWidth = self._ScrollMaskRect.rect.width
    if frameWidth <= 0 then
        return 0
    end
    local textWidth = XUiHelper.CalcTextWidth(self._ScrollText)
    if textWidth <= frameWidth then
        return 0
    end
    return textWidth
end

---超框才滚：短文案保持 prefab 原有排版，长文案横移一个文案宽度（最后一个字出框）后从头重来
function XUiMainPendingNotice:_StartTextScroll()
    if self._IsTextScrolling then
        return
    end
    if self._ScrollTextWidth == nil then
        self._ScrollTextWidth = self:_GetOverflowTextWidth()
    end
    if self._ScrollTextWidth <= 0 then
        return
    end
    self._IsTextScrolling = true
    -- 单行才谈得上横向滚动：滚起来先改 Overflow，停滚时按绑定期缓存的原始模式还原
    self._ScrollText.horizontalOverflow = HorizontalWrapMode.Overflow
    local duration = self._ScrollTextWidth / NOTICE_TEXT_SCROLL_SPEED
    -- 只传浮点（anchoredPosition.x）：常驻补间不建 Vector3
    self._TextScrollTween = self._ScrollTextRect
            :DOAnchorPosX(self._ScrollTextBaseX - self._ScrollTextWidth, duration, false)
            :SetEase(CsTween.Ease.Linear)
            :SetLoops(-1, CsTween.LoopType.Restart)
            :SetDelay(TEXT_SCROLL_PAUSE_INTERVAL)
end

function XUiMainPendingNotice:_StopTextScroll()
    local isScrolling = self._IsTextScrolling
    self._IsTextScrolling = false
    if self._TextScrollTween then
        self._TextScrollTween:Kill()
        self._TextScrollTween = nil
    end
    local rect = self._ScrollTextRect
    if not rect then
        return
    end
    -- 位置无条件复位（补间被外部打断也不会漂），排版模式只在真的改过时还原
    rect:SetAnchoredPositionX(self._ScrollTextBaseX)
    if isScrolling then
        self._ScrollText.horizontalOverflow = self._ScrollTextDefaultOverflow
    end
end

function XUiMainPendingNotice:OnBtnNoticeClick()
    local pendingType, noticeType = self:GetPendingType()
    if pendingType == PendingType.Mail then
        XLuaUiManager.Open("UiMail")
    elseif pendingType == PendingType.Notice then
        local playerId = XPlayer.Id
        XDataCenter.NoticeManager.OpenGameNotice(noticeType, nil, function()
            if not XLoginManager.IsLogin() or XPlayer.Id ~= playerId then
                return
            end
            XDataCenter.NoticeManager.MarkAllInGameNoticeRead()
            XDataCenter.NoticeManager.TryFirstSyncGameNoticeRead()
        end)
    end
end

return XUiMainPendingNotice
