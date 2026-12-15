-- 登录界面动态漫播放策略（判断类）：只决定"播不播开场动画/为何"，不负责实际播放。
-- 职责：版本内首次登录判定、跳过状态读写、播放模式决策（含原因，供 GM 排查）。
-- 设计：GetVersionKey（委托公用 XVersionUtil.GetVersionPrefix）/ DecidePlayMode 为纯函数，便于单元测试；
-- 状态读写通过注入的 saveAccessor（默认 XSaveTool）完成，便于 mock。
-- 旧流程融入：UseLegacy 置 true 时完全复现旧版登录动画行为
-- （总是开场+循环、无跳过勾选框、无提审屏蔽、无交互门控），便于随时切回旧逻辑。
---@class XLoginAnimationPlayPolicy
local XLoginAnimationPlayPolicy = XClass(nil, "XLoginAnimationPlayPolicy")

local XVersionUtil = require("XCommon/XVersionUtil")
local XRuleChain = require("XUi/XUiLogin/XRuleChain")

-- 运行期调试状态（进程级，仅由 GM 调试改动）。用模块内表 + 访问函数，
-- 不挂到 XClass 类表上（XClass 禁止重复赋值类字段）。
local DebugState = {
    useLegacy = false, -- true = 走旧逻辑（见文件头说明）
    logReason = false, -- true = 每次 DecidePlayMode 决策都用 XLog 打印原因，排查"为什么没播完整开场动画"
    lastPlayMode = nil, -- 最近一次判定的播放模式 / 原因 / 入参（供 GM 实时查看）
    lastReason = nil,
    lastContext = nil,
}

function XLoginAnimationPlayPolicy.SetUseLegacy(value)
    DebugState.useLegacy = value and true or false
end

function XLoginAnimationPlayPolicy.IsUseLegacy()
    return DebugState.useLegacy
end

function XLoginAnimationPlayPolicy.SetLogReason(value)
    DebugState.logReason = value and true or false
end

function XLoginAnimationPlayPolicy.IsLogReason()
    return DebugState.logReason
end

-- 播放模式
XLoginAnimationPlayPolicy.PlayMode = {
    Full = 1, -- 开场动画 + 循环动画
    LoopOnly = 2, -- 仅循环动画
}

-- 本地存储 key（设备级，登录前阶段无玩家 Id）。固定三个，不随版本累积：
-- 一个存最近记录的版本标识，一个存当前版本是否勾选跳过，一个存用户是否主动表达过"要播放视频"。
local SAVE_KEY_VERSION = "LoginDynAnim_Version" -- 最近一次记录的版本标识（如 "4.5"）
local SAVE_KEY_SKIP = "LoginDynAnim_Skip" -- 当前版本是否勾选跳过
local SAVE_KEY_USER_OPTED_PLAY = "LoginDynAnim_UserOptedPlay" -- 用户是否主动表达过"要播放视频"（取消跳过勾选）；版本首次登录时重置

-- 播放原因标识：标记本次为何按某模式播放，供 GM 实时排查"为什么没播完整开场动画"。
XLoginAnimationPlayPolicy.Reason = {
    ForceSkipStartAnim = "ForceSkipStartAnim", -- 远端配置强制跳过开场动画：仅循环（优先级最高）
    UseLegacy = "UseLegacy", -- 旧流程：总是完整播放
    HideFunc = "HideFunc", -- 提审服屏蔽开场动画：仅循环
    FirstLogin = "FirstLogin", -- 版本内首次登录：强制完整播放
    Skip = "Skip", -- 已勾选跳过：仅循环
    Default = "Default", -- 未命中任何规则：默认完整播放
}

-- 播放模式判定链（按优先级从高到低用链式 Add 组合，Resolve 时第一条命中者决定结果）。
-- 调整优先级：改变下面 Add 的顺序即可；新增判定：在合适位置插入一条 Add(原因, check)，无需改 DecidePlayMode。
-- Default 为兜底，保证总有结果。
local PlayMode = XLoginAnimationPlayPolicy.PlayMode
local Reason = XLoginAnimationPlayPolicy.Reason
local DECIDE_CHAIN = XRuleChain.New()
    :Add(Reason.ForceSkipStartAnim, function(context)
        return context.forceSkipStartAnim and PlayMode.LoopOnly or nil
    end)
    :Add(Reason.UseLegacy, function(context)
        return context.useLegacy and PlayMode.Full or nil
    end)
    :Add(Reason.HideFunc, function(context)
        return context.isHideFunction and PlayMode.LoopOnly or nil
    end)
    :Add(Reason.FirstLogin, function(context)
        return context.isFirstLogin and PlayMode.Full or nil
    end)
    :Add(Reason.Skip, function(context)
        return context.isSkip and PlayMode.LoopOnly or nil
    end)
    :Default(Reason.Default, PlayMode.Full)

-- ========================================================================
-- 纯函数（可单测）
-- ========================================================================

-- 登录用版本标识：取版本号前两段（patch 号变化不重置），例如 "4.5.12" -> "4.5"。
-- 实际解析逻辑见公用代码 XVersionUtil.GetVersionPrefix，此处只固化"前两段"这一登录侧约定。
---@param versionString string DocumentVersion，格式 major.minor.patch
---@return string
function XLoginAnimationPlayPolicy.GetVersionKey(versionString)
    return XVersionUtil.GetVersionPrefix(versionString, 2)
end

-- 决定播放模式。按判定链顺序求值，第一条命中的规则决定结果，并返回其原因标识。
-- 优先级：旧流程 > 提审屏蔽 > 版本内首次登录 > 跳过勾选 > 默认。
---@param context { isFirstLogin: boolean, isSkip: boolean, isHideFunction: boolean, useLegacy: boolean }
---@return number XLoginAnimationPlayPolicy.PlayMode, string reason
function XLoginAnimationPlayPolicy.DecidePlayMode(context)
    return DECIDE_CHAIN:Resolve(context or table.empty)
end

-- ========================================================================
-- 实例：状态读写
-- ========================================================================

---@param saveAccessor table 需提供 GetData(key) / SaveData(key,value)，默认 XSaveTool
function XLoginAnimationPlayPolicy:Ctor(saveAccessor)
    self._Save = saveAccessor or XSaveTool
end

-- 该版本是否为本设备首次登录（记录的版本标识与当前不一致即视为首次）
---@param versionKey string
---@return boolean
function XLoginAnimationPlayPolicy:IsFirstLoginThisVersion(versionKey)
    return self._Save.GetData(SAVE_KEY_VERSION) ~= versionKey
end

-- 记录当前版本标识为"已登录"
---@param versionKey string
function XLoginAnimationPlayPolicy:MarkLoginedThisVersion(versionKey)
    self._Save.SaveData(SAVE_KEY_VERSION, versionKey)
end

---@return boolean
function XLoginAnimationPlayPolicy:GetIsSkip()
    return self._Save.GetData(SAVE_KEY_SKIP) == true
end

---@param isSkip boolean
function XLoginAnimationPlayPolicy:SetIsSkip(isSkip)
    self._Save.SaveData(SAVE_KEY_SKIP, isSkip and true or false)
end

-- 用户是否主动表达过"要播放视频"（即手动取消过跳过勾选）。
-- 为 true 时抑制"播完第一遍自动勾选跳过"；版本内首次登录时重置为 false，使新版本自动勾选重新生效。
---@return boolean
function XLoginAnimationPlayPolicy:GetUserOptedPlayVideo()
    return self._Save.GetData(SAVE_KEY_USER_OPTED_PLAY) == true
end

---@param value boolean
function XLoginAnimationPlayPolicy:SetUserOptedPlayVideo(value)
    self._Save.SaveData(SAVE_KEY_USER_OPTED_PLAY, value and true or false)
end

-- ========================================================================
-- 对外主入口
-- ========================================================================

-- 播放前调用：计算本次播放模式，并处理"版本内首次登录自动勾选跳过 + 写首次标记"。
-- 注意：首次登录本次仍完整播放（优先级），但会把跳过勾选框默认勾上，供下次登录生效。
---@param versionString  string  CS.XRemoteConfig.DocumentVersion
---@param isHideFunction boolean XUiManager.IsHideFunc（提审屏蔽）
---@return number playMode, boolean isFirstLogin, string reason
function XLoginAnimationPlayPolicy:Resolve(versionString, isHideFunction)
    local useLegacy = DebugState.useLegacy
    local versionKey = XLoginAnimationPlayPolicy.GetVersionKey(versionString)
    -- 旧逻辑下不读写首次标记，保持旧行为
    local isFirst = (not useLegacy) and self:IsFirstLoginThisVersion(versionKey) or false

    -- 远端配置：非 0 时强制跳过开场动画（优先级最高），未配置/0 则不干预。
    local forceSkipStartAnim = CS.XRemoteConfig.UiLoginForceSkipSpineStartAnim ~= 0

    local context = {
        forceSkipStartAnim = forceSkipStartAnim,
        isFirstLogin = isFirst,
        isSkip = self:GetIsSkip(),
        isHideFunction = isHideFunction,
        useLegacy = useLegacy,
    }
    local mode, reason = XLoginAnimationPlayPolicy.DecidePlayMode(context)

    -- 仅 Debug 包记录判定诊断，供 GM 实时查看（进程级，无需登录界面实例）；Release 不写、零开销
    if XMain.IsDebug then
        DebugState.lastPlayMode = mode
        DebugState.lastReason = reason
        DebugState.lastContext = context
        if DebugState.logReason then
            XLog.Debug(XLoginAnimationPlayPolicy.DescribeLastDecision())
        end
    end

    if not useLegacy and isFirst then
        -- 版本内首次登录：标记本版本已登录；重置用户意愿，使新版本"播完第一遍自动勾选跳过"重新生效。
        -- 自动勾选本身的执行挪到 Controller 播完第一遍时机（_OnEnterLoop），此处不再提前勾选。
        self:MarkLoginedThisVersion(versionKey)
        self:SetUserOptedPlayVideo(false)
    end

    return mode, isFirst, reason
end

-- 把最近一次的播放判定格式化为可读文本（原因 + 最终播放模式 + 关键 context），供 GM 实时排查。
---@return string
function XLoginAnimationPlayPolicy.DescribeLastDecision()
    if DebugState.lastReason == nil then
        return "[登录动态漫] 尚未发生播放判定"
    end
    local modeName = (DebugState.lastPlayMode == XLoginAnimationPlayPolicy.PlayMode.Full) and "Full(开场+循环)"
        or "LoopOnly(仅循环)"
    local context = DebugState.lastContext or table.empty
    return string.format(
        "[登录动态漫] 原因=%s 播放模式=%s | forceSkipStartAnim=%s useLegacy=%s isHideFunction=%s isFirstLogin=%s isSkip=%s",
        tostring(DebugState.lastReason),
        modeName,
        tostring(context.forceSkipStartAnim),
        tostring(context.useLegacy),
        tostring(context.isHideFunction),
        tostring(context.isFirstLogin),
        tostring(context.isSkip)
    )
end

-- 测试用：清除本设备记录（版本标识 + 跳过状态），使下次登录重新视为版本内首次
---@param versionString string CS.XRemoteConfig.DocumentVersion
function XLoginAnimationPlayPolicy:ResetLocalForTest(versionString)
    self._Save.SaveData(SAVE_KEY_VERSION, "")
    self._Save.SaveData(SAVE_KEY_SKIP, false)
    self._Save.SaveData(SAVE_KEY_USER_OPTED_PLAY, false)
end

return XLoginAnimationPlayPolicy
