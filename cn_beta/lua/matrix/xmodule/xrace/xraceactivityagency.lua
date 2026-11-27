---@class XRaceActivityAgency : XAgency
---@field _MainAgency XRaceAgency
local XRaceActivityAgency = XClass(XAgency, "XRaceActivityAgency")

function XRaceActivityAgency:OnRelease()
    self._EntryShopReadyId = nil
end

---@return number, number, number 完成数、可见任务总数、任务TimeId
function XRaceActivityAgency:GetEntryTaskProgress()
    local config = self._MainAgency:GetCurrentConfig()
    if not config then
        return 0, 0, 0
    end
    local tasks = XDataCenter.TaskManager.GetTimeLimitTaskListByGroupId(config.TaskTimeLimitId, false)
    local states = XDataCenter.TaskManager.TaskState
    local done = 0
    for _, task in ipairs(tasks) do
        if task.State == states.Achieved or task.State == states.Finish then
            done = done + 1
        end
    end
    return done, #tasks, XTaskConfig.GetTimeLimitTaskTimeId(config.TaskTimeLimitId)
end

function XRaceActivityAgency:RequestEntryShopInfo(callback)
    local config = self._MainAgency:GetCurrentConfig()
    if not config or not XTool.IsNumberValid(config.ShopId) then
        return
    end
    local shopId = config.ShopId
    XShopManager.RequestShopValidInfo({ shopId }, function()
        XShopManager.GetShopInfoList({ shopId }, function()
            self._EntryShopReadyId = shopId
            if callback then
                callback()
            end
        end, XShopManager.ActivityShopType.RaceShop)
    end)
end

---@return boolean, string|nil, number|nil 开放状态、名称、关闭时间戳
function XRaceActivityAgency:GetEntryShopInfo()
    local config = self._MainAgency:GetCurrentConfig()
    if not config or self._EntryShopReadyId ~= config.ShopId then
        return false, nil, nil
    end
    local shopId = config.ShopId
    local timeInfo = XShopManager.GetShopTimeInfo(shopId)
    local endTime = timeInfo and timeInfo.ClosedLeftTime
    if endTime then
        endTime = XTime.GetServerNowTimestamp() + endTime
    end
    return XShopManager.IsShopOpen(shopId), XShopManager.GetShopName(shopId), endTime
end

return XRaceActivityAgency
