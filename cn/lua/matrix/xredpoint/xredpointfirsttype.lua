---First 首亮时间戳比对维度
---调用方：local RedPointFirstType = require("XRedPoint/XRedPointFirstType")
local RedPointFirstType = {
    Once = 1,           -- 存过时间戳就不亮
    Daily = 2,          -- 今天未点击过才亮
    Weekly = 3,         -- 本周未点击过才亮
    ActivityCycle = 4,  -- 活动 startTime 之后未点击过才亮（活动重开重亮）
}

return RedPointFirstType
