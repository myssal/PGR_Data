local tableInsert = table.insert
local tableSort = table.sort

XChatConfigs = XChatConfigs or {}

local TABLE_EMOJI_CONFIG_PATH = "Share/Chat/Emoji.tab"
local TABLE_EMOJI_PACK_PATH = "Share/Chat/EmojiPack.tab"
local TABLE_EFFECT_CONFIG_PATH = "Client/Chat/KeywordEffect.tab"
local TABLE_REPEAT_CHAT_FORBID_PATH = "Client/Chat/RepeatChatForbid.tab"
local TABLE_CHAT_BOARD_PATH = "Share/Chat/ChatBoard.tab"
local TABLE_CHAT_ACTIVITY_CHANNEL_PATH = "Share/Chat/ChatActivityChannel.tab"

local EmojiTemplates = {}
local EmojiPackTemplates = {}
local EffectTemplates = {}
local RepeatChatForbidCfg = {}
local ChatBoard = {}
local ChatActivityChannel = {}
--按分组聚合的活动频道配置，首次访问时构建
local ChatActivityChannelGroups = nil
XChatConfigs.KEY_LAST_READ_CHAT_TIME = "KEY_LAST_READ_CHAT_TIME_"

XChatConfigs.DefaultChatBoardId = 25000001

-- 表情类型 ： 1-普通表情 2-动态表情
XChatConfigs.EmojiType = {
    Normal = 1,
    Dynamic = 2,
}

function XChatConfigs:Init()
    EmojiTemplates = XTableManager.ReadByIntKey(TABLE_EMOJI_CONFIG_PATH, XTable.XTableEmoji, "Id")
    EmojiPackTemplates = XTableManager.ReadByIntKey(TABLE_EMOJI_PACK_PATH, XTable.XTableEmojiPack, "Id")
    EffectTemplates = XTableManager.ReadByIntKey(TABLE_EFFECT_CONFIG_PATH, XTable.XTableChatEffect, "Id")
    RepeatChatForbidCfg = XTableManager.ReadByIntKey(TABLE_REPEAT_CHAT_FORBID_PATH, XTable.XTableRepeatChatForbid, "Id")
    ChatBoard = XTableManager.ReadByIntKey(TABLE_CHAT_BOARD_PATH, XTable.XTableChatBoard, "Id")
    ChatActivityChannel = XTableManager.ReadByStringKey(TABLE_CHAT_ACTIVITY_CHANNEL_PATH, XTable.XTableChatActivityChannel, "Id")
    ChatActivityChannelGroups = nil
end

--这里这里用于传出完整配置条目，外部谨允许局部域生命周期内使用，不允许持有！！！！
function XChatConfigs.GetEmojiConfigById(emojiId)
    if not EmojiTemplates[emojiId] then
        XLog.Error("没有找到相关配置，请检查配置表：>>>>", TABLE_EMOJI_CONFIG_PATH)
        return {}
    end
    return EmojiTemplates[emojiId]
end

function XChatConfigs.GetEmojiIcon(emojiId)
    emojiId = tonumber(emojiId)
    emojiId = emojiId or 0
    local cfg = EmojiTemplates[emojiId]
    if cfg == nil then
        return nil
    end
    return cfg.Path
end

-- 获取表情类型
function XChatConfigs.GetEmojiType(emojiId)
    emojiId = tonumber(emojiId)
    emojiId = emojiId or 0
    local cfg = EmojiTemplates[emojiId]
    if cfg == nil then
        return nil
    end
    return cfg.Type
end

-- 获取动态表情资源
function XChatConfigs.GetEmojiGIFAsset(emojiId)
    emojiId = tonumber(emojiId)
    emojiId = emojiId or 0
    local cfg = EmojiTemplates[emojiId]
    if cfg == nil then
        return nil
    end
    return cfg.GIFAsset
end

function XChatConfigs.GetEmojiQuality()
    return 1
end

function XChatConfigs.GetEmojiName(emojiId)
    if not EmojiTemplates[emojiId] then
        return ""
    end

    return EmojiTemplates[emojiId].Name
end

function XChatConfigs.GetEmojiDescription(emojiId)
    if not EmojiTemplates[emojiId] then
        return ""
    end

    return EmojiTemplates[emojiId].Description
end

function XChatConfigs.GetEmojiWorldDesc(emojiId)
    if not EmojiTemplates[emojiId] then
        return ""
    end

    return EmojiTemplates[emojiId].WorldDesc
end

function XChatConfigs.GetEmojiBigIcon(emojiId)
    if not EmojiTemplates[emojiId] then
        return ""
    end

    return EmojiTemplates[emojiId].BigIcon
end

function XChatConfigs.GetEmojiPackId(emojiId)
    if not EmojiTemplates[emojiId] then
        return 0
    end

    return EmojiTemplates[emojiId].PackageId or 0
end

function XChatConfigs.GetEmojiConnotationDesc(emojiId)
    if not EmojiTemplates[emojiId] then
        return ''
    end

    return EmojiTemplates[emojiId].ConnotationDesc or ''
end

function XChatConfigs.GetEffectTemplates()
    return EffectTemplates
end

function XChatConfigs.GetRepeatChatForbidCalculateTime()
    return RepeatChatForbidCfg[1].CalculateTime
end

function XChatConfigs.GetRepeatChatForbidRepeatCount()
    return RepeatChatForbidCfg[1].RepeatCount
end

function XChatConfigs.GetRepeatChatForbidStringFilter()
    return RepeatChatForbidCfg[1].StringFilter or {}
end

function XChatConfigs.GetEmojiPackConfigs()
    return EmojiPackTemplates
end

function XChatConfigs.GetEmojiPackCfgById(packId, noTips)
    local cfg = EmojiPackTemplates[packId]
    if not cfg then
        if not noTips then
            XLog.ErrorTableDataNotFound(
                "GetEmojiPackCfgById",
                "表情包",
                TABLE_EMOJI_PACK_PATH,
                "Id",
                tostring(packId)
            )
        end
        return nil
    end
    return EmojiPackTemplates[packId]
end

---@return XTableChatBoard
function XChatConfigs.GetChatBoardCfgById(id)
    local cfg = ChatBoard[id]

    if not cfg then
        XLog.ErrorTableDataNotFound('XChatConfigs.GetChatBoardCfgById', 'ChatBoardCfg', TABLE_CHAT_BOARD_PATH, 'id', id)
        return nil
    else
        return cfg
    end
end

function XChatConfigs.GetChatBoardCfg()
    return ChatBoard
end

--活动聊天频道：Id为字符串，同一活动的多个频道共用一个GroupId，玩家在同一分组内同时只能订阅一个频道

---@return XTableChatActivityChannel|nil
function XChatConfigs.GetActivityChannelConfig(id)
    if string.IsNilOrEmpty(id) or not ChatActivityChannel then
        return nil
    end
    return ChatActivityChannel[id]
end

---按GroupId聚合全部活动频道配置，不过滤开放时间
---@return table<number, XTableChatActivityChannel[]>
function XChatConfigs.GetActivityChannelGroups()
    if ChatActivityChannelGroups then
        return ChatActivityChannelGroups
    end

    ChatActivityChannelGroups = {}
    for _, config in pairs(ChatActivityChannel or {}) do
        local channels = ChatActivityChannelGroups[config.GroupId]
        if not channels then
            channels = {}
            ChatActivityChannelGroups[config.GroupId] = channels
        end
        tableInsert(channels, config)
    end
    --同组内按Id排序，保证子频道选单顺序稳定
    for _, channels in pairs(ChatActivityChannelGroups) do
        tableSort(channels, function(a, b)
            return a.Id < b.Id
        end)
    end
    return ChatActivityChannelGroups
end

---频道是否在开放时间内。TimeId到期后服务器会把订阅者移出频道
function XChatConfigs.CheckActivityChannelOpen(id)
    local config = XChatConfigs.GetActivityChannelConfig(id)
    if not config then
        return false
    end
    return XFunctionManager.CheckInTimeByTimeId(config.TimeId)
end

---取某个分组下当前开放的频道配置，用于构建子频道选单
---@return XTableChatActivityChannel[]
function XChatConfigs.GetOpenActivityChannels(groupId)
    local result = {}
    local channels = XChatConfigs.GetActivityChannelGroups()[groupId]
    if not channels then
        return result
    end
    for _, config in ipairs(channels) do
        if XFunctionManager.CheckInTimeByTimeId(config.TimeId) then
            tableInsert(result, config)
        end
    end
    return result
end

---取当前存在开放频道的全部分组Id，Align按此逐组对齐订阅状态
---@return number[]
function XChatConfigs.GetOpenActivityChannelGroupIds()
    local result = {}
    for groupId, channels in pairs(XChatConfigs.GetActivityChannelGroups()) do
        for _, config in ipairs(channels) do
            if XFunctionManager.CheckInTimeByTimeId(config.TimeId) then
                tableInsert(result, groupId)
                break
            end
        end
    end
    tableSort(result)
    return result
end

---是否存在任意开放的活动频道，决定活动页签是否可用
function XChatConfigs.CheckHasOpenActivityChannel()
    for _, config in pairs(ChatActivityChannel or {}) do
        if XFunctionManager.CheckInTimeByTimeId(config.TimeId) then
            return true
        end
    end
    return false
end
