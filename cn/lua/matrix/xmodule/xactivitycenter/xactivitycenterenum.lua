---@class XActivityCenterEnum
---活动中心共用枚举（Agency/Control 与 XUi 组件统一引用，勿在业务文件内重复定义）
local XActivityCenterEnum = {}

-- 主表 TimeType（活动时间类型）
XActivityCenterEnum.TimeType = {
    TimeLimit = 1,  -- 限时
    Period    = 2,  -- 周期
    Permanent = 3,  -- 常驻
    Novice    = 4,  -- 新手
    Festival  = 5,  -- 庆典
}

-- 左侧页签；数值同时是红点树节点 key 的后缀（tab.<TabType>）
XActivityCenterEnum.TabType = {
    TimeLimit = 1,  -- 推荐页签（原限时）
    Period    = 2,  -- 循环页签（原周期）
    Permanent = 3,  -- 常驻页签
    Festival  = 4,  -- 庆典页签（无庆典活动时页签自动隐藏）
}

-- 页签显示顺序（庆典/推荐/循环/常驻）：UI 按钮、红点树建树、首个非空页签查找共用
XActivityCenterEnum.TabTypeList = {
    XActivityCenterEnum.TabType.Festival,
    XActivityCenterEnum.TabType.TimeLimit,
    XActivityCenterEnum.TabType.Period,
    XActivityCenterEnum.TabType.Permanent,
}

-- 主表 CompleteShowType（完成后显示类型）
XActivityCenterEnum.CompleteShowType = {
    KeepAtEnd = 1,  -- 完成条件达成后置底，仍可进入游玩
    Hide      = 2,  -- 完成条件达成后隐藏入口
}

-- 主表 RedPointLogic 列：除下列特殊逻辑名外，其余值一律按 XRedPointConditions 条件名直判
XActivityCenterEnum.RedPointLogic = {
    None        = "None",        -- 无配置红点
    EndingSoon  = "EndingSoon",  -- 即将结束（阈值读 ActivityCenterConfig.EndingSoonDays，缺省走常量）
    NewActivity = "NewActivity", -- 新活动未读红点（checker 代码保留，当前未接线）
    TaskGroup   = "TaskGroup",   -- 任务组可领红点：SubTableKey 即 TaskTimeLimit.Id，组内任一任务可领即亮
}

-- 主表 LoadLayer 列：子 Prefab 内容层（原列名 IsPopup，2026-10-29 随取值纪律批次改名；取值见本枚举）
XActivityCenterEnum.ContentLayer = {
    Content      = 0,  -- 常规内容区 PanelFullContent（锚点注册名 PanelLoadPrefab1）
    Popup        = 1,  -- 弹窗全屏层 PanelFullContent2/PanelEmbedded（锚点注册名 PanelLoadPrefab）
    FullContent3 = 2,  -- 第三层 PanelFullContent3 根直挂（庆典整页；当前由 Entry/FestivalBase 代码 override，不靠配表列）
    RightContent = 3,  -- 右栏槽位 PanelRightContent/PanelComContent/PanelLoadPrefab（预留；当前无配表行使用）
}

return XActivityCenterEnum
