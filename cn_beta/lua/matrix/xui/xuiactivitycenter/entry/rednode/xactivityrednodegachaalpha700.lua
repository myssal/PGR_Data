local XActivityRedNodeBase = require("XUi/XUiActivityCenter/Entry/RedNode/XActivityRedNodeBase")
local Helper = require("XUi/XUiGachaAlpha700/XGachaAlpha700Helper")

-- 活动中心的冰白毛皮肤卡池红点，显示到前往按钮、列表和页签。
---@class XActivityRedNodeGachaAlpha700 : XActivityRedNodeBase
local XActivityRedNodeGachaAlpha700 = XClass(XActivityRedNodeBase, "XActivityRedNodeGachaAlpha700")

-- 票数变化和每日刷新时重算本活动红点，活动中心未打开也会更新。
function XActivityRedNodeGachaAlpha700:Ctor(config)
    local gacha = Helper.GetConfigByActivity(config)
    self._Events = { XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH }
    if gacha then self._Events[#self._Events + 1] = XEventId.EVENT_ITEM_COUNT_UPDATE_PREFIX .. gacha.ConsumeId end
    for _, event in ipairs(self._Events) do
        XEventManager.AddEventListener(event, self.OnDataChanged, self)
    end
end

function XActivityRedNodeGachaAlpha700:OnDataChanged()
    XMVCA.XActivityCenter:ForceRefreshActivity(self.ActivityId)
end

-- 活动节点被移除时注销监听，避免活动结束后仍响应票数更新。
function XActivityRedNodeGachaAlpha700:Release()
    for _, event in ipairs(self._Events or {}) do
        XEventManager.RemoveEventListener(event, self.OnDataChanged, self)
    end
    self._Events = nil
    self.Super.Release(self)
end

-- 聚合“票数足够抽卡”和“有未读剧情关”两部分业务红点。
function XActivityRedNodeGachaAlpha700:CheckEntryRedPoint()
    local config, gachaId = Helper.GetConfigByActivity(self.Config)
    if not config then return false end
    -- 历程奖励由抽卡回包自动发放，不制造手动领奖红点。
    return Helper.CheckDrawRedPoint(gachaId) or Helper.CheckStoryRedPoint(gachaId)
end

return XActivityRedNodeGachaAlpha700
