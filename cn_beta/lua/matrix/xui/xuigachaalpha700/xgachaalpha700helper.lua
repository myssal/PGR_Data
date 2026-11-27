-- 活动中心 Entry/红点与卡池 Main/StageLine 共用的数据查询，不直接操作UI。
local XGachaAlpha700Helper = {}

-- 从活动中心行的 SkipTo 反查对应卡池，不在界面代码里写死测试池54。
function XGachaAlpha700Helper.GetConfigByActivity(config)
    local skip = config and XFunctionConfig.GetSkipFuncCfg(config.SkipTo)
    local id = skip and skip.CustomParams and skip.CustomParams[1]
    local gacha = id and XGachaConfigs.GetGachas()[id]
    return gacha, id
end

-- 卡池主界面剧情入口的 A/B 进度：仅统计剧情关。
function XGachaAlpha700Helper.GetStoryProgress(gachaId)
    local config = XGachaConfigs.GetGachas()[gachaId]
    local chapter = config and XFestivalActivityConfig.GetFestivalsTemplates()[config.FestivalActivityId]
    local finished, total = 0, 0
    for _, stageId in ipairs(chapter and chapter.StageId or {}) do
        local stageConfig = XDataCenter.FubenManager.GetStageCfg(stageId)
        if stageConfig.StageType == XDataCenter.FubenFestivalActivityManager.StageStory then
            total = total + 1
            if XDataCenter.FubenManager.GetStageInfo(stageId).Passed then
                finished = finished + 1
            end
        end
    end
    return finished, total
end

function XGachaAlpha700Helper.GetStoryReadKey(gachaId)
    return "GachaAlpha700Story_" .. XPlayer.Id .. "_" .. gachaId
end

-- 进入 StageLine 后记为当日已查看，清除剧情入口及外层活动中心的剧情红点。
function XGachaAlpha700Helper.MarkStoryRead(gachaId)
    XSaveTool.SaveData(XGachaAlpha700Helper.GetStoryReadKey(gachaId), XTime.GetSeverTomorrowFreshTime())
end

-- 剧情入口红点：当日未查看，且存在已开放、未完成的剧情关。
function XGachaAlpha700Helper.CheckStoryRedPoint(gachaId)
    if not XDataCenter.GachaManager.CheckGachaIsOpenById(gachaId) then return false end
    local readUntil = XSaveTool.GetData(XGachaAlpha700Helper.GetStoryReadKey(gachaId))
    if readUntil and XTime.GetServerNowTimestamp() < readUntil then return false end
    local config = XGachaConfigs.GetGachas()[gachaId]
    local chapter = config and XFestivalActivityConfig.GetFestivalsTemplates()[config.FestivalActivityId]
    if not chapter or not XDataCenter.FubenFestivalActivityManager.IsFestivalInActivity(chapter.Id) then return false end
    for _, stageId in ipairs(chapter.StageId) do
        local cfg = XDataCenter.FubenManager.GetStageCfg(stageId)
        local stage = XDataCenter.FubenFestivalActivityManager.GetFestivalStageByFestivalIdAndStageId(chapter.Id, stageId)
        if cfg.StageType == XDataCenter.FubenFestivalActivityManager.StageStory and stage
            and stage:GetCanOpen() and not stage:GetIsPass() then
            return true
        end
    end
    return false
end

-- 抽卡红点：现有票数足够单抽，且未达到本池次数上限。
function XGachaAlpha700Helper.CheckDrawRedPoint(gachaId)
    local config = XGachaConfigs.GetGachas()[gachaId]
    if not config or not XDataCenter.GachaManager.CheckGachaIsOpenById(gachaId) then return false end
    local exchange = XGachaConfigs.GetGachaItemExchangeCfgById(config.ExchangeId)
    local count = config.BtnGachaCount[1]
    if not exchange or not count then return false end
    if count <= 0 or config.ConsumeCount <= 0 then return false end
    local totalTimes = XDataCenter.GachaManager.GetTotalGachaTimes(gachaId)
    if totalTimes + count > exchange.TotalBuyCountMax then return false end
    return XDataCenter.ItemManager.GetCount(config.ConsumeId) >= config.ConsumeCount * count
end

return XGachaAlpha700Helper
