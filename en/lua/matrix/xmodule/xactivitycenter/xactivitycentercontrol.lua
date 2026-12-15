---@class XActivityCenterControl : XControl
---@field private _Model XActivityCenterModel
local XActivityCenterControl = XClass(XControl, "XActivityCenterControl", true)
--部分类require
XClassPartialRequire("XModule/XActivityCenter/XActivityCenterConfigControl", "XActivityCenterControl")

-- TimeType/TabType 枚举统一在 XActivityCenterEnum（Agency/Control/XUi 组件共用同一份）
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")

-- 分区页签枚举：单一源在 XActivityCenterEnum，本文件不重复定义

-- "首个非空页签"的查找顺序（与 TabTypeList 页签显示顺序一致）
local FIRST_NON_EMPTY_TAB_ORDER = XActivityCenterEnum.TabTypeList

function XActivityCenterControl:OnInit()
    --初始化内部变量
    self:InitConfig()
    -- 成员变量一次性初始化
    self._TimeStrCache = {}  -- activityId → timeStr（缓存时间标签文本）
end

function XActivityCenterControl:AddAgencyEvent()
    --control在生命周期启动的时候需要对Agency及对外的Agency进行注册
end

function XActivityCenterControl:RemoveAgencyEvent()
end

function XActivityCenterControl:OnRelease()
    self._TimeStrCache = {}
end

----------public start----------

--region 时间标签

---获取活动剩余时间文本
---低内存：不每帧拼接字符串，只在时间标签变化时更新缓存
---@param activityId number
---@return string
function XActivityCenterControl:GetTimeLabelStr(activityId)
    local leftTime = self._Agency:ExGetActivityLeftTime(activityId)
    return XTimeUtil.GetEndingSoonText(leftTime)
end

---检查列表项是否应该显示"限时"倒计时标签（剩余 ≤ EndingSoonDays 天才显示，口径在 Agency）
---@param activityId number
---@return boolean
function XActivityCenterControl:ShouldShowLimitedTime(activityId)
    return self._Agency:ExCheckIsShowTimeLimitTag(activityId)
end

---获取活动"限时"标签的剩余时间文本
---使用 ExGetLimitedTimeTimeId 获取 TimeId（常驻活动用 TemporaryShowTime，限时活动无 TST 时用 OpenTimeId）
---@param activityId number
---@return string
function XActivityCenterControl:GetLimitedTimeLabelStr(activityId)
    local timeId = self._Agency:ExGetLimitedTimeTimeId(activityId)
    if not XTool.IsNumberValid(timeId) then
        return ""
    end
    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    return XTimeUtil.GetEndingSoonText(leftTime)
end

--endregion

--region 红点可视化

---获取活动红点是否应该显示（从 Agency 读取结果，Control 只做 UI 上下文转换）
---@param activityId number
---@return boolean
function XActivityCenterControl:IsRedPointShow(activityId)
    return self._Agency:ExCheckIsShowRedPoint(activityId)
end

--endregion

--region 完成态

---获取活动是否已完成（奖励全领完）
---@param activityId number
---@return boolean
function XActivityCenterControl:IsCompletedActivity(activityId)
    return self._Agency:ExCheckIsClear(activityId)
end

--endregion

--region 分区归类

---获取指定页签的活动列表
---@param tabType number 1=推荐(限时) 2=循环(周期) 3=常驻 4=庆典
---@return table activityConfig列表
function XActivityCenterControl:GetTabActivities(tabType)
    return self:GetAgency():ExGetTabActivities(tabType)
end

---检查指定页签是否有活动
---@param tabType number
---@return boolean
function XActivityCenterControl:IsTabHasActivities(tabType)
    local activities = self:GetAgency():ExGetTabActivities(tabType)
    return activities and #activities > 0
end

---获取当前激活的庆典行（TimeType=5，Sort 最小）
---@return table|nil
function XActivityCenterControl:GetActiveFestival()
    return self:GetAgency():ExGetActiveFestival()
end

---获取第一个有活动的页签类型（用于当前页签为空时自动切换）
---固定顺序 庆典→推荐→循环→常驻（"首个"语义需要确定顺序，由 TabTypeList 单点定义）
---@return number|nil tabType，全空返回 nil
function XActivityCenterControl:GetFirstNonEmptyTabType()
    for _, tabType in ipairs(FIRST_NON_EMPTY_TAB_ORDER) do
        if self:IsTabHasActivities(tabType) then
            return tabType
        end
    end
    return nil
end

---反查 activityId 所在页签（与列表显示一致）
---@param activityId number
---@return number|nil
function XActivityCenterControl:GetTabTypeByActivityId(activityId)
    return self:GetAgency():ExGetTabTypeByActivityId(activityId)
end

---页签进入优先级（ActivityCenterTab.EnterPriority，越大越优先）；行/列缺失视为 0，与空格读表默认值一致
---@param tabType number
---@return number
function XActivityCenterControl:GetTabEnterPriority(tabType)
    local cfg = self:GetAgency():GetTabCfgById(tabType)
    return cfg and cfg.EnterPriority or 0
end

--endregion

return XActivityCenterControl