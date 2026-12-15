---@class XMainLineBWStageNodeTaskUi
---@field RImgNormal CS.UnityEngine.UI.RawImage
---@field RImgNormalComplete CS.UnityEngine.UI.RawImage

---@class XMainLineBWStageNodeTimeScoreUi
---@field RImgScoreIcon CS.UnityEngine.UI.RawImage

---@class XUiMainLineBWGridStageNode : XUiNode
---@field private _Control XMainLineBWControl
---@field ParentGo CS.UnityEngine.Transform
---@field PanelLongStory CS.UnityEngine.Transform|nil
---@field PanelTask UiObject|nil 超难关绑定的任务面板
---@field PanelTimeScore UiObject|nil 超难关绑定的时间评分面板
---@field PanelKillParent CS.UnityEngine.Transform|nil 通关标记挂点，超难关使用时间评分替代
---@field private _IsChallengeStage boolean 当前节点入口关卡是否为超难关，初始化后固定
---@field private _TaskUi XMainLineBWStageNodeTaskUi|nil 首次刷新超难关时绑定的任务图片引用
---@field private _TimeScoreUi XMainLineBWStageNodeTimeScoreUi|nil 首次刷新超难关时绑定的评分图片引用
local XUiMainLineBWGridStageNode = XClass(XUiNode, "XUiMainLineBWGridStageNode")

--- 初始化章节地图中的单个关卡节点及其子预制体缓存。
---@param stageNodeData XMainLineBWStageNodeData 关卡节点展示数据
---@param mainId number 所属主线标识
---@param parentGo CS.UnityEngine.Transform 关卡节点父节点
---@param lineGo CS.UnityEngine.Transform|nil 与上一节点连接的线节点
---@param uiName string 关卡节点所属 UI 名称
function XUiMainLineBWGridStageNode:OnStart(stageNodeData, mainId, parentGo, lineGo, uiName)
    self.StageNodeData = stageNodeData
    self.EntryStageId = stageNodeData.EntryStageId
    self.MainId = mainId
    self.ParentGo = parentGo
    self.LineGo = lineGo
    self.UiName = uiName
    self.SubPrefabs = {}
    self._IsChallengeStage = XMVCA.XMainLineBW:IsChallengeStage(self.EntryStageId)
    self._TaskUi = nil
    self._TimeScoreUi = nil

    self:InitViewCenterEffect()
    self:RegisterUiEvents()
end

--- 释放节点数据及子面板引用。
function XUiMainLineBWGridStageNode:OnDestroy()
    self.StageNodeData = nil
    self.EntryStageId = nil
    self.ParentGo = nil
    self.LineGo = nil
    self.SubPrefabs = nil
    self.AchieveUiObjs = nil
    self._TaskUi = nil
    self._TimeScoreUi = nil
end

function XUiMainLineBWGridStageNode:RegisterUiEvents()
    XUiHelper.RegisterClickEvent(self, self.BtnStage, self.OnBtnStageClick)
end

function XUiMainLineBWGridStageNode:OnBtnStageClick()
    self.Parent:OnStageNodeClick(self.StageNodeData)
end

--- 刷新节点内容与关卡状态。
function XUiMainLineBWGridStageNode:Refresh()
    local isShow = self:IsShow()
    local isPass = self:IsPass()

    self.ParentGo.gameObject:SetActiveEx(isShow)
    if self.LineGo then
        self.LineGo.gameObject:SetActiveEx(isShow)
    end

    if not isShow then
        self:Close()
        return
    end
    self:Open()

    local isUnlock = self:IsUnlock()
    local isCur = isUnlock and not isPass

    self:RefreshInfo()
    self:RefreshAchievements()
    self:RefreshLock(isUnlock)
    self:RefreshLongStory()
    self:RefreshChallengeTask()
    self:RefreshTimeScore()
    self:ShowSubPrefab("PanelEffect", isCur)
    self:RefreshPassMark(isPass)
end

--- 超难关以时间评分替代通关标记，其他关卡沿用子预制体的加载与显隐规则。
---@param isPass boolean 当前关卡节点是否已通关
function XUiMainLineBWGridStageNode:RefreshPassMark(isPass)
    if self._IsChallengeStage then
        self.PanelKillParent.gameObject:SetActiveEx(false)
    end

    local isShowKill = isPass and not self._IsChallengeStage
    self:ShowSubPrefab("PanelKill", isShowKill)
end

--- 超难关首次刷新时绑定任务组件，再按第一个任务配对显示累计完成状态。
function XUiMainLineBWGridStageNode:RefreshChallengeTask()
    if not self._IsChallengeStage then
        return
    end

    if not self._TaskUi then
        self._TaskUi = {}
        XTool.InitUiObjectByInstance(self.PanelTask, self._TaskUi)
    end

    local config = self._Control.StageControl:GetChallengeRewardConfig(self.EntryStageId)
    local hasTask = false
    local isCompleted = false
    if config then
        local questId = config.ChallengeQuestIds[1]
        local objectiveId = config.ChallengeQuestObjectiveIds[1]
        hasTask = questId ~= nil and objectiveId ~= nil
        if hasTask then
            local stageData = self._Control.StageControl:GetStageData(self.EntryStageId)
            local completedTaskIds = stageData and stageData.CompletedChallengeTaskIds or table.empty
            local completedObjectiveIds = completedTaskIds[questId] or table.empty
            isCompleted = table.contains(completedObjectiveIds, objectiveId)
        end
    end

    local isIncomplete = hasTask and not isCompleted
    self.PanelTask.gameObject:SetActiveEx(hasTask)
    self._TaskUi.RImgNormal.gameObject:SetActiveEx(isIncomplete)
    self._TaskUi.RImgNormalComplete.gameObject:SetActiveEx(isCompleted)
end

--- 超难关首次刷新时绑定评分组件，有效历史毫秒记录决定面板显隐。
function XUiMainLineBWGridStageNode:RefreshTimeScore()
    if not self._IsChallengeStage then
        return
    end

    if not self._TimeScoreUi then
        self._TimeScoreUi = {}
        XTool.InitUiObjectByInstance(self.PanelTimeScore, self._TimeScoreUi)
    end

    local displayData = self._Control.StageControl:GetStageBestTimeScoreDisplay(self.EntryStageId)
    local hasPassTime = displayData ~= nil
    local ratingIcon = displayData and displayData.RatingIcon or ""
    local hasRating = ratingIcon ~= ""
    self.PanelTimeScore.gameObject:SetActiveEx(hasPassTime)
    self._TimeScoreUi.RImgScoreIcon.gameObject:SetActiveEx(hasRating)
    if hasRating then
        self._TimeScoreUi.RImgScoreIcon:SetRawImage(ratingIcon)
    end
end

--- 根据节点内关卡配置刷新长剧情标识。
function XUiMainLineBWGridStageNode:RefreshLongStory()
    local isLongStory = self._Control.StageControl:IsStageNodeLongStory(self.StageNodeData)
    self:ShowSubPrefab("PanelLongStory", isLongStory)
end

---刷新关卡信息，挑战章节的节点标题直接使用配置名称。
function XUiMainLineBWGridStageNode:RefreshInfo()
    local stagePrefab = self:LoadSubPrefab("PanelStageActive")
    local uiObj = stagePrefab:GetComponent("UiObject")

    local stageName
    local mainConfig = self._Control.ChapterControl:GetMainConfig(self.MainId)
    local chapterTitle = mainConfig.Title
    local stageCfg = self._Control.StageControl:GetStageConfig(self.EntryStageId)
    local commonStageCfg = self._Control.StageControl:GetCommonStageConfig(self.EntryStageId)
    local orderSuffix = stageCfg.OrderSuffix
    local detailType = stageCfg.StageDetailType
    local isChallengeChapter = XMVCA.XMainLineBW:IsStageInChallengeChapter(self.EntryStageId)
    if isChallengeChapter then
        stageName = commonStageCfg.Name
    elseif not string.IsNilOrEmpty(orderSuffix) then
        stageName = string.format("%s-%s%s %s", chapterTitle, commonStageCfg.OrderId, orderSuffix, commonStageCfg.Name)
    elseif detailType == XMVCA.XMainLineBW.EnumConst.STAGE_DETAIL_TYPE.FIGHT_BOSS then
        stageName = string.format("%s-%s\n<size=30>%s</size>", chapterTitle, commonStageCfg.OrderId, commonStageCfg.Name)
    else
        stageName = string.format("%s-%s %s", chapterTitle, commonStageCfg.OrderId, commonStageCfg.Name)
    end
    uiObj:GetObject("TxtName").text = stageName
    uiObj:GetObject("RImgIcon"):SetRawImage(commonStageCfg.Icon)

    -- 独立节点不显示组名，组合节点沿用预制体中的旧标题节点。
    local text = XUiHelper.TryGetComponent(self.ParentGo, "Text", "Text")
    if text then
        local groupName = self.StageNodeData.GroupName
        local isShowGroupName = not string.IsNilOrEmpty(groupName)
        text.gameObject:SetActiveEx(isShowGroupName)
        if isShowGroupName then
            text.text = groupName
        end
    end
end

-- 刷新成就
function XUiMainLineBWGridStageNode:RefreshAchievements()
    local achieveInfos = self._Control.StageControl:GetStageNodeAchievementInfos(self.EntryStageId)
    local achievementType = XMVCA.XMainLineBW.EnumConst.ACHIEVEMENT_TYPE

    -- 无成就时不显示
    if #achieveInfos == 0 then
        return
    end

    -- 加载成就预制体
    if not self.AchieveUiObjs then
        local prefab = self:LoadSubPrefab("PanelAchievement")
        local uiObj = prefab:GetComponent("UiObject")
        local achieveUiObj = uiObj:GetObject("GridAchieve")
        self.AchieveUiObjs = { achieveUiObj }
    end

    local CSInstantiate = CS.UnityEngine.Object.Instantiate
    for i, info in ipairs(achieveInfos) do
        local uiObj = self.AchieveUiObjs[i]
        if not uiObj then
            local cloneGo = self.AchieveUiObjs[1].gameObject
            local go = CSInstantiate(cloneGo, cloneGo.transform.parent)
            uiObj = go:GetComponent("UiObject")
            table.insert(self.AchieveUiObjs, uiObj)
        end
        uiObj.gameObject:SetActiveEx(true)

        -- 隐藏显示
        local isHide = info.Type == achievementType.HIDE and not info.IsUnLock
        if isHide then
            uiObj.gameObject:SetActiveEx(false)
            goto CONTINUE
        end

        local isNormal = info.Type == achievementType.NORMAL
        local isSpecial = info.Type == achievementType.SPECIAL
        local isHideSpecial = info.Type == achievementType.HIDE

        uiObj:GetObject("GridNormal").gameObject:SetActiveEx(isNormal)
        uiObj:GetObject("RImgNormalFinish").gameObject:SetActiveEx(isNormal and info.IsUnLock)
        uiObj:GetObject("GridHide").gameObject:SetActiveEx(isSpecial)
        uiObj:GetObject("RImgHideFinish").gameObject:SetActiveEx(isSpecial and info.IsUnLock)

        local gridRealHide = uiObj:GetObject('GridRealHide')
        local rImgRealHideFinish = uiObj:GetObject('RImgRealHideFinish')

        if gridRealHide then
            gridRealHide.gameObject:SetActiveEx(isHideSpecial)
        end

        if rImgRealHideFinish then
            rImgRealHideFinish.gameObject:SetActiveEx(isHideSpecial and info.IsUnLock)
        end

        ::CONTINUE::
    end
end

--- 刷新锁定节点；锁定时显示关卡图标。
---@param isUnlock boolean 关卡是否已解锁
function XUiMainLineBWGridStageNode:RefreshLock(isUnlock)
    local prefab = self:ShowSubPrefab("PanelStageLock", not isUnlock)
    if isUnlock then
        return
    end

    local rImgIcon = XUiHelper.TryGetComponent(prefab.transform, "RImgIcon", "RawImage")
    if rImgIcon then
        local commonStageCfg = self._Control.StageControl:GetCommonStageConfig(self.EntryStageId)
        rImgIcon:SetRawImage(commonStageCfg.Icon)
    end
end

--- 按名称获取并缓存节点子预制体；优先动态加载配置资源，否则复用同名直连节点。
---@param prefabName string 子预制体名称
---@return CS.UnityEngine.GameObject|CS.UnityEngine.Transform|nil prefab 已缓存、新加载、直连节点或不存在时返回 nil
function XUiMainLineBWGridStageNode:LoadSubPrefab(prefabName)
    local prefab = self.SubPrefabs[prefabName]
    if prefab then
        return prefab
    end

    local prefabPath = XUiConfigs.GetUiObjectPrefabPath(self.UiName, prefabName)
    if string.IsNilOrEmpty(prefabPath) then
        prefab = self[prefabName]
        if prefab then
            self.SubPrefabs[prefabName] = prefab
        end
        return prefab
    end

    local parentGo = self[prefabName .. "Parent"]
    if not parentGo then
        XLog.Error(string.format(
            "MainLineBW关卡节点配置了子预制体但缺少挂点，PrefabName=%s，UiName=%s，StageId=%s",
            tostring(prefabName),
            tostring(self.UiName),
            tostring(self.EntryStageId)
        ))
        return nil
    end

    prefab = parentGo:LoadPrefabEx(prefabPath)
    self.SubPrefabs[prefabName] = prefab
    return prefab
end

--- 显示或隐藏节点子预制体；动态资源显示时按需加载，无动态配置的直连节点同步显隐。
---@param prefabName string 子预制体名称
---@param isShow boolean 是否显示
---@return CS.UnityEngine.GameObject|CS.UnityEngine.Transform|nil prefab 已缓存、新加载、直连节点或不存在时返回 nil
function XUiMainLineBWGridStageNode:ShowSubPrefab(prefabName, isShow)
    local prefab = self.SubPrefabs[prefabName]
    local prefabPath = XUiConfigs.GetUiObjectPrefabPath(self.UiName, prefabName)
    local hasDirectPrefab = self[prefabName] ~= nil and string.IsNilOrEmpty(prefabPath)
    if not prefab and (isShow or hasDirectPrefab) then
        prefab = self:LoadSubPrefab(prefabName)
    end

    if prefab then
        prefab.gameObject:SetActiveEx(isShow)
    end
    return prefab
end

-- 是否通关
function XUiMainLineBWGridStageNode:IsPass()
    return self._Control.StageControl:IsStageNodePassed(self.StageNodeData)
end

-- 是否显示
function XUiMainLineBWGridStageNode:IsShow()
    return self._Control.StageControl:IsStageNodeShown(self.StageNodeData)
end

-- 是否解锁
function XUiMainLineBWGridStageNode:IsUnlock()
    return self._Control.StageControl:IsStageNodeUnlocked(self.StageNodeData)
end

--region 特效
-- 初始化视野中心特效
function XUiMainLineBWGridStageNode:InitViewCenterEffect()
    for _, stageId in ipairs(self.StageNodeData.StageIds) do
        local stageConfig = self._Control.StageControl:GetStageConfig(stageId)
        local effectPath = stageConfig.EffectPath
        if not string.IsNilOrEmpty(effectPath) then
            self.ViewCenterEffectPath = effectPath
            return
        end
    end
end

--- 获取关卡处于视野中心时显示的特效资源路径。
---@return string|nil effectPath
function XUiMainLineBWGridStageNode:GetViewCenterEffectPath()
    return self.ViewCenterEffectPath
end
--endregion

return XUiMainLineBWGridStageNode
