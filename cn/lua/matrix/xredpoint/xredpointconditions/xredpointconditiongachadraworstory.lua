-- 皮肤卡池通用红点：现有票数足够单抽（且未达上限），或存在未查看/未完成的剧情关。
local XRedPointConditionGachaDrawOrStory = {}

-- UiMain 的 RedPointConditions 不传参数，沿用冰毛入口的跳转配置取卡池。
local GACHA_ALPHA700_ACTIVITY_BTN_ID = 31

local function GetConfiguredGacha()
    local activityBtn = XMVCA.XUiMain:GetActivityBtnConfigById(GACHA_ALPHA700_ACTIVITY_BTN_ID)
    if activityBtn then
        return XDataCenter.GachaManager.GetGachaConfigBySkipId(activityBtn.SkipId)
    end
end

local function GetGachaConfig(gachaId)
    if gachaId == nil then
        return GetConfiguredGacha()
    end
    local id = tonumber(gachaId)
    if not id then return nil, nil end
    local gachas = XGachaConfigs.GetGachas()
    return gachas and gachas[id] or nil, id
end

-- 抽卡红点：现有票数足够单抽，且未达到本池次数上限。
local function CheckDrawRedPoint(config, gachaId)
    if not XDataCenter.GachaManager.CheckGachaIsOpenById(gachaId) then return false end
    local exchange = XGachaConfigs.GetGachaItemExchangeCfgById(config.ExchangeId)
    local count = config.BtnGachaCount and config.BtnGachaCount[1]
    if not exchange or not count then return false end
    if count <= 0 or config.ConsumeCount <= 0 then return false end
    local totalTimes = XDataCenter.GachaManager.GetTotalGachaTimes(gachaId)
    if totalTimes + count > exchange.TotalBuyCountMax then return false end
    return XDataCenter.ItemManager.GetCount(config.ConsumeId) >= config.ConsumeCount * count
end

function XRedPointConditionGachaDrawOrStory.GetSubEvents()
    local events = {
        XRedPointEventElement.New(XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH),
    }
    -- GetSubEvents 没有卡池入参，按卡池表里的消耗道具去重订阅；Check 仍按各入口传入的卡池判断。
    local consumeIds = {}
    for _, gacha in pairs(XGachaConfigs.GetGachas()) do
        local consumeId = gacha.ConsumeId
        if XTool.IsNumberValid(consumeId) and not consumeIds[consumeId] then
            consumeIds[consumeId] = true
            events[#events + 1] = XRedPointEventElement.New(XEventId.EVENT_ITEM_COUNT_UPDATE_PREFIX .. consumeId)
        end
    end
    return events
end

function XRedPointConditionGachaDrawOrStory.Check(gachaId)
    local config, id = GetGachaConfig(gachaId)
    if not config then return false end
    return CheckDrawRedPoint(config, id) or XDataCenter.GachaManager.CheckGachaStoryRedPoint(id)
end

return XRedPointConditionGachaDrawOrStory
