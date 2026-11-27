local XUiActivityComponentBase = require("XUi/XUiActivityCenter/Comp/XUiActivityComponentBase")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
-- XUiObjectUtil 为全局工具（XCommon 层）：本地 XMain 启动清单已 require；此处显式 require 保证独立加载（不依赖清单变更）
require("XCommon/XUiObjectUtil")

local CSTextManagerGetText = CS.XTextManager.GetText
local CSLayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

local TimeType = XActivityCenterEnum.TimeType

-- 分类/时间标签「未设置」哨兵：Ctor 赋值，区分"还没设过"与"设过 nil/空串"（后者文本相等可直接早退）
local UNSET_CATEGORY_TEXT = {}
local UNSET_TIME_TAG = {}

---@class XUiActivityTagComponent : XUiActivityComponentBase
local XUiActivityTagComponent = XClass(XUiActivityComponentBase, "XUiActivityTagComponent")

function XUiActivityTagComponent:Ctor()
    self._CurActivityId = nil
    self:SetUpdateInterval(1)
    -- 容器：活动子 Prefab 根/ GroupTag 的 UiObject 已注册 ComActivityTagCategory/Time（由 XUiTool/UiObjectRepair 批量补齐），
    -- 优先走反射；未跟进的旧 prefab 回落宿主根 Find——本组件跨资产复用，属兼容态
    self.ComActivityTagCategory = XUiObjectUtil.GetOrFindTransform(self, "ComActivityTagCategory")
    self.ComActivityTagTime = XUiObjectUtil.GetOrFindTransform(self, "ComActivityTagTime")
    -- 文本：各自 UiObject 的 TxtCategory 条目优先（prefab 已批量注册），未配条目的嵌套实例回落取该节点下唯一的 Text
    self.TxtTagCategory = self:_GetTagText(self.ComActivityTagCategory)
    self.TxtTagTime = self:_GetTagText(self.ComActivityTagTime)
    -- 两个图标位：ComActivityTagCategory/ComActivityTagTime 下的图标节点（RawImage——B路线，美术侧 prefab 组件为 RawImage；
    -- 节点名 IconCategory，部分子 Prefab 嵌套实例删除了时间块图标位=合法空态）
    -- 绑定走 XUiObjectUtil.GetOrFindRawImage 双源（通用工具，XMain 清单全局加载，内置 typeof）：
    -- 宿主 UiObject 条目优先（现例 AccumulateDraw：IconCategory/IconTime），未注册的旧 prefab 回落 Find
    -- 贴图走 SetRawImage（texture），表 TypeIcon 配 Assets/Product/Texture/Image/ 目录路径
    -- 分类图标读主表 TitleIcon（主表 string 全路径）；时间图标按活动 TimeType 自动
    self.ImgCategoryIcon = XUiObjectUtil.GetOrFindRawImage(self, "IconCategory", self.ComActivityTagCategory)
    self.ImgTimeIcon = XUiObjectUtil.GetOrFindRawImage(self, "IconTime", self.ComActivityTagTime, "IconCategory")
    -- 分类/时间文案早退缓存：「未设置」哨兵与"设过 nil/空串"区分开，首次 SetCategory/SetTimeTag 必须真刷一次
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
    -- 数据事件驱动 Refresh 与 OnUpdate 都会走到这里，分类文案（cfg.Title）在活动存活期内基本不变：
    -- 同 SetTimeTag 的早退口径——文本未变就不重付 LayoutRebuilder 走查；文本相等即 hasText 相等，无需另比显隐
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
    if timeType == TimeType.TimeLimit or timeType == TimeType.Novice or timeType == TimeType.Festival then
        self:_RefreshTimeLimitTag(activityId, cfg)
    elseif timeType == TimeType.Period then
        self:_RefreshPeriodTag(activityId, cfg)
    elseif timeType == TimeType.Permanent then
        self:_RefreshPermanentTag(activityId, cfg)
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

function XUiActivityTagComponent:_RefreshPermanentTag(activityId, cfg)
    if XTool.IsNumberValid(cfg.TemporaryShowTime)
        and XFunctionManager.CheckInTimeByTimeId(cfg.TemporaryShowTime, true) then
        local timeId = XMVCA.XActivityCenter:ExGetLimitedTimeTimeId(activityId)
        if XTool.IsNumberValid(timeId) then
            local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
            if not XTimeUtil.IsExpired(leftTime) then
                self:SetTimeTag(self:_FormatLeftTime(leftTime))
                return
            end
        end
    end

    self:SetTimeTag(CSTextManagerGetText("ActivityPermanent"))
end

function XUiActivityTagComponent:_FormatLeftTime(leftTime)
    return XTimeUtil.FormatDuration(leftTime, XTimeUtil.DurationStyle.DayHour)
end

---分类标签图标：直接读主表 TitleIcon（图标资源全路径），空则不显示该图标位
---旧链路（主表 TimeTag(int 样式id) → 查 ActivityCenterTag.TypeIcon）已废弃：Tag 表 Icon 列已删除，
---TitleIcon 现为 string 路径，配了即 SetRawImage 直读
---Title 留空时分类块整块隐藏，图标随块不可见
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

    -- 宿主（子 Prefab 标题区）隐藏时早退，避免每秒重算不可见标签文本（README 已知问题③）；
    -- 重新显示时 Center._RefreshCurrent 会调 Refresh 补刷，不依赖跳过期间的累计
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
