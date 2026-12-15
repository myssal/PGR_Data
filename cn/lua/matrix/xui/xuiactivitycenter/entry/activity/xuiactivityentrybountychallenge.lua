local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

-- 共享功能按钮在红点树里的子节点 Key（见 XActivityRedNodeBountyChallenge:OnInitChildren）
local FUNC_BTN_TASK_KEY = "FuncBtnTask"
local FUNC_BTN_GOTO_KEY = "GotoBtn"
-- 本 Entry 接管的共享按钮（注册/注销对称遍历）
local RED_POINT_BTN_KEYS = { FUNC_BTN_TASK_KEY, FUNC_BTN_GOTO_KEY }

---@class XUiActivityEntryBountyChallenge : XUiActivityEntryBase
local XUiActivityEntryBountyChallenge = XClass(XUiActivityEntryBase, "XUiActivityEntryBountyChallenge")

function XUiActivityEntryBountyChallenge:_InitComponents()
    -- GroupTag 由子 Prefab 根 UiObject 反射（ActivityBountyChallenge.prefab 已注册标题区 6 条）
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

function XUiActivityEntryBountyChallenge:OnRefreshExtra()
    self:_RefreshTaskBtn()
    self:_RegisterRedPointGOs()
    XMVCA.XActivityCenter:ForceRefreshActivity(self.Config.Id)
end

--region 任务按钮

function XUiActivityEntryBountyChallenge:OnInitFuncBtn()
    self:GetCommonComp(FUNC_BTN_TASK_KEY):RegisterClick(self, self._OnTaskClick)
end

---任务按钮常驻：点击进玩法主界面领奖，蓝点=有可领任务（隐藏难度的任务组不参与，与玩法入口同口径）
function XUiActivityEntryBountyChallenge:_RefreshTaskBtn()
    local taskComp = self:GetCommonComp(FUNC_BTN_TASK_KEY)
    taskComp:SetDefaultNameKey("ActivityCenterSeasonMissions")
    local isOpen = XMVCA.XBountyChallenge:ExCheckInTime()

    taskComp:Show(isOpen)
    if not isOpen then
        return
    end

    -- 进度只统计可见难度的任务（已完成=已达成或已领取），received 只算已领取，用于完成态判定
    local done, total, received = XMVCA.XBountyChallenge:GetVisibleTaskProgress()
    local reddot = XMVCA.XBountyChallenge:CheckTaskRedPoint()

    -- 完成态=可见任务奖励全部领取（还有已达成未领的不置灰），与卡池界面的任务按钮同表现
    if total > 0 and received >= total then
        taskComp:ShowCompletedState(nil, done, total, reddot)
        taskComp:SetState(CS.UiButtonState.Disable)
    else
        taskComp:ShowPermanentState(nil, done, total, reddot)
        taskComp:SetState(CS.UiButtonState.Normal)
    end
end

function XUiActivityEntryBountyChallenge:_OnTaskClick()
    XMVCA.XBountyChallenge:ExOnSkip()
end

--endregion

--region 共享按钮红点

function XUiActivityEntryBountyChallenge:_RegisterRedPointGOs()
    if self._RedPointRegistered then
        return
    end

    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    self._RedPointGOs = {}
    for i = 1, #RED_POINT_BTN_KEYS do
        local key = RED_POINT_BTN_KEYS[i]
        agency:ForceRefreshNode(id .. "." .. key)
        local reddotObj = self:GetCommonComp(key):GetBtn().ReddotObj
        self._RedPointGOs[key] = reddotObj
        agency:RegisterRedPointGO(id .. "." .. key, reddotObj)
    end

    self._RedPointRegistered = true
end

function XUiActivityEntryBountyChallenge:_UnregisterRedPointGOs()
    if not self._RedPointRegistered then
        return
    end

    local agency = XMVCA.XActivityCenter
    local id = self.Config.Id
    for key, reddotObj in pairs(self._RedPointGOs) do
        agency:UnregisterRedPointGO(id .. "." .. key, reddotObj)
    end

    self._RedPointGOs = nil
    self._RedPointRegistered = nil
end

--endregion

function XUiActivityEntryBountyChallenge:OnHideContent()
    self:_UnregisterRedPointGOs()
    XUiActivityEntryBase.OnHideContent(self)
end

function XUiActivityEntryBountyChallenge:OnDisposeExtra()
    self:_UnregisterRedPointGOs()
end

return XUiActivityEntryBountyChallenge
