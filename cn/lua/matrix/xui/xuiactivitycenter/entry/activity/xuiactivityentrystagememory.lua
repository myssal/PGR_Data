local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local XUiActivityEntryStageMemory = XClass(XUiActivityEntryBase, "XUiActivityEntryStageMemory")

function XUiActivityEntryStageMemory:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryStageMemory:OnShowContent()
    -- 页面再次显示时恢复原有“前往”按钮的点击绑定
    self:OnInitContent()
    self:_SetRewardEvent(true)
    self:OnRefreshExtra()
end

function XUiActivityEntryStageMemory:OnRefreshExtra()
    local receivedCount, totalCount = XMVCA.XStageMemory:GetRewardProgress()

    -- 没有当前活动配置时隐藏进度区域
    self.PanelProgress.gameObject:SetActiveEx(totalCount > 0)

    self.TextNum1.text = tostring(receivedCount)
    self.TextNum2.text = "/" .. tostring(totalCount)
end

function XUiActivityEntryStageMemory:_SetRewardEvent(enable)
    local eventId = XEventId.EVENT_STAGE_MEMORY_UPDATE_REWARD

    -- 先移除，避免重复注册
    XEventManager.RemoveEventListener(eventId, self.OnRefreshExtra, self)

    if enable then
        XEventManager.AddEventListener(eventId, self.OnRefreshExtra, self)
    end
end

function XUiActivityEntryStageMemory:OnHideContent()
    self:_SetRewardEvent(false)
    XUiActivityEntryBase.OnHideContent(self)
end

function XUiActivityEntryStageMemory:OnDisposeExtra()
    self:_SetRewardEvent(false)
end

return XUiActivityEntryStageMemory