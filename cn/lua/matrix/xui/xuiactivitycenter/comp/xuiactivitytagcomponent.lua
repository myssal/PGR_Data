local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
-- XUiObjectUtil 为全局工具（XCommon 层）：本地 XMain 启动清单已 require；此处显式 require 保证独立加载（不依赖清单变更）
require("XCommon/XUiObjectUtil")

local CSTextManagerGetText = CS.XTextManager.GetText
local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

local TimeType = XActivityCenterEnum.TimeType

-- 时间块固定文案：按主表 TimeType 取，配了就不出倒计时（常驻/新手）
local FIXED_TIME_TAG_TEXT_KEY = {
    [TimeType.Permanent] = "ActivityPermanent",
    [TimeType.Novice] = "ActivityNovice",
}

-- 「未设置」哨兵：区分"还没设过"与"设过 nil/空串"，后者文本相等可直接早退
local UNSET_CATEGORY_TEXT = {}
local UNSET_TIME_TAG = {}

---@class XUiActivityTagComponent : XUiActivityComponentBase
local XUiActivityTagComponent = XClass(XUiActivityComponentBase, "XUiActivityTagComponent")

function XUiActivityTagComponent:Ctor()
    self._CurActivityId = nil
    self:SetUpdateInterval(1)
    -- 容器条目由 XUiTool/UiObjectRepair 批量补齐，未跟进的旧 prefab 回落宿主根 Find
    self.ComActivityTagCategory = XUiObjectUtil.GetOrFindTransform(self, "ComActivityTagCategory")
    self.ComActivityTagTime = XUiObjectUtil.GetOrFindTransform(self, "ComActivityTagTime")
    self.TxtTagCategory = self:_GetTagText(self.ComActivityTagCategory)
    self.TxtTagTime = self:_GetTagText(self.ComActivityTagTime)
    -- 图标节点约定名 IconCategory（RawImage），部分子 Prefab 删除了时间块图标位 = nil 合法空态；
    -- 贴图走 SetRawImage（Texture），路径须为 Image/ 目录散图（Atlas 会被 C# 拒绝）
    self.ImgCategoryIcon = XUiObjectUtil.GetOrFindRawImage(self, "IconCategory", self.ComActivityTagCategory)
    self.ImgTimeIcon = XUiObjectUtil.GetOrFindRawImage(self, "IconTime", self.ComActivityTagTime, "IconCategory")
    self._LastCategoryText = UNSET_CATEGORY_TEXT
    self._LastTimeTagText = UNSET_TIME_TAG
end

---嵌套实例取标签文本：优先 UiObject 条目，未配条目回落该节点下唯一的 Text
---（文本节点名不统一：共享 prefab 分类/时间都叫 TxtCategory，活动子 Prefab 时间节点叫 TxtTime）
function XUiActivityTagComponent:_GetTagText(trans)
    local txt = trans:GetComponent(typeof(CS.UiObject)):GetObject("TxtCategory", false)
    if txt then
        return txt
    end
    return trans:GetComponentInChildren(typeof(CS.UnityEngine.UI.Text), true)
end

function XUiActivityTagComponent:SetCategory(text)
    -- Refresh/OnUpdate 高频重入：文本未变即早退，省掉无谓的 LayoutRebuilder 走查
    if self._LastCategoryText ~= UNSET_CATEGORY_TEXT and self._LastCategoryText == text then
        return
    end
    self._LastCategoryText = text
    local hasText = text and text ~= ""
    self.ComActivityTagCategory.gameObject:SetActiveEx(hasText)
    self.TxtTagCategory.text = hasText and text or ""
    self:_RebuildLayout()
end

function XUiActivityTagComponent:SetTimeTag(text)
    -- OnUpdate 每秒重刷同一倒计时文本时跳过，避免无意义的 Layout 重算（文本变化才重建）
    if self._LastTimeTagText ~= UNSET_TIME_TAG and self._LastTimeTagText == text then
        return
    end
    self._LastTimeTagText = text
    local hasContent = text and text ~= ""
    self.ComActivityTagTime.gameObject:SetActiveEx(hasContent)
    self.TxtTagTime.text = text or ""
    self:_RebuildLayout()
end

---GroupTag 挂 HorizontalLayoutGroup 但子物体 pivot=(0.5,0.5) 与 HLG 期望不符，
---SetActive/文本变更后不主动强刷会出现"排一半"的错位；这里立即重算一次布局
function XUiActivityTagComponent:_RebuildLayout()
    local rt = self.Transform
    if rt then
        CSLayoutRebuilder.ForceRebuildLayoutImmediate(rt)
    end
end

---@param provider fun(activityId:number):number
function XUiActivityTagComponent:SetTimeProvider(provider)
    self._TimeProvider = provider
end

function XUiActivityTagComponent:Refresh(activityId)
    self._CurActivityId = activityId
    if not activityId then return end

    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(activityId)
    if not cfg then return end

    self:SetCategory(cfg.Title)
    self:_RefreshTimeTag(activityId, cfg)
    self:_RefreshCategoryIcon(cfg)
    self:_RefreshTimeIcon(cfg)
end

function XUiActivityTagComponent:_RefreshTimeTag(activityId, cfg)
    -- 主表 TimeType 决定的固定文案类型（常驻/新手）整块显示类型名，不出倒计时
    local fixedTextKey = FIXED_TIME_TAG_TEXT_KEY[cfg.TimeType]
    if fixedTextKey then
        self:SetTimeTag(CSTextManagerGetText(fixedTextKey))
        return
    end

    if self._TimeProvider then
        local leftTime = self._TimeProvider(activityId)
        if XTool.IsNumberValid(leftTime) and not XTimeUtil.IsExpired(leftTime) then
            self:SetTimeTag(self:_FormatLeftTime(leftTime))
        else
            self:SetTimeTag(nil)
        end
        return
    end

    local timeType = cfg.TimeType
    if timeType == TimeType.TimeLimit or timeType == TimeType.Festival then
        self:_RefreshTimeLimitTag(activityId, cfg)
    elseif timeType == TimeType.Period then
        self:_RefreshPeriodTag(activityId, cfg)
    else
        self:SetTimeTag(nil)
    end
end

function XUiActivityTagComponent:_RefreshTimeLimitTag(activityId, cfg)
    local timeId = XMVCA.XActivityCenter:ExGetLimitedTimeTimeId(activityId)
    if not XTool.IsNumberValid(timeId) then
        self:SetTimeTag(nil)
        return
    end

    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    if XTimeUtil.IsExpired(leftTime) then
        self:SetTimeTag(nil)
        return
    end

    self:SetTimeTag(self:_FormatLeftTime(leftTime))
end

function XUiActivityTagComponent:_RefreshPeriodTag(activityId, cfg)
    -- 周期活动的时间口径同样走 OpenTimeId：OpenCondition 是 Condition 行 id，拿去查时间恒为 0
    local timeId = XMVCA.XActivityCenter:GetOpenTimeIdByCfg(cfg)
    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    if XTimeUtil.IsExpired(leftTime) then
        self:SetTimeTag(nil)
        return
    end

    self:SetTimeTag(self:_FormatLeftTime(leftTime))
end

function XUiActivityTagComponent:_FormatLeftTime(leftTime)
    return XTimeUtil.FormatDuration(leftTime, XTimeUtil.DurationStyle.Countdown)
end

---分类标签图标：直读主表 TitleIcon（string 全路径），空则隐藏图标位
---@param cfg table 主表整行
function XUiActivityTagComponent:_RefreshCategoryIcon(cfg)
    if not self.ImgCategoryIcon then return end
    local icon = cfg.TitleIcon
    local hasIcon = not string.IsNilOrEmpty(icon)
    self.ImgCategoryIcon.gameObject:SetActiveEx(hasIcon)
    if hasIcon then
        self.ImgCategoryIcon:SetRawImage(icon)
    end
end

---时间标签图标：按活动自身 TimeType 自动取 TypeIcon（1时钟/2循环/3永久/4握手），无回退
---@param cfg table 主表整行
function XUiActivityTagComponent:_RefreshTimeIcon(cfg)
    if not self.ImgTimeIcon then return end
    local tagCfg = XMVCA.XActivityCenter:GetTagCfgById(cfg.TimeType)
    local icon = tagCfg and tagCfg.TypeIcon or nil
    local hasIcon = not string.IsNilOrEmpty(icon)
    self.ImgTimeIcon.gameObject:SetActiveEx(hasIcon)
    if hasIcon then
        self.ImgTimeIcon:SetRawImage(icon)
    end
end

function XUiActivityTagComponent:OnUpdate(dt)
    if not self._CurActivityId then return end

    -- 宿主（子 Prefab 标题区）隐藏时跳过每秒重算；重新显示由 Center._RefreshCurrent 调 Refresh 补刷
    if not self.GameObject.activeInHierarchy then return end

    local cfg = XMVCA.XActivityCenter:GetActivityCfgById(self._CurActivityId)
    if not cfg then return end

    self:_RefreshTimeTag(self._CurActivityId, cfg)
end

function XUiActivityTagComponent:OnDispose()
    self._TimeProvider = nil
    self._CurActivityId = nil
end

return XUiActivityTagComponent
