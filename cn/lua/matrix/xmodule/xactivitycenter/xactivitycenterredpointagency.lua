---@type XActivityCenterAgency
local XActivityCenterAgency = XClassPartial("XActivityCenterAgency")

local RedPointFirstType = require("XRedPoint/XRedPointFirstType")
local XActivityCenterEnum = require("XModule/XActivityCenter/XActivityCenterEnum")
local NEW_ACTIVITY_READ_KEY = "ActivityCenterNewActivity"
local RedPointLogicType = XActivityCenterEnum.RedPointLogic

-- 主表 RedPointLogic 语义（对齐旧 SpecialActivity.RedPointConditions 单值，非数组）：
-- 直接填 XRedPointConditions 条件名（CONDITION_XXX），RedPointParam1 为该条件的检测参数；空或 "None" 表示无配置红点。
-- 特殊逻辑名：EndingSoon（即将结束，阈值读 ActivityCenterConfig.EndingSoonDays，缺省走常量）、
-- TaskGroup（按 SubTableKey 对应的 TaskTimeLimit 任务组判定可领红点，不读 RedPointParam1）。
-- 业务自身红点（如 Theatre6 任务、Arena 任务、签到领奖）放到具体 RedNode 子类 CheckEntryRedPoint 中实现（见 Entry/RedNode/ 目录）。
-- UI 入口红点由 XUiActivityCenter:IsActivityRedPointShow 将 RedPointLogic 结果与 Entry 业务红点做 or 聚合。
-- 旧 checker（_CheckNewActivity/_CheckHasReward/_CheckConditionMet/_CheckRedPointCondition）已停止分发，代码保留待后续接线。

--region 红点逻辑检查

--- 只算配表 RedPointLogic 通用红点（不叠加 Entry 业务红点）
--- 供 XActivityRedNodeBase.CheckConfigRedPoint 调用
---@param config table 主表整行
---@return boolean
function XActivityCenterAgency:ExCheckConfigRedPointOnly(config)
    if not config then return false end
    return (self:_CalcConfigRedPoint(config) or self:_CheckSimplyRedPointConditions(config)) and true or false
end

function XActivityCenterAgency:_GetSimplyRedPointConditions(config)
    return config and config.SimpleRedPoint or table.empty
end

function XActivityCenterAgency:_CheckSimplyRedPointConditions(config)
    if not self:ExCheckInTime(config.Id) then
        return false
    end

    local simpleConditions = self:_GetSimplyRedPointConditions(config)
    for i = 1, #simpleConditions do
        local key = simpleConditions[i]
        if key and XRedPointConditions.Conditions[key] then
            local ok, result = xpcall(XRedPointManager.SafeCheckSingleRedCondition, debug.traceback, key)
            if ok then
                if type(result) == "number" then
                    result = result > 0
                end
                if result then
                    return true
                end
            else
                XLog.Error("XActivityCenterAgency: SimplyRedPointConditions " .. key .. " checker 报错, activity " .. tostring(config.Id) .. ": " .. tostring(result))
            end
        end
    end
    return false
end

---检查主表配置的通用红点逻辑
---条件名直判 SafeCheckSingleRedCondition(条件名, RedPointParam1)；特殊逻辑名 EndingSoon 走 _CheckEndingSoon，
---TaskGroup 走 _CheckTaskGroupRedPoint（按 SubTableKey 判定任务组可领）；
---填了不存在的条件名由 SafeCheckSingleRedCondition 报"红点不存在"暴露配表错误
---配置红点只搭在"当前开放"的活动上：未开放的活动要么不在列表、要么是可预告的常驻活动，
---其红点由业务 RedNode 判断，这里不按配表条件对全量配表行求值（未开放行求值可能直崩在旧条件里）
function XActivityCenterAgency:_CalcConfigRedPoint(config)
    local logic = config.RedPointLogic
    -- 无逻辑配置与已读是两条互相独立的退出条件：短路保证没配逻辑时不会进 _IsConfigRedPointRead
    if string.IsNilOrEmpty(logic) or logic == RedPointLogicType.None or self:_IsConfigRedPointRead(config) then
        return false
    end

    if not self:ExCheckInTime(config.Id) then
        return false
    end

    if logic == RedPointLogicType.EndingSoon then
        -- xpcall 兜底：单个活动 checker 报错（如旧系统配表缺行 nil 访问）不影响其他活动红点刷新
        local ok, result = xpcall(self._CheckEndingSoon, debug.traceback, self, config, config.RedPointParam1)
        if not ok then
            XLog.Error("XActivityCenterAgency: RedPointLogic " .. tostring(logic) .. " checker 报错, activity " .. tostring(config.Id) .. ": " .. tostring(result))
            return false
        end
        return result and true or false
    end

    if logic == RedPointLogicType.TaskGroup then
        local ok, result = xpcall(self._CheckTaskGroupRedPoint, debug.traceback, self, config)
        if not ok then
            XLog.Error("XActivityCenterAgency: RedPointLogic " .. tostring(logic) .. " checker 报错, activity " .. tostring(config.Id) .. ": " .. tostring(result))
            return false
        end
        return result and true or false
    end

    local param = self:_GetConfigRedPointParam(config)

    local ok, result = xpcall(XRedPointManager.SafeCheckSingleRedCondition, debug.traceback, logic, param)
    if not ok then
        XLog.Error("XActivityCenterAgency: RedPointLogic " .. tostring(logic) .. " checker 报错, activity " .. tostring(config.Id) .. ": " .. tostring(result))
        return false
    end
    if type(result) == "number" then
        result = result > 0
    end
    return result and true or false
end

---任务组可领红点：配置 RedPointLogic = TaskGroup 时，按 SubTableKey 对应的限时任务组判定
---@param config table 主表整行
---@return boolean
function XActivityCenterAgency:_CheckTaskGroupRedPoint(config)
    local taskGroupId = tonumber(config.SubTableKey)
    if not XTool.IsNumberValid(taskGroupId) then
        XLog.Error("XActivityCenterAgency: RedPointLogic TaskGroup 缺少有效 SubTableKey, activity=" .. tostring(config.Id))
        return false
    end
    return XRedPointManager.SafeCheckSingleRedCondition(
        XRedPointConditions.Types.CONDITION_TASK_LIMIT_TYPE, taskGroupId) and true or false
end

--region 配置红点已读

-- 配置红点（RedPointLogic）与红点树的 First 首亮是两套独立判定：红点树 MarkFirstRead 只清它自己的"首亮"红点。
-- 已读只作用于 EndingSoon（即将结束）这类"没有业务状态可消费"的提示红点：同期内点开过就不再亮，换期自动重亮。
-- 记录只在 EndingSoon 红点当下亮着时写入（没到阈值的点开不记，否则等真进入阈值会被误判成已读而永不亮）。
-- 条件名类（CONDITION_*）红点由条件真假驱动，不记已读——点开活动不等于消费了条件（如"有未领奖励"点开≠领取），
-- 记已读会把提示永久吞掉。写入时机与 First 首亮相同（列表点击 Grid）。
local CONFIG_RED_READ_KEY = "ActivityCenterConfigRedRead"

---@return table activityId → 已读记录
function XActivityCenterAgency:_GetConfigRedReadMap()
    if self._ConfigRedReadMapPlayerId ~= XPlayer.Id then
        self._ConfigRedReadMap = XSaveTool.GetData(XPlayer.Id .. "_" .. CONFIG_RED_READ_KEY) or {}
        self._ConfigRedReadMapPlayerId = XPlayer.Id
    end
    return self._ConfigRedReadMap
end

---@return string|nil 归一化后的 RedPointParam1：空串按"无参数"处理，与 SafeCheckSingleRedCondition 的入参一致
function XActivityCenterAgency:_GetConfigRedPointParam(config)
    local param = config.RedPointParam1
    if string.IsNilOrEmpty(param) then
        return nil
    end
    return param
end

---@param config table 主表整行
---@return boolean
function XActivityCenterAgency:_IsConfigRedPointRead(config)
    -- 只有 EndingSoon 记已读：同期的结束时间不变=已读，换期自动重新亮。
    -- 条件名类红点由条件真假驱动，不吃已读，否则点开活动会把"该去领奖"这类提示永久吞掉。
    if config.RedPointLogic ~= RedPointLogicType.EndingSoon then
        return false
    end

    local record = self:_GetConfigRedReadMap()[config.Id]
    if not record then
        return false
    end
    return record.TimeId == (self:ExGetLimitedTimeTimeId(config.Id) or 0)
end

---标配置红点已读（玩家点开活动时写）：仅 EndingSoon 且当下红点亮着才写，条件名类不写记录
---@param config table 主表整行
function XActivityCenterAgency:_MarkConfigRedPointRead(config)
    if not config then return end
    if config.RedPointLogic ~= RedPointLogicType.EndingSoon then
        return
    end
    -- 没到阈值时点开不能记：那次点击红点本就没亮，记下来会让之后真进入阈值时被误判成已读而永不亮
    local ok, isEndingSoon = xpcall(self._CheckEndingSoon, debug.traceback, self, config, config.RedPointParam1)
    if not ok then
        XLog.Error("XActivityCenterAgency: EndingSoon checker 报错, activity " .. tostring(config.Id) .. ": " .. tostring(isEndingSoon))
        return
    end
    if not isEndingSoon then
        return
    end

    local readMap = self:_GetConfigRedReadMap()
    readMap[config.Id] = { TimeId = self:ExGetLimitedTimeTimeId(config.Id) or 0 }
    XSaveTool.SaveData(XPlayer.Id .. "_" .. CONFIG_RED_READ_KEY, readMap)
end

---GM 调试：清配置红点已读（红点恢复点亮）
function XActivityCenterAgency:ExClearAllConfigRedRead()
    self._ConfigRedReadMap = {}
    self._ConfigRedReadMapPlayerId = XPlayer.Id
    XSaveTool.RemoveData(XPlayer.Id .. "_" .. CONFIG_RED_READ_KEY)
    self:ForceRefresh()
end

--endregion

---红点逻辑：有可领取奖励
function XActivityCenterAgency:_CheckHasReward(config, param1, param2)
    -- 通过子模块查询是否有未领取奖励
    -- param1 可能是 condition id
    -- 当前框架先返回 false，待接入具体子模块后实现
    return false
end

---红点逻辑：新活动开始
function XActivityCenterAgency:_CheckNewActivity(config, param1, param2)
    if not self:ExCheckInTime(config.Id) then
        return false
    end

    local markValue = self:_GetNewActivityMarkValue(config)
    local readValue = XSaveTool.GetData(self:_GetNewActivityReadKey(config.Id))
    return readValue ~= markValue
end

function XActivityCenterAgency:_GetNewActivityReadKey(activityId)
    if self._NewActivityReadKeyPlayerId ~= XPlayer.Id then
        self._NewActivityReadKeyMap = {}
        self._NewActivityReadKeyPlayerId = XPlayer.Id
    end

    local key = self._NewActivityReadKeyMap[activityId]
    if not key then
        key = XPlayer.Id .. "_" .. NEW_ACTIVITY_READ_KEY .. "_" .. activityId
        self._NewActivityReadKeyMap[activityId] = key
    end
    return key
end

function XActivityCenterAgency:_GetNewActivityMarkValue(config)
    local timeId
    if XTool.IsNumberValid(config.TemporaryShowTime) then
        timeId = config.TemporaryShowTime
    else
        -- OpenCondition 是 Condition 行 id，不能当 TimeId 查起始时间
        timeId = self:GetOpenTimeIdByCfg(config)
    end

    if XTool.IsNumberValid(timeId) then
        local startTime = XFunctionManager.GetStartTimeByTimeId(timeId)
        if XTool.IsNumberValid(startTime) then
            return startTime
        end
    end

    return config.Id
end

function XActivityCenterAgency:ExMarkNewActivityRead(activityId)
    local config = self:GetActivityCfgById(activityId)
    if not config or config.RedPointLogic ~= RedPointLogicType.NewActivity or not self:ExCheckInTime(activityId) then
        return false
    end

    local markValue = self:_GetNewActivityMarkValue(config)
    local key = self:_GetNewActivityReadKey(activityId)
    if XSaveTool.GetData(key) == markValue then
        return false
    end

    XSaveTool.SaveData(key, markValue)
    -- 首版无缓存，标脏无成本；P4 加缓存后可在此触发节点脏传播
    -- self:_MarkActivityNodeDirty(activityId)
    self:_BumpActivityDataVersion()
    return true
end

---红点逻辑：即将结束（≤阈值天数且 condition 未达成）
---常驻活动没有结束时间，不参与"即将结束"（否则每次刷新都走一遍限时时间查询，必 false）
function XActivityCenterAgency:_CheckEndingSoon(config, param1, param2)
    if config.TimeType == XActivityCenterEnum.TimeType.Permanent then
        return false
    end

    local thresholdDays = tonumber(param1) or self._EndingSoonDays
    local timeId = self:ExGetLimitedTimeTimeId(config.Id)
    if not XTool.IsNumberValid(timeId) then
        return false
    end

    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    local isEndingSoon, _ = XTimeUtil.CheckEndingSoonRedDot(
        leftTime,
        self:ExCheckIsClear(config.Id),
        thresholdDays
    )
    return isEndingSoon
end

---红点逻辑：指定条件满足
function XActivityCenterAgency:_CheckConditionMet(config, param1, param2)
    local conditionId = tonumber(param1)
    if not XTool.IsNumberValid(conditionId) then
        return false
    end
    return XConditionManager.CheckCondition(conditionId)
end

---红点逻辑：复用已有 XRedPointCondition
function XActivityCenterAgency:_CheckRedPointCondition(config, param1, param2)
    if string.IsNilOrEmpty(param1) then
        return false
    end

    if string.IsNilOrEmpty(param2) then
        return XRedPointManager.SafeCheckSingleRedCondition(param1)
    end

    local param = tonumber(param2) or param2
    return XRedPointManager.SafeCheckSingleRedCondition(param1, param)
end

---First 首亮时间戳比对（存点击时间戳，按维度判断是否重亮）
---供 XActivityRedNodeBase.CheckConfigRedPoint / Entry 业务红点子类调用
---@param config table 主表整行（ActivityCycle 用 startTime）
---@param firstType number RedPointFirstType
---@param firstKey string 本地存储 key
---@return boolean true=首亮（应显示）
function XActivityCenterAgency:_CheckFirst(config, firstType, firstKey)
    local readTs = XSaveTool.GetData(firstKey)
    if not readTs then
        return true  -- 未点击过 → 首亮
    end
    local now = XTime.GetServerNowTimestamp()
    if firstType == RedPointFirstType.Once then
        return false
    elseif firstType == RedPointFirstType.Daily then
        return not XTimeUtil.IsSameDay(readTs, now, true)
    elseif firstType == RedPointFirstType.Weekly then
        return not XTimeUtil.IsSameWeek(readTs, now, true)
    elseif firstType == RedPointFirstType.ActivityCycle then
        local startTime = self:_GetNewActivityMarkValue(config)
        return readTs < startTime
    end
    return false
end

--endregion

--region 红点调试

---GM 调试：打印活动中心红点来源和值（适配真三层树）
---输出每活动 Id/Name/Config=<logic>:<v>/Entry=<v>/Children[...]=<v>/Final=<v>
---Config 走 node:CheckConfigRedPoint（含 First 首亮），Entry 走 node:CheckEntryRedPoint（业务红点），
---Children 遍历 node.Children 读 _LastRed 缓存，Final 读 node:IsRed()（Refresh 后的缓存值）
function XActivityCenterAgency:ExPrintRedPointDebugInfo()
    -- GM 调试常在热重载后立即点击；Agency 热重载可能丢失配置索引，这里主动恢复一次。
    self:InitConfig()
    -- 兜底建树：热重载后 _RedPointTreeRoot 可能被 OnRelease 清掉，ExPrint 应能自驱建树
    if not self._RedPointTreeRoot then
        self:_BuildRedPointTree()
    end
    -- 全树 Refresh 一次，保证 _LastRed 缓存与 Children 状态最新（debug 应反映"当前真实状态"而非陈旧缓存）
    self:Refresh(true)

    local list = self:GetActivityIdListDesc()
    if not list then
        XLog.Warning("[ActivityCenterRedPoint] no activity id list")
        return
    end

    XLog.Debug("[ActivityCenterRedPoint] ===== begin =====")
    for i = 1, #list do
        local id = list[i]
        local cfg = self:GetActivityCfgById(id)
        if cfg then
            local logic = string.IsNilOrEmpty(cfg.RedPointLogic) and "None" or cfg.RedPointLogic
            -- 懒建节点（与 ExIsActivityRedPointShow 一致：未开放不建）
            local node
            if self:ExCheckInTime(id) then
                node = self:_EnsureActivityNode(id)
            end
            local configRed = node and node:CheckConfigRedPoint() or false
            local entryRed = node and node:CheckEntryRedPoint() or false
            local childParts = {}
            local childRed = false
            if node then
                for ckey, child in pairs(node.Children) do
                    local r = child:IsRed()
                    if r then childRed = true end
                    childParts[#childParts + 1] = ckey .. "=" .. tostring(r)
                end
            end
            local final = node and node:IsRed() or false
            XLog.Debug(string.format(
                "[ActivityCenterRedPoint] Id=%s Name=%s Config=%s:%s Entry=%s Children[%s]=%s Final=%s",
                tostring(id),
                tostring(cfg.Name),
                tostring(logic),
                tostring(configRed),
                tostring(entryRed),
                table.concat(childParts, ","),
                tostring(childRed),
                tostring(final)
            ))
        end
    end
    XLog.Debug("[ActivityCenterRedPoint] ===== end =====")
end

---GM 调试：清理所有活动 First 首亮时间戳（模拟未点击状态，红点恢复首亮）
function XActivityCenterAgency:ExClearAllFirstRead()
    self:InitConfig()
    local list = self:GetActivityIdListDesc()
    if not list then return end
    for i = 1, #list do
        local node = self._NodeByKey and self._NodeByKey[tostring(list[i])]
        if node and node.FirstKey then
            XSaveTool.RemoveData(node.FirstKey)
        end
    end
    self:Refresh(true)
end

--endregion

--region 业务逻辑（首亮标记 / First 查询 / 限时到期迁移检测）

---查询活动红点亮是否因 First(Once) 首亮（Activity 级 node.FirstCheckTimeType==Once 且未读）
---供 Grid 决定是否显示 Btn.TagObj（NEW 标签）：First 首亮→ShowTag(true)，反之 false
---@param activityId number
---@return boolean
function XActivityCenterAgency:ExIsActivityFirstOnce(activityId)
    if not XTool.IsNumberValid(activityId) then return false end
    local node = self:_GetOrEnsureNodeByKey(tostring(activityId))
    if not node or node.FirstCheckTimeType ~= RedPointFirstType.Once then return false end
    return self:_CheckFirst(node.Config, node.FirstCheckTimeType, node.FirstKey)
end

---玩家点击查看活动时调：存首亮时间戳 + ForceRefreshActivity 立即生效
---入口点击回调（XUiActivityEntryBase._OnGotoClick）统一调本接口，覆盖所有 Entry 子类
---@param activityId number
function XActivityCenterAgency:ExMarkActivityFirstRead(activityId)
    self:_MarkConfigRedPointRead(self:GetActivityCfgById(activityId))

    local node = self:_GetOrEnsureNodeByKey(tostring(activityId))
    if not node then return end
    node:MarkFirstRead()
    self:ForceRefreshActivity(activityId)
end

---以可见列表的反查索引为准；无入口的活动没有目标页签，不参与迁移。
---@return table|nil targetTab
function XActivityCenterAgency:_GetTabTransitionTarget(node)
    if not node or not node.Parent or not self._TabNodeByType then return nil end
    local tabType = self:ExGetTabTypeByActivityId(node.ActivityId)
    local target = self._TabNodeByType[tabType]
    if target ~= node.Parent then return target end
end

function XActivityCenterAgency:_IsTabTransitionDue(node)
    return self:_GetTabTransitionTarget(node) ~= nil
end

function XActivityCenterAgency:_ApplyTabTransition(node)
    local target = self:_GetTabTransitionTarget(node)
    if not target then return end
    local oldTabKey = node.Parent.Key
    self:MoveNode(node.Key, target.Key)
    node:OnTabTransition(oldTabKey, target.Key)
    self:_BumpActivityDataVersion()
    return true
end

---单活动迁移检测（兼容入口：判定 + 执行）。定时器走 _RunRedPointMaintenance 单遍版本
---@param activityId number
function XActivityCenterAgency:_CheckActivityTabTransition(activityId)
    local node = self._NodeByKey and self._NodeByKey[tostring(activityId)]
    if not node then return end
    local cfg = self:GetActivityCfgById(activityId)
    if not self:_IsTabTransitionDue(node, cfg) then return end
    self:_ApplyTabTransition(node)
end

---时间窗或完成条件可能在建树之后才就绪。先对齐可见列表，再让按钮读页签聚合值。
function XActivityCenterAgency:ExSyncTabRedPointOwnership()
    self:_EnsureActivityQueryCache()
    if not self._TabRedPointOwnershipDirty then return end
    self._TabRedPointOwnershipDirty = false
    local nodes = self._NodeByKey
    if not nodes then return end
    local moved = false
    -- MoveNode 只改父节点的 Children，不改正在遍历的平铺索引。
    for key, node in pairs(nodes) do
        if tonumber(key) and node.Config and self:_ApplyTabTransition(node) then
            moved = true
        end
    end
    if moved then
        self:Refresh(false)
    end
end

--endregion

return XActivityCenterAgency
