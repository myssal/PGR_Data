local XChapterViewModel = require("XEntity/XFuben/XChapterViewModel")
local XMainLineBWEnumConst = require("XModule/XMainLineBW/XMainLineBWEnumConst")

---@class XMainLineBWMain : XChapterViewModel
---@field Id number
---@field Config XTableBigWorldMainlineMain
---@field _MainModel XMainLineBWModel
local XMainLineBWMain = XClass(XChapterViewModel, "XMainLineBWMain")

---@param config XTableBigWorldMainlineMain
---@param mainModel XMainLineBWModel
function XMainLineBWMain:Ctor(config, mainModel)
    self.Id = config.Id
    self.Config = config
    self._MainModel = mainModel
end

function XMainLineBWMain:Release()
    self.Id = nil
    self.Config = nil
    self._MainModel = nil
end

function XMainLineBWMain:GetId()
    return self.Id
end

function XMainLineBWMain:GetConfig()
    return self.Config
end

--- 是否为主线章节，外篇不属于主线。
---@return boolean
function XMainLineBWMain:IsMainLine()
    return self.Config.StoryType == XMainLineBWEnumConst.STORY_TYPE.MAINLINE
end

function XMainLineBWMain:GetIcon()
    return self.Config.Icon
end

function XMainLineBWMain:GetAchievementIcon()
    if self.Config.AchievementRewardId == 0 then
        return nil
    end
    local config = self._MainModel.ConfigModel:GetAchievementRewardConfig(self.Config.AchievementRewardId)
    return config and config.ChapterIcon or nil
end

function XMainLineBWMain:GetAchievementIconLock()
    if self.Config.AchievementRewardId == 0 then
        return nil
    end
    local config = self._MainModel.ConfigModel:GetAchievementRewardConfig(self.Config.AchievementRewardId)
    return config and config.ChapterIconLock or nil
end

function XMainLineBWMain:IsAchievementUnlock()
    local current, maximum = self._MainModel.QueryModel:GetMainAchievementProgress(self.Id)
    return maximum > 0 and current >= maximum
end

--- 返回统一时间轴展示当前主线所需的身份数据。
---@return { MainId: number, GroupId: number, OrderId: number } extraData
function XMainLineBWMain:GetExtralData()
    return {
        MainId = self.Config.Id,
        GroupId = self.Config.GroupId,
        OrderId = self.Config.OrderId,
    }
end

function XMainLineBWMain:GetExtralName()
    return self.Config.Title
end

function XMainLineBWMain:GetName()
    return self.Config.Name
end

function XMainLineBWMain:GetNameFontSize()
    return self.Config.NameFontSize
end

--- 返回当前主线已完成关卡数与关卡总数。
---@return number current
---@return number maximum
function XMainLineBWMain:GetCurrentAndMaxProgress()
    return self._MainModel.QueryModel:GetMainProgress(self.Id)
end

function XMainLineBWMain:CheckHasNewTag()
    return self._MainModel.QueryModel:HasMainNewTag(self.Id)
end

--- 根据子章节活动时间显示限时开放标签，不改变章节解锁条件。
---@return boolean
function XMainLineBWMain:CheckHasTimeLimitTag()
    return self._MainModel.QueryModel:HasMainTimeLimitTag(self.Id)
end

function XMainLineBWMain:GetIsLocked()
    if not XMVCA.XSubPackage:CheckSubpackageDownloadByFunctionType(XFunctionManager.FunctionName.MainLine, self.Id) then
        return true
    end
    local isUnlocked = self._MainModel.QueryModel:IsMainUnlocked(self.Id)
    return not isUnlocked
end

--- 返回主线未解锁或资源未下载时的提示文案。
---@return string tips
function XMainLineBWMain:GetLockTip()
    if not XMVCA.XSubPackage:CheckSubpackageDownloadByFunctionType(XFunctionManager.FunctionName.MainLine, self.Id) then
        return XUiHelper.GetText("NecessaryResourcesNotDownloaded")
    end
    local _, tips = self._MainModel.QueryModel:IsMainUnlocked(self.Id)
    return tips
end

function XMainLineBWMain:CheckIsPassed()
    return self._MainModel.QueryModel:IsMainPassed(self.Id)
end

function XMainLineBWMain:CheckHasRedPoint()
    return self._MainModel.QueryModel:HasMainRedPoint(self.Id)
end

function XMainLineBWMain:IsShowEffect()
    return self:IsAchievementUnlock()
end

--- 兼容统一主线入口：返回 ChapterIds 首项（难度包装的首项或模式包装的剧情章节）下一关排序号。
---@return number orderId
function XMainLineBWMain:GetNormalChapterNextStageOrderId()
    local chapterId = self.Config.ChapterIds[1]
    if not chapterId then
        return 0
    end
    local stageId = self._MainModel.QueryModel:GetChapterRecommendedStageId(chapterId)
    if stageId == 0 then
        return 0
    end
    return self._MainModel.ConfigModel:GetCommonStageConfig(stageId).OrderId
end

---@return string|nil progress
---@return string|nil difficulty
function XMainLineBWMain:GetUiMainProgress()
    return self._MainModel.QueryModel:GetMainUiProgress(self.Id)
end

--- 打开当前主线的章节页面。
function XMainLineBWMain:OnOpenChapterUi()
    XMVCA.XMainLineBW:OpenChapterUi(self.Id)
end

return XMainLineBWMain
