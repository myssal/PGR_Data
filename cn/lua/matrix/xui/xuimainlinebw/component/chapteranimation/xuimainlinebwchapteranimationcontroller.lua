local SpinePlayer = require("XUi/XUiMainLineBW/Component/ChapterAnimation/XUiMainLineBWSpinePlayer")
local TimelinePlayer = require("XUi/XUiMainLineBW/Component/ChapterAnimation/XUiMainLineBWTimelinePlayer")

local RuleType = { Progress = 1, Enter = 2, Idle = 3, Cross = 4, Settle = 5 }
local Direction = { Forward = 1, Backward = 2 }
local WanPerUnit = 10000
local PlayerByKind = { Spine = SpinePlayer, Timeline = TimelinePlayer }

---@class XMainLineBWChapterAnimationTarget
---@field Rule XTableBigWorldMainlineAnimationRule 首条规则，用于定位配置错误
---@field Transform UnityEngine.Transform
---@field Kind "Spine"|"Timeline"
---@field Rules XTableBigWorldMainlineAnimationRule[]
---@field ByType table<number, XTableBigWorldMainlineAnimationRule[]>
---@field Player XUiMainLineBWSpinePlayer|XUiMainLineBWTimelinePlayer
---@field Anchors { X: number, Progress: number }[]|nil
---@field PlayingOnce table|nil 仅标识当前插播，替换或停止时清除
---@field IdleName string|nil 实际播放的循环片

---@class XUiMainLineBWChapterAnimationController
---@field private _Targets XMainLineBWChapterAnimationTarget[]
---@field private _ClaimedComponents table<number, XMainLineBWChapterAnimationTarget>
---@field private _OutputOwners table<number, XMainLineBWChapterAnimationTarget>
---@field private _AudioPlayer any
---@field private _ChangeIdleSound fun(owner: table, soundKey: string|nil)
---@field private _GetCenterNode fun(): number 插播结束时读取实际视野中心节点
---@field private _ChapterId number
---@field private _HasProgress boolean 本章是否有按滚动位置取帧的目标
---@field private _LastProgressX number|nil 所有 Progress 目标共用的上一次取帧坐标
---@field private _NeedsSettle boolean
---@field private _CurrentNode number|nil 滚动跨界基线；nil 表示未定位，0 表示地图没有关卡节点
local XUiMainLineBWChapterAnimationController = XClass(nil, "XUiMainLineBWChapterAnimationController")

---@param chapterId number
---@param audioPlayer any
---@param changeIdleSound fun(owner: table, soundKey: string|nil)
---@param getCenterNode fun(): number
function XUiMainLineBWChapterAnimationController:Ctor(chapterId, audioPlayer, changeIdleSound, getCenterNode)
    self._ChapterId = chapterId
    self._AudioPlayer = audioPlayer
    self._ChangeIdleSound = changeIdleSound
    self._GetCenterNode = getCenterNode
    self._Targets = {}
    self._ClaimedComponents = {}
    self._OutputOwners = {}
    self._CurrentNode = nil
    self._HasProgress = false
    self._LastProgressX = nil
    self._NeedsSettle = false
end

---@param rule XTableBigWorldMainlineAnimationRule
---@param reason string
---@return boolean
function XUiMainLineBWChapterAnimationController:_Report(rule, reason)
    local message = string.format("[MainLineBW][章节动画] ChapterId=%s，RuleId=%s，TargetPath=%s：%s",
        self._ChapterId, rule.Id, rule.TargetPath or "", reason)
    XLog.Error(message)
    return false
end

---短路径在两个挂点下查找，只有单边命中才可省略前缀。
---@param path string
---@param roots table<string, UnityEngine.Transform>
---@return UnityEngine.Transform|nil, string
local function ResolveTarget(path, roots)
    if string.IsNilOrEmpty(path) then
        return nil, "TargetPath 为空"
    end
    local prefix, relative = string.match(path, "^([^/]+)/(.+)$")
    if PlayerByKind[prefix] then
        local root = roots[prefix]
        if not XTool.UObjIsNil(root) then
            local target = root:Find(relative)
            if not XTool.UObjIsNil(target) then
                return target, prefix
            end
        end
        return nil, "指定挂点下找不到 TargetPath"
    end
    local spine = not XTool.UObjIsNil(roots.Spine) and roots.Spine:Find(path)
    local timeline = not XTool.UObjIsNil(roots.Timeline) and roots.Timeline:Find(path)
    local hasSpine = spine and not XTool.UObjIsNil(spine)
    local hasTimeline = timeline and not XTool.UObjIsNil(timeline)
    if hasSpine and hasTimeline then
        return nil, "两个挂点都命中，请填写 Spine/ 或 Timeline/ 前缀"
    end
    if hasSpine then
        return spine, "Spine"
    end
    if hasTimeline then
        return timeline, "Timeline"
    end
    return nil, "两个挂点下都找不到 TargetPath"
end

---@param rule XTableBigWorldMainlineAnimationRule
---@param nodeCount number
---@return string|nil
local function GetRuleError(rule, nodeCount)
    local kind = rule.RuleType
    if kind == RuleType.Progress then
        if rule.BeginNodeIndex ~= 0 or rule.EndNodeIndex ~= 0 or rule.Direction ~= 0 then
            return "Progress 的区间和方向必须填 0"
        end
        if rule.NodeIndex < 0 or rule.NodeIndex > nodeCount or rule.ProgressWan < 0 or rule.ProgressWan > WanPerUnit
            or (rule.NodeIndex == 0 and rule.ProgressWan ~= 0) then
            return "Progress 的节点或进度越界"
        end
        if not string.IsNilOrEmpty(rule.AnimationName) or not string.IsNilOrEmpty(rule.SoundKey) then
            return "Progress 通过默认资源取帧，动画名和音效必须留空"
        end
        return
    end
    if kind ~= RuleType.Enter and kind ~= RuleType.Idle and kind ~= RuleType.Cross and kind ~= RuleType.Settle then
        return "RuleType 不在允许范围内"
    end
    if rule.NodeIndex ~= 0 or rule.ProgressWan ~= 0 then
        return "播片规则的 NodeIndex 和 ProgressWan 必须填 0"
    end
    if rule.BeginNodeIndex < 1 or rule.EndNodeIndex < rule.BeginNodeIndex or rule.EndNodeIndex > nodeCount then
        return "起止节点超出本章地图范围"
    end
    if kind == RuleType.Cross or kind == RuleType.Settle then
        if rule.EndNodeIndex ~= rule.BeginNodeIndex + 1 then
            return "跨界的起止节点必须相邻"
        end
        if rule.Direction ~= Direction.Forward and rule.Direction ~= Direction.Backward then
            return "跨界的 Direction 必须是 1 或 2"
        end
    elseif rule.Direction ~= 0 then
        return "Enter 和 Idle 的 Direction 必须填 0"
    end
    if string.IsNilOrEmpty(rule.AnimationName) then
        return "播片规则需要填写 AnimationName"
    end
end

---@param byType table<number, XTableBigWorldMainlineAnimationRule[]>
---@return boolean
local function IsRuleCombinationAllowed(byType)
    local count = 0
    for _ in pairs(byType) do
        count = count + 1
    end
    if count == 1 then
        return true
    end
    if count ~= 2 then
        return false
    end
    return (byType[RuleType.Cross] and (byType[RuleType.Enter] or byType[RuleType.Idle])) ~= nil
        or (byType[RuleType.Idle] and byType[RuleType.Settle]) ~= nil
end

---@param rules XTableBigWorldMainlineAnimationRule[]
---@param nodeCount number
---@return XTableBigWorldMainlineAnimationRule|nil badRule
local function GetInvalidInterval(rules, nodeCount)
    table.sort(rules, function(left, right) return left.BeginNodeIndex < right.BeginNodeIndex end)
    local nextBegin = 1
    for _, rule in ipairs(rules) do
        if rule.BeginNodeIndex ~= nextBegin then
            return rule
        end
        nextBegin = rule.EndNodeIndex + 1
    end
    if nextBegin ~= nodeCount + 1 then
        return rules[#rules]
    end
end

---@param rules XTableBigWorldMainlineAnimationRule[]
---@return XTableBigWorldMainlineAnimationRule|nil duplicate
local function SortBoundaries(rules)
    table.sort(rules, function(left, right)
        if left.BeginNodeIndex == right.BeginNodeIndex then
            return left.Direction < right.Direction
        end
        return left.BeginNodeIndex < right.BeginNodeIndex
    end)
    for index = 2, #rules do
        local previous, current = rules[index - 1], rules[index]
        if previous.BeginNodeIndex == current.BeginNodeIndex and previous.Direction == current.Direction then
            return current
        end
    end
end

---把节点映射到内容实际可滚动的坐标。端点重合且进度一致时合并。
---@param rules XTableBigWorldMainlineAnimationRule[]
---@param nodeOffsets number[]
---@param scrollEnd number
---@return { X: number, Progress: number }[]|nil anchors
---@return XTableBigWorldMainlineAnimationRule|nil badRule
local function BuildProgressAnchors(rules, nodeOffsets, scrollEnd)
    local anchors = { { X = 0, Progress = 0 } }
    if #rules == 1 and rules[1].NodeIndex == 0 then
        if scrollEnd > 0 then
            anchors[2] = { X = scrollEnd, Progress = 1 }
        end
        return anchors
    end
    table.sort(rules, function(left, right) return left.NodeIndex < right.NodeIndex end)
    local previousNode = 0
    for _, rule in ipairs(rules) do
        local node = rule.NodeIndex
        if node == 0 or node == previousNode then
            return nil, rule
        end
        local x = nodeOffsets[node]
        local progress = rule.ProgressWan / WanPerUnit
        local previous = anchors[#anchors]
        if x < previous.X or x > scrollEnd or (x == scrollEnd and scrollEnd > 0 and progress ~= 1) then
            return nil, rule
        end
        if x == previous.X then
            if progress ~= previous.Progress then
                return nil, rule
            end
        else
            anchors[#anchors + 1] = { X = x, Progress = progress }
        end
        previousNode = node
    end
    if anchors[#anchors].X < scrollEnd then
        anchors[#anchors + 1] = { X = scrollEnd, Progress = 1 }
    end
    return anchors
end

---@param target XMainLineBWChapterAnimationTarget
---@param nodeOffsets number[]
---@param scrollEnd number
---@return boolean
function XUiMainLineBWChapterAnimationController:_ValidateRules(target, nodeOffsets, scrollEnd)
    local byType = target.ByType
    if not IsRuleCombinationAllowed(byType) then
        return self:_Report(target.Rule, "同一目标仅允许单类型或 Enter + Cross、Idle + Cross、Idle + Settle")
    end
    for _, kind in ipairs({ RuleType.Enter, RuleType.Idle }) do
        local intervals = byType[kind]
        if intervals then
            local badRule = GetInvalidInterval(intervals, #nodeOffsets)
            if badRule then
                return self:_Report(badRule, "Enter 或 Idle 区间必须连续覆盖全章节点且不能重叠")
            end
        end
    end
    for _, kind in ipairs({ RuleType.Cross, RuleType.Settle }) do
        local boundaries = byType[kind]
        if boundaries then
            local duplicate = SortBoundaries(boundaries)
            if duplicate then
                return self:_Report(duplicate, "同一目标的同一边界和方向重复")
            end
        end
    end
    if byType[RuleType.Progress] then
        local anchors, badRule = BuildProgressAnchors(byType[RuleType.Progress], nodeOffsets, scrollEnd)
        if not anchors then
            return self:_Report(badRule, "Progress 锚点重复、无法到达或与端点进度冲突；0/0 只能单独配置")
        end
        target.Anchors = anchors
    end
    return true
end

---@param target XMainLineBWChapterAnimationTarget
---@param outputId number
---@return boolean
function XUiMainLineBWChapterAnimationController:_ClaimOutput(target, outputId)
    local previous = self._OutputOwners[outputId]
    if previous and previous ~= target then
        local reason = "动画输出已被另一目标驱动：" .. previous.Rule.TargetPath
        return self:_Report(target.Rule, reason)
    end
    self._OutputOwners[outputId] = target
    return true
end

---@param target XMainLineBWChapterAnimationTarget
---@return boolean
function XUiMainLineBWChapterAnimationController:_BindPlayer(target)
    local playerClass = PlayerByKind[target.Kind]
    local player = playerClass.New(target.Transform, target.Anchors ~= nil)
    local validationError = player:Validate(target.Rules)
    if validationError then
        return self:_Report(target.Rule, validationError)
    end
    target.Player = player
    for _, component in ipairs(player:GetComponents()) do
        local componentId = component:GetInstanceID()
        local previous = self._ClaimedComponents[componentId]
        if previous then
            local reason = "组件已被另一目标驱动：" .. previous.Rule.TargetPath
            return self:_Report(target.Rule, reason)
        end
        self._ClaimedComponents[componentId] = target
        if target.Kind == "Spine" then
            if not self:_ClaimOutput(target, component.gameObject:GetInstanceID()) then
                return false
            end
        else
            local outputs = TimelinePlayer.GetOutputIds(component)
            for outputId in pairs(outputs) do
                if not self:_ClaimOutput(target, outputId) then
                    return false
                end
            end
        end
    end
    return true
end

---先绑定和校验整章，成功前不启动播放。
---@param root UnityEngine.Transform
---@param configs XTableBigWorldMainlineAnimationRule[]
---@param nodeOffsets number[] 各挂点居中时的非负滚动坐标
---@param scrollEnd number
---@return boolean
function XUiMainLineBWChapterAnimationController:Bind(root, configs, nodeOffsets, scrollEnd)
    local roots = { Spine = root:Find("Spine"), Timeline = root:Find("Timeline") }
    local targetsById = {}
    for _, rule in ipairs(configs) do
        local validationError = GetRuleError(rule, #nodeOffsets)
        if validationError then
            return self:_Report(rule, validationError)
        end
        if not string.IsNilOrEmpty(rule.SoundKey) and XTool.UObjIsNil(self._AudioPlayer) then
            return self:_Report(rule, "配置了 SoundKey，但地图没有绑定 AudioPlayer")
        end
        local transform, kindOrError = ResolveTarget(rule.TargetPath, roots)
        if not transform then
            return self:_Report(rule, kindOrError)
        end
        local instanceId = transform:GetInstanceID()
        local target = targetsById[instanceId]
        if not target then
            target = { Rule = rule, Transform = transform, Kind = kindOrError, Rules = {}, ByType = {} }
            targetsById[instanceId] = target
            self._Targets[#self._Targets + 1] = target
        end
        target.Rules[#target.Rules + 1] = rule
        local kind = rule.RuleType
        local sameType = target.ByType[kind]
        if not sameType then
            sameType = {}
            target.ByType[kind] = sameType
        end
        sameType[#sameType + 1] = rule
    end
    for _, target in ipairs(self._Targets) do
        if not self:_ValidateRules(target, nodeOffsets, scrollEnd) or not self:_BindPlayer(target) then
            return false
        end
        self._HasProgress = self._HasProgress or target.Anchors ~= nil
        self._NeedsSettle = self._NeedsSettle or target.ByType[RuleType.Settle] ~= nil
    end
    return true
end

---没有 Progress 目标时，地图不需要查询取帧的解锁上限。
---@return boolean
function XUiMainLineBWChapterAnimationController:HasProgress()
    return self._HasProgress
end

---@return boolean
function XUiMainLineBWChapterAnimationController:NeedsSettle()
    return self._NeedsSettle
end

---只有完成定位后，滚动才有可用的跨界基线。纯 Progress 地图允许没有关卡节点。
---@return boolean
function XUiMainLineBWChapterAnimationController:IsLocated()
    return self._CurrentNode ~= nil
end

---@param rules XTableBigWorldMainlineAnimationRule[]|nil
---@param node number
---@return XTableBigWorldMainlineAnimationRule|nil
local function GetIntervalRule(rules, node)
    if rules then
        for _, rule in ipairs(rules) do
            if node <= rule.EndNodeIndex then
                return rule
            end
        end
    end
end

---选择移动方向上最后命中的同向规则，不补播中间片。
---@param rules XTableBigWorldMainlineAnimationRule[]|nil
---@param from number
---@param to number
---@return XTableBigWorldMainlineAnimationRule|nil
local function GetCrossedRule(rules, from, to)
    if not rules or from == to then
        return
    end
    local match
    for _, rule in ipairs(rules) do
        if rule.Direction == Direction.Forward and from <= rule.BeginNodeIndex and to >= rule.EndNodeIndex then
            match = rule
        elseif rule.Direction == Direction.Backward and from >= rule.EndNodeIndex and to <= rule.BeginNodeIndex then
            return rule
        end
    end
    return match
end

---@param anchors { X: number, Progress: number }[]
---@param x number
---@return number
local function GetProgress(anchors, x)
    for i = 2, #anchors do
        local right = anchors[i]
        if x <= right.X then
            local left = anchors[i - 1]
            local ratio = (x - left.X) / (right.X - left.X)
            return left.Progress + (right.Progress - left.Progress) * ratio
        end
    end
    return anchors[#anchors].Progress
end

---同步当前区间的循环音效。允许切画面时，同一动画名不重复起播。
---@param target XMainLineBWChapterAnimationTarget
---@param idle XTableBigWorldMainlineAnimationRule|nil 当前节点的循环规则
---@param canSwitchIdle boolean 即将插播或正在插播时为 false，只同步音效
function XUiMainLineBWChapterAnimationController:_UpdateIdle(target, idle, canSwitchIdle)
    if not idle then
        return
    end
    if canSwitchIdle and target.IdleName ~= idle.AnimationName then
        target.IdleName = idle.AnimationName
        target.Player:PlayLoop(idle.AnimationName)
    end
    self._ChangeIdleSound(target, idle.SoundKey)
end

---@param target XMainLineBWChapterAnimationTarget
---@param rule XTableBigWorldMainlineAnimationRule
function XUiMainLineBWChapterAnimationController:_PlayOnce(target, rule)
    target.IdleName = nil
    local playback = {}
    target.PlayingOnce = playback
    local onComplete
    if target.ByType[RuleType.Idle] then
        onComplete = function()
            if self:IsLocated() and target.PlayingOnce == playback then
                target.PlayingOnce = nil
                -- 原生播放完成可能早于本帧的 ScrollRect 回调，直接使用地图当前实际位置。
                local node = self._GetCenterNode()
                local idle = GetIntervalRule(target.ByType[RuleType.Idle], node)
                self:_UpdateIdle(target, idle, true)
            end
        end
    end
    target.Player:PlayOnce(rule.AnimationName, onComplete)
    if not string.IsNilOrEmpty(rule.SoundKey) then
        self._AudioPlayer:PlayByKeyName(rule.SoundKey)
    end
end

---组件禁用后可能清空默认轨道；重新显示地图时恢复取帧资源。
function XUiMainLineBWChapterAnimationController:PrepareProgress()
    self._LastProgressX = nil
    for _, target in ipairs(self._Targets) do
        if target.Anchors and target.Kind == "Spine" then
            target.Player:PrepareProgress()
        end
    end
end

---定位时设置稳定画面并重置跨界基线。入场只由章节页明确触发。
---@param x number
---@param node number
---@param playEnter boolean
function XUiMainLineBWChapterAnimationController:Locate(x, node, playEnter)
    self._CurrentNode = node
    self._LastProgressX = x
    for _, target in ipairs(self._Targets) do
        if target.Anchors then
            local progress = GetProgress(target.Anchors, x)
            target.Player:SetProgress(progress)
        else
            local hadPlayback = target.PlayingOnce ~= nil
            target.PlayingOnce = nil
            local enter = GetIntervalRule(target.ByType[RuleType.Enter], node)
            local idle = GetIntervalRule(target.ByType[RuleType.Idle], node)
            if enter then
                if playEnter then
                    self:_PlayOnce(target, enter)
                else
                    target.Player:ShowLastFrame(enter.AnimationName)
                end
            elseif idle then
                self:_UpdateIdle(target, idle, true)
            elseif hadPlayback then
                target.Player:Stop()
            end
        end
    end
end

---滚动时共享一份地图数据。程序移动期间仍取帧、切 Idle，但不触发 Cross。
---@param x number
---@param node number
---@param allowCross boolean
function XUiMainLineBWChapterAnimationController:Scroll(x, node, allowCross)
    local previous = self._CurrentNode
    if previous == nil then
        return
    end
    local progressChanged = self._HasProgress and x ~= self._LastProgressX
    local nodeChanged = node ~= previous
    if not progressChanged and not nodeChanged then
        return
    end
    self._CurrentNode = node
    if progressChanged then
        self._LastProgressX = x
    end
    for _, target in ipairs(self._Targets) do
        if target.Anchors then
            if progressChanged then
                local progress = GetProgress(target.Anchors, x)
                target.Player:SetProgress(progress)
            end
        elseif nodeChanged then
            local cross = allowCross and GetCrossedRule(target.ByType[RuleType.Cross], previous, node)
            local idle = GetIntervalRule(target.ByType[RuleType.Idle], node)
            local canSwitchIdle = not cross and not target.PlayingOnce
            self:_UpdateIdle(target, idle, canSwitchIdle)
            if cross then
                self:_PlayOnce(target, cross)
            end
        end
    end
end

---最终滚动位置由地图先提交；此处只按手势起终点判断 Settle。
---@param from number 拖动起点
---@param to number 真正停稳时的节点
function XUiMainLineBWChapterAnimationController:Settle(from, to)
    if not self:IsLocated() then
        return
    end
    for _, target in ipairs(self._Targets) do
        local rule = GetCrossedRule(target.ByType[RuleType.Settle], from, to)
        if rule then
            self:_PlayOnce(target, rule)
        end
    end
end

---停用前使全部播放凭证失效，旧回调不得传到新地图。
function XUiMainLineBWChapterAnimationController:Stop()
    if not self:IsLocated() then
        return
    end
    self._CurrentNode = nil
    self._LastProgressX = nil
    for _, target in ipairs(self._Targets) do
        target.PlayingOnce = nil
        target.IdleName = nil
        self._ChangeIdleSound(target, nil)
        target.Player:Stop()
    end
end

return XUiMainLineBWChapterAnimationController
