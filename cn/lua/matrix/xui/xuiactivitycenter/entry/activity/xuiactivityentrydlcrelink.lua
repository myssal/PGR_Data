local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local ShopTaskType = XEnumConst.DlcRelink.ShopTaskType

---@class XUiActivityEntryDlcRelink : XUiActivityEntryBase
local XUiActivityEntryDlcRelink = XClass(XUiActivityEntryBase, "XUiActivityEntryDlcRelink")

function XUiActivityEntryDlcRelink:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryDlcRelink:OnInitFuncBtn()
    self:GetCommonComp("FuncBtnTask"):RegisterClick(self, self._OnTaskClick)
    self:GetCommonComp("FuncBtnShop"):RegisterClick(self, self._OnShopClick)
end

function XUiActivityEntryDlcRelink:OnShowContent()
    self:OnInitContent()
    self:OnInitFuncBtn()
    self:OnRefreshExtra()
end

function XUiActivityEntryDlcRelink:OnGetLuaEvents()
    return {
        XEventId.EVENT_TASK_SYNC,
        XEventId.EVENT_FINISH_TASK,
        XEventId.EVENT_FINISH_MULTI,
    }
end

function XUiActivityEntryDlcRelink:OnNotify()
    self:OnRefreshExtra()
end

function XUiActivityEntryDlcRelink:OnRefreshExtra()
    if not self:IsValid() then
        return
    end

    local agency = XMVCA.XDlcRelink
    local isOpen = agency:GetIsOpen(true)
    local done, total, hasTask = agency:GetActivityCenterTaskProgress()

    -- 任务入口。
    local task = self:GetCommonComp("FuncBtnTask")
    task:SetDefaultNameKey("ActivityCenterNormalMissions")
    task:Show(isOpen and hasTask)

    if isOpen and hasTask then
        task:SetState(CS.UiButtonState.Normal)
        task:SetTextActive(task.TxtType.Name, true)
        task:SetTextActive(task.TxtType.TaskNum, true)
        task:ShowPermanentState(nil, done, total, agency:CheckAllTaskRedPoint())
    end

    -- 商店入口。
    local showShop = isOpen and agency:HasActivityCenterShop()
    local shop = self:GetCommonComp("FuncBtnShop")
    shop:SetDefaultShopNameKey("ActivityCenterNormalShop")
    shop:Show(showShop)

    if showShop then
        shop:SetState(CS.UiButtonState.Normal)
        shop:SetBubbleClickFunc(nil)
        shop:ShowPermanentState(false, nil)
    end
end

function XUiActivityEntryDlcRelink:_OnTaskClick()
    if not XMVCA.XDlcRelink:GetIsOpen() then
        return
    end

    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.DlcRelink) then
        return
    end
    XLuaUiManager.Open("UiDlcRelinkLvReward", ShopTaskType.Task)
end

function XUiActivityEntryDlcRelink:_OnShopClick()
    if not XMVCA.XDlcRelink:GetIsOpen() then
        return
    end

    if not XMVCA.XSubPackage:CheckSubpackage(XFunctionManager.FunctionName.DlcRelink) then
        return
    end
    XLuaUiManager.Open("UiDlcRelinkLvReward", ShopTaskType.Shop)
end

return XUiActivityEntryDlcRelink