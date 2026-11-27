---@class XUiMainLineBWDetailStory : XLuaUi
---@field private _Control XMainLineBWControl
---@field StageId number 当前剧情关卡Id
---@field ChapterId number 调用方指定的章节Id
---@field TxtName UnityEngine.UI.Text 关卡标题
---@field TxtDesc UnityEngine.UI.Text 关卡描述
---@field ClearTag UnityEngine.Component 通关标记
---@field PanelMovie UnityEngine.Component 剧情图片面板
---@field PanelCG UnityEngine.Component CG图片面板
---@field RImgMovie UnityEngine.UI.RawImage 剧情详情图片
---@field RImgCG UnityEngine.UI.RawImage CG详情图片
local XLuaUiDramaNavigator = require("XCommon/XLuaUiDramaNavigator")

local XUiMainLineBWDetailStory = XLuaUiManager.Register(XLuaUi, "UiMainLineBWDetailStory")

function XUiMainLineBWDetailStory:OnAwake()
    self:RegisterUiEvents()
end

---记录剧情详情的关卡与章节参数。
---@param stageId number 当前关卡Id
---@param chapterId number 所属章节Id
function XUiMainLineBWDetailStory:OnStart(stageId, chapterId)
    self.StageId = stageId
    self.ChapterId = chapterId
end

function XUiMainLineBWDetailStory:OnEnable()
    self.Super.OnEnable(self)
    self:Refresh()
end

function XUiMainLineBWDetailStory:OnDisable()
    self.Super.OnDisable(self)
end

function XUiMainLineBWDetailStory:RegisterUiEvents()
    self:RegisterClickEvent(self.BtnClose, self.OnBtnCloseClick)
    self:RegisterClickEvent(self.BtnPlay, self.OnBtnPlayClick)
end

function XUiMainLineBWDetailStory:OnBtnCloseClick()
    self:Close()
end

function XUiMainLineBWDetailStory:OnBtnPlayClick()
    local stageId = self.StageId
    local stageConfig = self._Control.StageControl:GetStageConfig(stageId)
    local detailType = stageConfig.StageDetailType
    local beginStoryId = self._Control.StageControl:GetBeginStoryId(stageId)
    local videoId = self._Control.StageControl:GetStageVideoId(stageId)

    -- 需要先设置性别
    if not XPlayer.IsSetGender() then
        XPlayer.TipsSetGender("SetGenderTips")
        return
    end

    if self._Control.StageControl:IsStagePassed(stageId) then
        self:Close()
        self:PlayStory(detailType, beginStoryId, videoId)
    else
        XMVCA.XMainLineBW:RequestCompleteStoryStage(stageId, function()
            self:Close()
            self:PlayStory(detailType, beginStoryId, videoId)
        end)
    end
end

function XUiMainLineBWDetailStory:PlayStory(detailType, beginStoryId, videoId)
    local stageDetailType = XMVCA.XMainLineBW.EnumConst.STAGE_DETAIL_TYPE
    if detailType == stageDetailType.MOVIE then
        XLuaUiDramaNavigator.Open(beginStoryId, nil, 0, self.StageId)
    elseif detailType == stageDetailType.CG then
        XMVCA.XSubPackage:CheckStageIdListResIdListDownloadComplete({self.StageId}, function ()
            CsXUiManager.Instance:ReleaseAll(CsXUiType.Normal)
            XLuaVideoManager.PlayUiVideo(videoId, function()
                CsXUiManager.Instance:RevertAll()
            end)
        end)
    end
end

---刷新关卡文字、通关标记和当前剧情类型的图片。
function XUiMainLineBWDetailStory:Refresh()
    local stageCfg = self._Control.StageControl:GetStageConfig(self.StageId)
    local commonStageCfg = self._Control.StageControl:GetCommonStageConfig(self.StageId)
    local detailType = stageCfg.StageDetailType
    local stageDetailType = XMVCA.XMainLineBW.EnumConst.STAGE_DETAIL_TYPE
    local isMovie = detailType == stageDetailType.MOVIE
    local isCG = detailType == stageDetailType.CG

    local stageName = self._Control.StageControl:GetStageChapterName(self.StageId)
    self.TxtName.text = stageName
    self.TxtDesc.text = commonStageCfg.Description
    local isStagePassed = self._Control.StageControl:IsStagePassed(self.StageId)
    self.ClearTag.gameObject:SetActiveEx(isStagePassed)

    -- 故事图
    self.PanelMovie.gameObject:SetActiveEx(isMovie)
    self.PanelCG.gameObject:SetActiveEx(isCG)
    if isMovie then
        self.RImgMovie:SetRawImage(commonStageCfg.StoryIcon)
    elseif isCG then
        self.RImgCG:SetRawImage(commonStageCfg.StoryIcon)
    end
end

return XUiMainLineBWDetailStory
