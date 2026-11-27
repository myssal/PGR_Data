--==============================--
--desc: 时间计算工具类
-- 提供剩余时间计算、时间格式化、结束临近判断等通用方法
--==============================--
--
-- ====================== 使用示例 ======================
-- 一、剩余秒数 / 过期判断
--   XTimeUtil.GetLeftTime(endTime)            -- 结束时间戳 → 剩余秒数，过期返回 0
--   XTimeUtil.GetLeftTimeByTimeId(timeId)     -- 配表 TimeId → 剩余秒数
--   XTimeUtil.IsExpired(leftTime)             -- 是否已过期
--   XTimeUtil.CheckEndingSoon(leftTime, days) -- 是否即将结束（默认 3 天）
--
-- 二、多单位拼接 FormatDuration（显示所有非零单位）
--   XTimeUtil.FormatDuration(leftTime, XTimeUtil.DurationStyle.DayHour)
--     → "3天6小时" / "16小时" / "0小时"
--   XTimeUtil.FormatDuration(leftTime, XTimeUtil.DurationStyle.DayHourMinute) → "3天6小时30分"
--   XTimeUtil.FormatDuration(leftTime, XTimeUtil.DurationStyle.Countdown)
--     → "3天" / "6小时" / "30分钟" / "小于1分钟"（最大非零单位，分钟粒度）
--
-- 三、单单位递减 FormatDurationSingle（只显示最大非零单位）
--   XTimeUtil.FormatDurationSingle(leftTime, XTimeUtil.DurationStyle.Short)
--     → "3天" / "16小时" / "30分钟" / "30秒"
--
-- 四、模板格式化 FormatByTemplate（富文本 / 时间码 / 多返回值，参考 moment）
--   XTimeUtil.FormatByTemplate(leftTime, "D[天]H[小时]")        → "3天6小时"
--   XTimeUtil.FormatByTemplate(leftTime, "HH:mm:ss")            → "03:06:09"（时间码）
--   XTimeUtil.FormatByTemplate(leftTime, "D[\n<color=#fff>天</color>]") → 富文本换行
--   XTimeUtil.FormatByTemplate(leftTime, "D[天]", { multiReturn = true }) → 3, "天"（多返回值）
--   XTimeUtil.FormatByTemplate(leftTime, "D[天]H[小时]", { round = XTimeUtil.RoundMode.Ceil })
--   XTimeUtil.FormatByTemplate(leftTime, "D[天]H[小时]", { fallback = { unitKey = "day", value = 0 } })
--   token: Mo月/W周/D天/H时/M分/S秒，补零 DD/HH/MM/SS/mm/ss，[...] 字面文本，: 冒号
--
-- 五、活动结束倒计时（带"已结束"兜底）
--   XTimeUtil.GetEndingSoonText(leftTime)         → "3天6小时" / "已结束"
--   XTimeUtil.GetEndingSoonTextByTimeId(timeId)   → 同上
--
-- 六、自定义样式（传 style table，无需预定义）
--   XTimeUtil.FormatDuration(leftTime, {
--       units = { XTimeUtil.TimeUnit.Day, XTimeUtil.TimeUnit.Hour, XTimeUtil.TimeUnit.Minute },
--       round = XTimeUtil.RoundMode.Floor,   -- Floor / Ceil / Round
--       maxUnits = 2,                        -- 可选，最多显示 N 个非零单位
--       zeroText = "已结束",                 -- 可选，全零时显示
--       unitTexts = { minute = "Minutes" },  -- 可选，覆盖单位多语言 key
--   })
--
-- 七、取整方式 XTimeUtil.RoundMode：Floor(向下) / Ceil(向上) / Round(四舍五入)
-- ======================================================

XTimeUtil = XTimeUtil or {}

local math = math
local mathFloor = math.floor
local mathCeil = math.ceil
local mathMax = math.max
local stringFormat = string.format
local tableConcat = table.concat
local CSTextManagerGetText = CS.XTextManager.GetText

local SEC_PER_DAY = 86400
local SEC_PER_HOUR = 3600
local SEC_PER_MINUTE = 60
local SEC_PER_WEEK = SEC_PER_DAY * 7
local SEC_PER_MONTH = SEC_PER_DAY * 30
-- 5点刷新偏移（秒），须与 XTime.lua 的 sec_of_refresh_time 保持一致
local SEC_OF_REFRESH_TIME = 5 * SEC_PER_HOUR

-- 默认"即将结束"阈值天数
local DEFAULT_ENDING_SOON_DAYS = 3

-- 时间单位键（供 FormatDuration 外部传参用）
XTimeUtil.TimeUnit = {
    Month = "month",
    Week = "week",
    Day = "day",
    Hour = "hour",
    Minute = "minute",
    Second = "second",
}

-- 取整方式（作用于 FormatDuration 的最小单位）
XTimeUtil.RoundMode = {
    Floor = 0,  -- 向下取整
    Ceil = 1,   -- 向上取整
    Round = 2,  -- 四舍五入
}

-- 单位键 → {秒数, 多语言 key}（与 XUiHelper.GetTimeNumber 的月/周/天包含关系对齐）
local DURATION_UNITS = {
    month  = { SEC_PER_MONTH, "Mouth" },
    week   = { SEC_PER_WEEK, "Week" },
    day    = { SEC_PER_DAY, "Day" },
    hour   = { SEC_PER_HOUR, "Hour" },
    minute = { SEC_PER_MINUTE, "Minute" },
    second = { 1, "Second" },
}

-- 预定义时间样式（供 FormatDuration / FormatDurationSingle 使用）
-- units: 单位键列表（从大到小）；round: 取整方式（作用于最小单位 / 选中单位）
-- ⚠️ 此处仅收录跨业务复用的通用样式；带业务语义（专属文案/零值兜底/单位别名等）的样式
--    应定义在业务层自有模块，避免 XTimeUtil 反向耦合具体业务。
XTimeUtil.DurationStyle = {
    -- 多单位拼接：显示所有非零单位
    DayHour       = { units = { XTimeUtil.TimeUnit.Day, XTimeUtil.TimeUnit.Hour },                           round = XTimeUtil.RoundMode.Floor },
    DayHourMinute = { units = { XTimeUtil.TimeUnit.Day, XTimeUtil.TimeUnit.Hour, XTimeUtil.TimeUnit.Minute }, round = XTimeUtil.RoundMode.Floor },
    MonthWeekDay  = { units = { XTimeUtil.TimeUnit.Month, XTimeUtil.TimeUnit.Week, XTimeUtil.TimeUnit.Day },  round = XTimeUtil.RoundMode.Floor },
    -- 倒计时：显示最大非零单位，分钟粒度，不足1分钟显示"小于1分钟"（等价 XUiHelper NEW_CALENDAR）
    -- 既有底层样式，按通用倒计时语义留在此处；新增业务专属样式仍应放业务层
    Countdown     = {
        units = { XTimeUtil.TimeUnit.Day, XTimeUtil.TimeUnit.Hour, XTimeUtil.TimeUnit.Minute },
        round = XTimeUtil.RoundMode.Floor,
        maxUnits = 1,
        zeroText = CSTextManagerGetText("LessThan") .. "1" .. CSTextManagerGetText("Minutes"),
        unitTexts = { minute = "Minutes" },  -- 用"分钟"而非"分"
    },
    -- 单单位递减（配合 FormatDurationSingle）：只显示最大非零单位
    Short         = { units = { XTimeUtil.TimeUnit.Day, XTimeUtil.TimeUnit.Hour, XTimeUtil.TimeUnit.Minute, XTimeUtil.TimeUnit.Second }, round = XTimeUtil.RoundMode.Floor },
    ShortWithMonth = { units = { XTimeUtil.TimeUnit.Month, XTimeUtil.TimeUnit.Week, XTimeUtil.TimeUnit.Day, XTimeUtil.TimeUnit.Hour, XTimeUtil.TimeUnit.Minute, XTimeUtil.TimeUnit.Second }, round = XTimeUtil.RoundMode.Floor },
}

-- ============================================================
-- 1. 核心计算：获取剩余时间（秒）
-- ============================================================

--==============================--
--desc: 获取从当前时间到 endTime 的剩余秒数
--@endTime: 结束时间戳（秒）
--@return: 剩余秒数，已过期返回 0
--==============================--
function XTimeUtil.GetLeftTime(endTime)
    if not endTime or endTime <= 0 then
        return 0
    end
    return mathMax(0, endTime - XTime.GetServerNowTimestamp())
end

--==============================--
--desc: 通过 TimeId 获取剩余秒数
--@timeId: 时间配置表 Id
--@return: 剩余秒数
--==============================--
function XTimeUtil.GetLeftTimeByTimeId(timeId)
    if not XTool.IsNumberValid(timeId) then
        return 0
    end
    local endTime = XFunctionManager.GetEndTimeByTimeId(timeId)
    return XTimeUtil.GetLeftTime(endTime)
end

-- ============================================================
-- 2. 时间拆解：把秒数拆成天/时/分/秒
-- ============================================================

--==============================--
--desc: 将剩余秒数拆解为天、时、分、秒
--@leftTime: 剩余秒数
--@return: days, hours, minutes, seconds
--==============================--
function XTimeUtil.GetTimeComponents(leftTime)
    leftTime = mathMax(0, leftTime or 0)
    local days = mathFloor(leftTime / SEC_PER_DAY)
    local hours = mathFloor((leftTime % SEC_PER_DAY) / SEC_PER_HOUR)
    local minutes = mathFloor((leftTime % SEC_PER_HOUR) / SEC_PER_MINUTE)
    local seconds = mathFloor(leftTime % SEC_PER_MINUTE)
    return days, hours, minutes, seconds
end

-- ============================================================
-- 3. 时间格式化
-- ============================================================

--==============================--
--desc: 多单位拼接格式化（显示非零单位）
--@leftTime: 剩余秒数
--@style: XTimeUtil.DurationStyle 样式，默认 DayHour
--  style.units: 单位键列表（从大到小）
--  style.round: 取整方式（作用于最小单位，默认 Floor）
--  style.maxUnits: 可选，最多显示 N 个非零单位（截断多余单位）
--  style.zeroText: 可选，所有单位为 0 时显示的文本（默认"0+最小单位"）
--@return: 格式化后的时间文本，如 "3天6小时" / "16小时" / "0小时"
--==============================--
function XTimeUtil.FormatDuration(leftTime, style)
    style = style or XTimeUtil.DurationStyle.DayHour
    local units = style.units
    local roundMode = style.round or XTimeUtil.RoundMode.Floor
    local maxUnits = style.maxUnits
    local zeroText = style.zeroText
    local unitTexts = style.unitTexts
    leftTime = mathMax(0, leftTime or 0)

    local count = #units
    local values = {}
    local remain = leftTime

    -- 先按 floor 拆解所有单位
    for i, unitKey in ipairs(units) do
        local unit = DURATION_UNITS[unitKey]
        if unit then
            values[i] = mathFloor(remain / unit[1])
            remain = remain % unit[1]
        end
    end

    -- 最小单位按 roundMode 调整，并向上进位
    if roundMode ~= XTimeUtil.RoundMode.Floor and remain > 0 then
        local minSec = DURATION_UNITS[units[count]][1]
        local delta = 0
        if roundMode == XTimeUtil.RoundMode.Ceil then
            delta = 1
        elseif roundMode == XTimeUtil.RoundMode.Round and remain * 2 >= minSec then
            delta = 1
        end
        if delta > 0 then
            for i = count, 1, -1 do
                values[i] = values[i] + 1
                local unitSec = DURATION_UNITS[units[i]][1]
                local upperSec = (i > 1) and DURATION_UNITS[units[i - 1]][1] or nil
                if upperSec and values[i] * unitSec >= upperSec then
                    values[i] = 0
                else
                    break
                end
            end
        end
    end

    -- 拼接非零单位（受 maxUnits 截断）
    local parts = {}
    local shown = 0
    for i, unitKey in ipairs(units) do
        local v = values[i]
        if v and v > 0 then
            if maxUnits and shown >= maxUnits then
                break
            end
            local textKey = (unitTexts and unitTexts[unitKey]) or DURATION_UNITS[unitKey][2]
            parts[#parts + 1] = stringFormat("%d%s", v, CSTextManagerGetText(textKey))
            shown = shown + 1
        end
    end
    if #parts == 0 then
        if zeroText then
            return zeroText
        end
        local minUnit = DURATION_UNITS[units[count]]
        return stringFormat("%d%s", 0, CSTextManagerGetText(minUnit[2]))
    end
    return tableConcat(parts)
end

--==============================--
--desc: 单单位递减格式化（只显示最大非零单位）
-- 从大到小找第一个 floor 后 >=1 的单位显示；都 <1 时显示最小单位
--@leftTime: 剩余秒数
--@style: XTimeUtil.DurationStyle 样式（units + round），默认 Short
--@return: 格式化后的时间文本，如 "3天" / "16小时" / "30分钟" / "0秒"
--==============================--
function XTimeUtil.FormatDurationSingle(leftTime, style)
    style = style or XTimeUtil.DurationStyle.Short
    local units = style.units
    local roundMode = style.round or XTimeUtil.RoundMode.Floor
    leftTime = mathMax(0, leftTime or 0)

    local count = #units
    for i, unitKey in ipairs(units) do
        local unit = DURATION_UNITS[unitKey]
        local sec = unit[1]
        local value = mathFloor(leftTime / sec)
        local remain = leftTime % sec
        if i == count then
            -- 最小单位：直接按 roundMode 取整
            if roundMode == XTimeUtil.RoundMode.Ceil then
                value = mathCeil(leftTime / sec)
            elseif roundMode == XTimeUtil.RoundMode.Round then
                value = mathFloor(leftTime / sec + 0.5)
            end
            return stringFormat("%d%s", value, CSTextManagerGetText(unit[2]))
        end
        if value > 0 then
            -- 选中此单位：有余数时按 roundMode 决定是否进位
            if roundMode == XTimeUtil.RoundMode.Ceil and remain > 0 then
                value = value + 1
            elseif roundMode == XTimeUtil.RoundMode.Round and remain * 2 >= sec then
                value = value + 1
            end
            return stringFormat("%d%s", value, CSTextManagerGetText(unit[2]))
        end
    end

    -- 兜底（理论上最小单位已返回）
    local lastUnit = DURATION_UNITS[units[count]]
    return stringFormat("%d%s", 0, CSTextManagerGetText(lastUnit[2]))
end

-- token → {单位键, 是否补零}（解析时按长度优先匹配，Mo 先于 M；小写 mm/ss 用于时间码）
local TEMPLATE_TOKENS = {
    { pat = "Mo", unitKey = "month",  pad = false },
    { pat = "DD", unitKey = "day",    pad = true  },
    { pat = "HH", unitKey = "hour",   pad = true  },
    { pat = "MM", unitKey = "minute", pad = true  },
    { pat = "SS", unitKey = "second", pad = true  },
    { pat = "mm", unitKey = "minute", pad = true  },
    { pat = "ss", unitKey = "second", pad = true  },
    { pat = "W",  unitKey = "week",   pad = false },
    { pat = "D",  unitKey = "day",    pad = false },
    { pat = "H",  unitKey = "hour",   pad = false },
    { pat = "M",  unitKey = "minute", pad = false },
    { pat = "S",  unitKey = "second", pad = false },
}

-- 解析模板为 token 序列：{type="literal", text=...} 或 {type="token", unitKey=, pad=, order=单位序号}
local function ParseTemplate(template)
    local tokens = {}
    local i = 1
    local len = #template
    local unitOrder = {}
    local unitCount = 0
    while i <= len do
        local ch = string.sub(template, i, i)
        if ch == "[" then
            -- 字面文本直到 ]
            local j = string.find(template, "]", i + 1, true)
            if not j then
                tokens[#tokens + 1] = { type = "literal", text = string.sub(template, i + 1) }
                break
            end
            tokens[#tokens + 1] = { type = "literal", text = string.sub(template, i + 1, j - 1) }
            i = j + 1
        else
            -- 尝试匹配 token（长度优先）
            local matched = false
            for _, t in ipairs(TEMPLATE_TOKENS) do
                local plen = #t.pat
                if string.sub(template, i, i + plen - 1) == t.pat then
                    if not unitOrder[t.unitKey] then
                        unitCount = unitCount + 1
                        unitOrder[t.unitKey] = unitCount
                    end
                    tokens[#tokens + 1] = { type = "token", unitKey = t.unitKey, pad = t.pad, order = unitOrder[t.unitKey] }
                    i = i + plen
                    matched = true
                    break
                end
            end
            if not matched then
                -- 非法的单字符当字面处理（含 :）
                tokens[#tokens + 1] = { type = "literal", text = ch }
                i = i + 1
            end
        end
    end
    return tokens, unitOrder
end

-- 模板解析缓存：key=template, value={tokens, sortedUnits, unitCount}，避免高频路径重复解析
-- 模板解析缓存上限（template 必须为常量字符串；此上限为防动态拼接泄漏的安全网）
local TEMPLATE_CACHE_CAP = 64
local TemplateCache = {}
local _templateCount = 0   -- 当前缓存条目数
local _templateSeq = 0     -- 全局递增访问序号，用于 LRU 淘汰

-- Floor 模式结果串缓存（单桶/模板）：key=template, value={bucket=, str=}
-- 同一最小单位桶内 Floor 输出恒定，命中即跳过拆解/拼接，零分配返回
local _resultCache = {}

-- 复用临时表（Lua 单线程，FormatByTemplate 非重入，可复用 upvalue）
local _values = {}  -- values[order] = 单位数值
local _parts = {}   -- 拼接 parts

local function GetParsedTemplate(template)
    local cached = TemplateCache[template]
    if cached then
        _templateSeq = _templateSeq + 1
        cached.seq = _templateSeq
        return cached
    end
    local tokens, unitOrder = ParseTemplate(template)
    local sortedUnits = {}
    for unitKey, order in pairs(unitOrder) do
        sortedUnits[order] = unitKey
    end
    cached = { tokens = tokens, sortedUnits = sortedUnits, unitCount = #sortedUnits }
    _templateSeq = _templateSeq + 1
    cached.seq = _templateSeq
    -- LRU：超上限淘汰 seq 最小（最久未访问）的条目
    if _templateCount >= TEMPLATE_CACHE_CAP then
        local oldestKey, oldestSeq
        for k, v in pairs(TemplateCache) do
            if not oldestSeq or v.seq < oldestSeq then
                oldestSeq, oldestKey = v.seq, k
            end
        end
        if oldestKey then
            TemplateCache[oldestKey] = nil
        else
            _templateCount = 0  -- 容错：实际为空则校正计数
        end
    else
        _templateCount = _templateCount + 1
    end
    TemplateCache[template] = cached
    return cached
end

--==============================--
--desc: 模板字符串格式化（参考 moment.duration().format()）
-- 模板语法：
--   Mo/W/D/H/M/S = 月/周/天/时/分/秒数值；DD/HH/MM/SS/mm/ss 补零两位
--   [...] = 字面文本（可含富标签 <color>/<size>、换行 \n、英文单位等）
--   : = 字面冒号（时间码）
--@leftTime: 剩余秒数
--@template: 模板字符串，如 "D[天]H[小时]" / "HH:mm:ss" / "D[\n<color=#fff>天</color>]"
--@options: 可选 { round=取整方式, fallback={unitKey=, value=}, multiReturn=bool }
--  round 作用于模板中序号最大的单位（最小单位），向上取整时进位向上传递
--  fallback：所有 token 数值为 0 时，输出 fallback.value + fallback.unitKey 对应单位文本
--  multiReturn：模板只含一个数值 token 时，返回 数值, 单位文本
--@return: 格式化文本（或多返回值）
--==============================--
function XTimeUtil.FormatByTemplate(leftTime, template, options)
    options = options or table.empty
    local roundMode = options.round or XTimeUtil.RoundMode.Floor
    leftTime = mathMax(0, leftTime or 0)

    -- 模板解析结果走缓存（tokens/sortedUnits 复用，不每次 new）
    local parsed = GetParsedTemplate(template)
    local tokens = parsed.tokens
    local sortedUnits = parsed.sortedUnits
    local unitCount = parsed.unitCount

    -- Floor 结果串缓存：按最小单位分桶，命中即零分配返回
    -- 仅缓存主拼接路径；Ceil/Round、multiReturn、fallback 走原逻辑不缓存
    local cacheBucket
    if roundMode == XTimeUtil.RoundMode.Floor and unitCount > 0
        and not options.multiReturn and not options.fallback then
        local minSec = DURATION_UNITS[sortedUnits[unitCount]][1]
        cacheBucket = mathFloor(leftTime / minSec)
        local entry = _resultCache[template]
        if entry and entry.bucket == cacheBucket then
            return entry.str
        end
    end

    -- 拆解 leftTime 到各单位（复用 _values，按 order 索引）
    local remain = leftTime
    for i = 1, unitCount do
        local unitKey = sortedUnits[i]
        local sec = DURATION_UNITS[unitKey][1]
        _values[i] = mathFloor(remain / sec)
        remain = remain % sec
    end

    -- 最小单位（order 最大）按 roundMode 调整并向上进位
    if roundMode ~= XTimeUtil.RoundMode.Floor and remain > 0 and unitCount > 0 then
        local minSec = DURATION_UNITS[sortedUnits[unitCount]][1]
        local delta = 0
        if roundMode == XTimeUtil.RoundMode.Ceil then
            delta = 1
        elseif roundMode == XTimeUtil.RoundMode.Round and remain * 2 >= minSec then
            delta = 1
        end
        if delta > 0 then
            for i = unitCount, 1, -1 do
                _values[i] = _values[i] + 1
                local unitSec = DURATION_UNITS[sortedUnits[i]][1]
                local upperSec = (i > 1) and DURATION_UNITS[sortedUnits[i - 1]][1] or nil
                if upperSec and _values[i] * unitSec >= upperSec then
                    _values[i] = 0
                else
                    break
                end
            end
        end
    end

    -- 判断是否全零（用于 fallback）
    local allZero = true
    for i = 1, unitCount do
        if _values[i] > 0 then
            allZero = false
            break
        end
    end

    -- 保底
    if allZero and options.fallback then
        local fb = options.fallback
        local fbUnit = DURATION_UNITS[fb.unitKey]
        if fbUnit then
            -- 清空 _values（供下次复用）
            for i = 1, unitCount do _values[i] = nil end
            if options.multiReturn then
                return fb.value or 0, CSTextManagerGetText(fbUnit[2])
            end
            return stringFormat("%d%s", fb.value or 0, CSTextManagerGetText(fbUnit[2]))
        end
    end

    -- 多返回值：模板只含一个数值 token
    if options.multiReturn and unitCount == 1 then
        local v = _values[1]
        _values[1] = nil
        return v, CSTextManagerGetText(DURATION_UNITS[sortedUnits[1]][2])
    end

    -- 拼接（复用 _parts）
    local parts = _parts
    local pCount = 0
    for _, tok in ipairs(tokens) do
        if tok.type == "literal" then
            pCount = pCount + 1
            parts[pCount] = tok.text
        else
            local v = _values[tok.order] or 0
            pCount = pCount + 1
            parts[pCount] = tok.pad and stringFormat("%02d", v) or stringFormat("%d", v)
        end
    end
    local result = tableConcat(parts, "", 1, pCount)
    -- 清空 _values / _parts（供下次复用）
    for i = 1, unitCount do _values[i] = nil end
    for i = 1, pCount do _parts[i] = nil end
    -- 写回 Floor 结果串缓存（单桶覆盖，隐式释放上一条引用）
    if cacheBucket then
        _resultCache[template] = { bucket = cacheBucket, str = result }
    end
    return result
end

-- 清理 FormatByTemplate 相关缓存（结果串缓存 + 模板解析缓存）
-- 供场景切换 / 面板批量关闭 / 登出时调用，回收常驻内存
function XTimeUtil.ClearFormatCache()
    for k in pairs(_resultCache) do _resultCache[k] = nil end
    for k in pairs(TemplateCache) do TemplateCache[k] = nil end
    _templateCount = 0
end

-- ============================================================
-- 4. 时间状态判断
-- ============================================================

--==============================--
--desc: 判断剩余时间是否已过期
--@leftTime: 剩余秒数
--@return: true 已过期
--==============================--
function XTimeUtil.IsExpired(leftTime)
    return not leftTime or leftTime <= 0
end

--==============================--
--desc: 判断两个时间戳是否同一天
-- 默认按 UTC 日历日；useRefreshOffset=true 时按"游戏时区5点刷新"为日界
-- （ts<当日5点则归入前一刷新日），用于红点首亮 Daily 维度：同一刷新日内点击过则不重亮
--@ts1: 时间戳1（秒）
--@ts2: 时间戳2（秒）
--@useRefreshOffset: 可选，true 时以5点刷新为日界
--@return: true 同一天
--==============================--
function XTimeUtil.IsSameDay(ts1, ts2, useRefreshOffset)
    if not useRefreshOffset then
        return os.date("!%Y%m%d", ts1) == os.date("!%Y%m%d", ts2)
    end
    -- 5点为日界：ts 往回拨5小时取游戏时区当日零点，等价于 ts 所属刷新日起点
    local d1 = CS.XDateUtil.GetGameDateTime(ts1 - SEC_OF_REFRESH_TIME).Date:ToTimestamp()
    local d2 = CS.XDateUtil.GetGameDateTime(ts2 - SEC_OF_REFRESH_TIME).Date:ToTimestamp()
    return d1 == d2
end

--==============================--
--desc: 判断两个时间戳是否同一周（周一为一周起始）
-- 默认按 UTC 周历 %Y %W；useRefreshOffset=true 时按"游戏时区5点刷新"为周界
-- （周一5点至下周一5点为同一周），用于红点首亮 Weekly 维度：同一刷新周内点击过则不重亮
--@ts1: 时间戳1（秒）
--@ts2: 时间戳2（秒）
--@useRefreshOffset: 可选，true 时以5点刷新为周界
--@return: true 同一周
--==============================--
function XTimeUtil.IsSameWeek(ts1, ts2, useRefreshOffset)
    if not useRefreshOffset then
        local y1, w1 = os.date("!%Y %W", ts1):match("(%d+)%s+(%d+)")
        local y2, w2 = os.date("!%Y %W", ts2):match("(%d+)%s+(%d+)")
        return y1 == y2 and w1 == w2
    end
    -- 5点为周界：ts 往回拨5小时取游戏时区本周一零点，等价于 ts 所属刷新周起点
    local w1 = CS.XDateUtil.GetFirstDayOfThisWeek(CS.XDateUtil.GetGameDateTime(ts1 - SEC_OF_REFRESH_TIME)):ToTimestamp()
    local w2 = CS.XDateUtil.GetFirstDayOfThisWeek(CS.XDateUtil.GetGameDateTime(ts2 - SEC_OF_REFRESH_TIME)):ToTimestamp()
    return w1 == w2
end

--==============================--
--desc: 判断是否即将结束（剩余时间 ≤ 阈值天数）
--@leftTime: 剩余秒数
--@thresholdDays: 阈值天数，默认 3
--@return: true 即将结束
--==============================--
function XTimeUtil.CheckEndingSoon(leftTime, thresholdDays)
    thresholdDays = thresholdDays or DEFAULT_ENDING_SOON_DAYS
    if not leftTime or leftTime <= 0 then
        return false
    end
    return leftTime <= thresholdDays * SEC_PER_DAY
end

--==============================--
--desc: 通过 TimeId 判断是否即将结束
--@timeId: 时间配置表 Id
--@thresholdDays: 阈值天数，默认 3
--@return: true 即将结束
--==============================--
function XTimeUtil.CheckEndingSoonByTimeId(timeId, thresholdDays)
    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    return XTimeUtil.CheckEndingSoon(leftTime, thresholdDays)
end

-- ============================================================
-- 5. 活动专用：结束红点判断（时间 + 完成条件）
-- ============================================================

--==============================--
--desc: 判断活动是否需要显示"即将结束"提示
-- 条件：剩余时间 ≤ 阈值天数 且 完成条件未达成
--@leftTime: 剩余秒数
--@isConditionMet: 完成条件是否已达成
--@thresholdDays: 阈值天数，默认 3
--@return: needShow, leftTime
--==============================--
function XTimeUtil.CheckEndingSoonRedDot(leftTime, isConditionMet, thresholdDays)
    thresholdDays = thresholdDays or DEFAULT_ENDING_SOON_DAYS
    -- 条件已达成 → 不显示
    if isConditionMet then
        return false, leftTime
    end
    -- 已过期 → 不显示
    if XTimeUtil.IsExpired(leftTime) then
        return false, leftTime
    end
    -- 剩余时间 ≤ 阈值 → 显示
    local isEndingSoon = leftTime <= thresholdDays * SEC_PER_DAY
    return isEndingSoon, leftTime
end

--==============================--
--desc: 通过 TimeId 判断活动"即将结束"红点
--@timeId: 时间配置表 Id
--@isConditionMet: 完成条件是否已达成
--@thresholdDays: 阈值天数，默认 3
--@return: needShow, leftTime
--==============================--
function XTimeUtil.CheckEndingSoonRedDotByTimeId(timeId, isConditionMet, thresholdDays)
    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    return XTimeUtil.CheckEndingSoonRedDot(leftTime, isConditionMet, thresholdDays)
end

-- ============================================================
-- 6. 便捷方法：获取并格式化时间文本
-- ============================================================

--==============================--
--desc: 获取结束时间的格式化文本，已过期返回"已结束"
-- 用于 ActivityCenter 等需要显示活动结束倒计时的场景
--@leftTime: 剩余秒数
--@return: "3天5小时" / "已结束"
--==============================--
function XTimeUtil.GetEndingSoonText(leftTime)
    if XTimeUtil.IsExpired(leftTime) then
        return XUiHelper.GetText("ActivityMainLineEnd")
    end
    return XTimeUtil.FormatDuration(leftTime, XTimeUtil.DurationStyle.Countdown)
end

--==============================--
--desc: 通过 TimeId 获取结束时间的格式化文本
--@timeId: 时间配置表 Id
--@return: "3天5小时" / "已结束"
--==============================--
function XTimeUtil.GetEndingSoonTextByTimeId(timeId)
    local leftTime = XTimeUtil.GetLeftTimeByTimeId(timeId)
    return XTimeUtil.GetEndingSoonText(leftTime)
end