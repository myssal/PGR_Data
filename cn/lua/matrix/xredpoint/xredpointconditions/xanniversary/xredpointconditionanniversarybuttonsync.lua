---七周年按钮红点的事件源条件：判定恒 false，只负责把「按钮开放态」与「数据变化」的事件桥接到子节点
---按钮是否开放由等级 / 时间 / 活动数据决定，这些变化自身不派发红点事件，
---节点值会一直停在登录时算出的旧缓存（进面板页签不亮、点进页签才亮），故用本条件把这些事件挂上
local Events = nil

local XRedPointConditionAnniversaryButtonSync = {}

---@return XRedPointEventElement[]
function XRedPointConditionAnniversaryButtonSync.GetSubEvents()
    Events = Events or {
        XRedPointEventElement.New(XEventId.EVENT_PLAYER_LEVEL_CHANGE),        -- 等级到点开放
        XRedPointEventElement.New(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE),  -- 一次性红点数据下发
        XRedPointEventElement.New(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH),-- 每日五点刷新（时间型开放）
        XRedPointEventElement.New(XEventId.EVENT_SUMMER_SIGNIN_UPDATE),       -- 夏日签到数据变化
        XRedPointEventElement.New(XEventId.EVENT_ACTIVITY_INFO_UPDATE),       -- 活动数据推送（开放时间变化）
        XRedPointEventElement.New(XEventId.EVENT_RECALL_OPEN_STATUS_UPDATE),
    }
    return Events
end

---@return boolean
function XRedPointConditionAnniversaryButtonSync.Check()
    return false
end

return XRedPointConditionAnniversaryButtonSync
