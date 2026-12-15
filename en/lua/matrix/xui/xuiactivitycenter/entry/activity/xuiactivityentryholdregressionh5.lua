local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")
local XUiActivityRewardTips = require("XUi/XUiActivityCenter/Comp/XUiActivityRewardTips")

---@class XUiActivityEntryHoldRegressionH5 : XUiActivityEntryBase
local XUiActivityEntryHoldRegressionH5 = XClass(XUiActivityEntryBase, "XUiActivityEntryHoldRegressionH5")

function XUiActivityEntryHoldRegressionH5:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)

    local tipsRoot = self.PanelAcitvityTips or self.PanelMailTips
    if tipsRoot then
        self._ActivityTips = XUiActivityRewardTips.New(tipsRoot, self)
        self._ActivityTips:Refresh(CS.XTextManager.GetLuaText("ActivityRewardMailTip"))
        self._ActivityTips:PlayLeft()
    end

    self:OnRefreshExtra()
end

function XUiActivityEntryHoldRegressionH5:OnShowContent()
    self.TitleTag:Refresh(self.Config.Id)
    self:OnRefreshExtra()
end

---【前往】一次性蓝点只在玩家真正点进入时置已读。
---展开页签（OnShowContent）不经过 H5 跳转，不能在那里置已读，否则玩家只是看一眼页签蓝点就没了；
---跳转被拦（功能未开 / URL 打不开）时 SkipInterface 返回 false，此时保留蓝点，等玩家真正进去再灭。
function XUiActivityEntryHoldRegressionH5:_OnGotoClick()
    local skipId = self.Config and self.Config.SkipTo or 0
    if not XTool.IsNumberValid(skipId) then
        return
    end

    local skipResult = XFunctionManager.SkipInterface(skipId)
    if skipResult == false then
        return
    end

    XMVCA.XReCallActivity:MarkH5OnceRedPointRead()

    -- Mark 内部派发的 EVENT_RECALL_OPEN_STATUS_UPDATE 由红点树同步重算；这里再兜一次，
    -- 防该活动节点没绑 ReCallH5Once 条件的事件桥（未绑时读取的还是旧缓存）
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)

    local gotoBtn = self:GetCommonComp("GotoBtn")
    if gotoBtn then
        gotoBtn:Refresh(self.Config.Id)
    end
end

---一次性蓝点/H5 红点变化时，进入按钮的红点是组件自己 ShowReddot 的（不走红点树托管），
---活动中心没监听这条事件，不主动刷会一直亮着（服务端推送的 H5 红点变化也走这条）
function XUiActivityEntryHoldRegressionH5:OnGetLuaEvents()
    return { XEventId.EVENT_RECALL_OPEN_STATUS_UPDATE }
end

function XUiActivityEntryHoldRegressionH5:OnNotify()
    local gotoBtn = self:GetCommonComp("GotoBtn")
    if gotoBtn then
        gotoBtn:Refresh(self.Config.Id)
    end
end

function XUiActivityEntryHoldRegressionH5:OnRefreshExtra()
    self.TxtActivityName.gameObject:SetActiveEx(false)
    self.TxtActivityName.text = self.Config.Name or ""
    self.TxtActivityInfo.gameObject:SetActiveEx(true)
    self.TxtActivityInfo.text = self.Config.ShortDes or ""
    CS.UnityEngine.UI.LayoutRebuilder.ForceRebuildLayoutImmediate(self.PanelTitle)
end

return XUiActivityEntryHoldRegressionH5
