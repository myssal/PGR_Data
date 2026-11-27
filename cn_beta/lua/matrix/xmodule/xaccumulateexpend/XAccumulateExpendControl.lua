---@class XAccumulateExpendControl : XControl
---@field private _Model XAccumulateExpendModel
---累销 Control：旧面板 UiAccumulateDraw 的查询入口。
---数据与缓存统一由 XAccumulateExpendAgency 持有，本层只做委托，不重复实现。
local XAccumulateExpendControl = XClass(XControl, "XAccumulateExpendControl")

function XAccumulateExpendControl:OnInit()
    -- 缓存由 Agency 持有
end

function XAccumulateExpendControl:AddAgencyEvent()
end

function XAccumulateExpendControl:RemoveAgencyEvent()
end

function XAccumulateExpendControl:OnRelease()
end

--region 奖励与进度（委托 Agency）

---@param isForceRefresh boolean|nil
---@return XAccumulateExpendReward[]
function XAccumulateExpendControl:GetRewardList(isForceRefresh)
    return self:GetAgency():GetRewardList(isForceRefresh)
end

function XAccumulateExpendControl:GetRewardCount()
    return self:GetAgency():GetRewardCount()
end

function XAccumulateExpendControl:GetCurrentRewardIndex()
    return self:GetAgency():GetCurrentRewardIndex()
end

---进度数值（Grid 用于计算进度条）
function XAccumulateExpendControl:GetCurrentRewardCount()
    return self:GetAgency():GetCurrentRewardCount()
end

---进度文本（达上限时显示上限文案）
function XAccumulateExpendControl:GetCurrentRewardCountText()
    return self:GetAgency():GetProgressText()
end

function XAccumulateExpendControl:GetNextSpecialReward(index)
    return self:GetAgency():GetNextSpecialReward(index)
end

function XAccumulateExpendControl:GetAtLastSpecialRewardIndex()
    return self:GetAgency():GetAtLastSpecialRewardIndex()
end

function XAccumulateExpendControl:GetItemId()
    return self:GetAgency():GetItemId()
end

function XAccumulateExpendControl:GetItemIcon()
    return self:GetAgency():GetItemIcon()
end

function XAccumulateExpendControl:CheckAllFinish()
    return self:GetAgency():CheckAllFinish()
end

function XAccumulateExpendControl:ReceiveAllReward()
    return self:GetAgency():ReceiveAllReward()
end

function XAccumulateExpendControl:GetRulerList()
    return self:GetAgency():GetRulerList()
end

--endregion

--region 时间（委托 Agency）

function XAccumulateExpendControl:GetEndTime()
    return self:GetAgency():GetEndTime()
end

function XAccumulateExpendControl:GetStartTime()
    return self:GetAgency():GetStartTime()
end

function XAccumulateExpendControl:GetEndTimeStr()
    return self:GetAgency():GetTimeStr()
end

--endregion

---自动关闭（活动结束）回调
function XAccumulateExpendControl:AutoCloseHandler(isClose)
    if isClose then
        XUiManager.TipText("CommonActivityEnd")
        XLuaUiManager.RunMain()
    end
end

return XAccumulateExpendControl
