local XFubenActivityAgency = require("XModule/XBase/XFubenActivityAgency")
local XRedPointConditionConnectingLine = require("XRedPoint/XRedPointConditions/XRedPointConditionConnectingLine")

---@class XConnectingLineAgency : XAgency
---@field private _Model XConnectingLineModel
local XConnectingLineAgency = XClass(XFubenActivityAgency, "XConnectingLineAgency")
function XConnectingLineAgency:OnInit()
    --初始化一些变量
    self:RegisterActivityAgency()
end

function XConnectingLineAgency:InitRpc()
    --实现服务器事件注册
    --XRpc.XXX
    XRpc.NotifyConnectingLineData = Handler(self, self.NotifyConnectingLineData)
end

function XConnectingLineAgency:InitEvent()
    --实现跨Agency事件注册
    --self:AddAgencyEvent()
end

----------public start----------
function XConnectingLineAgency:IsShowRedPoint()
    self._Model:InitStage()
    return self._Model:IsNextStageCanChallenge4RedPoint()
            or self:IsChapterJustUnlock()
end

function XConnectingLineAgency:GetActivityId()
    return self._Model:GetActivityId()
end

function XConnectingLineAgency:GetGame()
    return self._Model:GetGame()
end

---指定活动的通关进度，省略活动Id时取当前活动。
---@param activityId number|nil
---@return number current
---@return number total
function XConnectingLineAgency:GetActivityStageProgress(activityId)
    activityId = activityId or self:GetActivityId()
    if self:GetActivityId() ~= activityId then
        return 0, 0
    end
    local model = self._Model
    model:InitStage()
    local stageList = model:GetStageList()
    local currentStageId = model:GetCurrentStageId()
    for index, stageConfig in ipairs(stageList) do
        if stageConfig.Id == currentStageId then
            -- 顺序推进：前面已完成 index - 1 关；当前关已完成或已领奖时也计入。
            local status = model:GetStatus()
            local isComplete = status == XEnumConst.CONNECTING_LINE.STAGE_STATUS.COMPLETE
                or status == XEnumConst.CONNECTING_LINE.STAGE_STATUS.REWARD
            return isComplete and index or index - 1, #stageList
        end
    end
    return 0, #stageList
end
----------public end----------

----------private start----------

function XConnectingLineAgency:NotifyConnectingLineData(data)
    self._Model:SetDataFromServer(data.ConnectingLineData)
end
----------private end----------

function XConnectingLineAgency:ExCheckIsShowRedPoint()
    return XRedPointConditionConnectingLine.Check()
end

function XConnectingLineAgency:ExCheckInTime()
    return self._Model:IsActivityOpen()
end

function XConnectingLineAgency:IsChapterJustUnlock()
    local chapterList = self._Model:GetChapterList()
    for i = 1, #chapterList do
        local config = chapterList[i]
        local chapterId = config.Id
        if chapterId then
            if self._Model:IsChapterUnlock(chapterId) then
                local timeId = self._Model:GetChapterTimeId(chapterId)
                if XFunctionManager.CheckInTimeByTimeId(timeId, true) then
                    if self._Model:IsChapterJustUnlock(chapterId) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function XConnectingLineAgency:GetItemId()
    return self._Model:GetCoinItemId()
end

return XConnectingLineAgency