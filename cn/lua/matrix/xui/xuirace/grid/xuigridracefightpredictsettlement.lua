--region 预测条目展示常量

local XUiGridRaceScheduleHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead")

local RankPropertyType = XEnumConst.Race.PropertyType.Rank
local RewardNumberConfigKey = "PredictSettlementRewardFormat"
local AchievementCountConfigKey = "PredictSettlementAchievementFormat"
local RankIconConfigKey = "PredictRankNumber"
local EmptyBgConfigKey = "PredictSettlementEmptyBg"
local MainIconSourceIndex = { FirstSelection = 1, SecondSelection = 2, Result = 3 }

--endregion 预测条目展示常量

--region 预测条目声明

-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRaceFightPredictSettlement : XUiNode
---@field PanelNormal UnityEngine.RectTransform
---@field RImgRole UnityEngine.UI.RawImage
---@field ImgTeamIcon UnityEngine.UI.RawImage
---@field TagReward UnityEngine.RectTransform
---@field RImgIcon UnityEngine.UI.RawImage
---@field TxtNum UnityEngine.UI.Text
---@field TagNoReward UnityEngine.RectTransform
---@field Win UnityEngine.RectTransform
---@field PanelNumber UnityEngine.RectTransform
---@field ImgNumber UnityEngine.UI.Image
---@field TextWin UnityEngine.UI.Text
---@field PanelIcon UnityEngine.RectTransform
---@field Lost UnityEngine.RectTransform
---@field TextLost UnityEngine.UI.Text
---@field PanelHeadLost UnityEngine.RectTransform
---@field PanelAchivement UnityEngine.RectTransform
---@field PanelNone UnityEngine.RectTransform
---@field RImgRoleNone UnityEngine.UI.RawImage
---@field RImgTeamIconNone UnityEngine.UI.RawImage
---@field PanelAchivementNone UnityEngine.RectTransform
---@field TagParallel UnityEngine.RectTransform
---@field TxtTitle UnityEngine.UI.Text
---@field TxtDesc UnityEngine.UI.Text
---@field RImgRoleNoneEmpty UnityEngine.UI.RawImage
---@field RImgTeamIconNoneEmpty UnityEngine.UI.RawImage
---@field MaskHeadNormal UnityEngine.RectTransform
---@field MaskHeadNone UnityEngine.RectTransform
---@field TxtValue UnityEngine.UI.Text
---@field TxtValueNone UnityEngine.UI.Text
---@field RImgTeamLogoSmallW UnityEngine.UI.RawImage
---@field RImgTeamLogoSmallL UnityEngine.UI.RawImage
---@field PanelHeadIconL UiObject
---@field PanelHeadIconW UiObject
---@field TxtTipsNone UnityEngine.UI.Text
---@field ListBgNone UnityEngine.UI.RawImage
---@field ListBg UnityEngine.UI.RawImage
-- ======== AUTO FIELDS END ========
---@field private _Control XRaceControl 赛事控制器
---@field private _HeadIconW XUiGridRaceScheduleHead|nil 竞猜成功的角色头像
---@field private _HeadIconL XUiGridRaceScheduleHead|nil 竞猜失败的角色头像
---@field private _PendingResultRoleId number|nil 待显示的小头像角色Id
---@field private _PendingResultIsCorrect boolean|nil 待显示的胜负分支，nil表示没有待更新头像
local XUiGridRaceFightPredictSettlement = XClass(XUiNode, "XUiGridRaceFightPredictSettlement")

--endregion 预测条目声明

--region 预测控件操作

---@param component UnityEngine.Component|nil
---@param isVisible boolean
local function _SetVisible(component, isVisible)
    if not XTool.UObjIsNil(component) and component.gameObject.activeSelf ~= isVisible then
        component.gameObject:SetActiveEx(isVisible)
    end
end

---@param rawImage UnityEngine.UI.RawImage|nil
---@param iconPath string|nil
---@return boolean 是否有可展示的图片
local function _SetRawImage(rawImage, iconPath)
    if XTool.UObjIsNil(rawImage) then
        return false
    end
    local hasIcon = not string.IsNilOrEmpty(iconPath)
    if hasIcon then
        rawImage:SetRawImage(iconPath)
    end
    _SetVisible(rawImage, hasIcon)
    return hasIcon
end

---按配置的格式串拼数量文本。表没配或配空时降级成裸数字，避免界面空白
---@param format string|nil 取自RaceClientConfig的格式串，占位符为%s
---@param count number
---@return string
local function _FormatCount(format, count)
    if string.IsNilOrEmpty(format) then
        return tostring(count)
    end
    return string.format(format, count)
end

--endregion 预测控件操作

--region 预测数据刷新

function XUiGridRaceFightPredictSettlement:OnEnable()
    self:_TryRefreshResultHead()
end

---@param info GuessInfo|nil
---@param resultRoundId number|nil
---@param itemIcon string|nil
---@param index number|nil 前两格已预测时显示玩家选择，未预测时显示空态；第三格显示结果；前两格显示成就
function XUiGridRaceFightPredictSettlement:Refresh(info, resultRoundId, itemIcon, index)
    local viewData = self:_BuildViewData(info, resultRoundId, index)
    if not viewData then
        self:_ResetView()
        return
    end

    self:_RefreshBaseView(viewData)
    self:_RefreshNormalView(viewData)
    self:_RefreshNoneView(viewData)
    self:_RefreshResultView(viewData, index)
    self:_RefreshReward(viewData, itemIcon)
    self:_RefreshAchievement(viewData, index)
end

---@param info GuessInfo|nil
---@param resultRoundId number|nil
---@param index number|nil
---@return table|nil 数据或配置无效时返回nil
function XUiGridRaceFightPredictSettlement:_BuildViewData(info, resultRoundId, index)
    if not info or not XTool.IsNumberValid(info.GuessId) then
        return nil
    end

    local guessId = info.GuessId
    local guessCfg = self._Control:GetRaceGuessById(guessId)
    if not guessCfg or not XTool.IsNumberValid(guessCfg.GuessType) then
        return nil
    end
    local configControl = self._Control:GetConfigControl()
    local guessTypeCfg = configControl:GetRaceGuessTypeById(guessCfg.GuessType)
    if not guessTypeCfg then
        return nil
    end

    local isPredict = self._Control:IsPredict(resultRoundId, guessId)
    local roleId
    local optionId
    if isPredict then
        roleId = info.GuessRoleId
        optionId = info.GuessOptionIndex
    else
        roleId = info.ResultRoleIds and info.ResultRoleIds[1]
        optionId = info.ResultOptionIndex
    end

    -- 先识别有效角色选择；缺少编号时按项目配置保留对应的空图类型。
    local isRole = XTool.IsNumberValid(roleId)
    local isTeam = not isRole and guessTypeCfg.IsGuessTeam == true
    if not isRole and not isTeam then
        isRole = guessTypeCfg.NeedCharacter == true
    end
    local iconPath
    if isRole then
        iconPath = self:_GetRoleIcon(roleId)
    elseif isTeam then
        iconPath = self:_GetTeamIconByOptionId(optionId)
    end

    -- 大图按卡片位置取值，小结果头像仍使用原来的竞猜对象。
    local mainIsRole, mainIsTeam, mainIconPath = isRole, isTeam, iconPath
    local mainRoleId, mainOptionId = roleId, optionId
    if index == MainIconSourceIndex.Result then
        local resultId = self._Control:GetGuessProjectResult(resultRoundId, guessId)
        mainIsRole = guessTypeCfg.NeedCharacter == true
        mainIsTeam = not mainIsRole and guessTypeCfg.IsGuessTeam == true
        mainIconPath = nil
        mainRoleId, mainOptionId = nil, nil
        if mainIsRole then
            mainRoleId = resultId
            mainIconPath = self:_GetRoleIcon(resultId)
        elseif mainIsTeam then
            mainOptionId = resultId
            mainIconPath = self:_GetTeamIconByOptionId(resultId)
        end
    elseif index == MainIconSourceIndex.FirstSelection or index == MainIconSourceIndex.SecondSelection then
        if not isPredict then
            mainIsRole = guessTypeCfg.NeedCharacter == true
            mainIsTeam = not mainIsRole and guessTypeCfg.IsGuessTeam == true
            mainIconPath = nil
            mainRoleId, mainOptionId = nil, nil
        end
    end

    local isPropertyRank = guessTypeCfg.PropertyType == RankPropertyType
    local isParallel
    if guessCfg.GuessType == XMVCA.XRace.Enum.GuessType.RoleRank then
        isParallel = info.IsGuessRoleRankParallel == true
    elseif guessTypeCfg.NeedCharacter == true then
        isParallel = self._Control:IsGuessProjectMultiRole(resultRoundId, guessId)
    else
        isParallel = self._Control:IsGuessProjectMultiOption(resultRoundId, guessId)
    end

    return {
        GuessId = guessId,
        GuessCfg = guessCfg,
        IsPredict = isPredict,
        IsRole = isRole,
        IsTeam = isTeam,
        RoleId = roleId,
        IsCorrect = isPredict and self._Control:IsPredictSuccess(resultRoundId, guessId),
        IsPropertyRank = isPropertyRank,
        IsParallel = isParallel,
        IsHideParallel = guessTypeCfg.IsHideParallel == true,
        IconPath = iconPath,
        MainIsRole = mainIsRole,
        MainIsTeam = mainIsTeam,
        MainIconPath = mainIconPath,
        MainBgPath = self:_GetMainBgPath(mainIsRole, mainIsTeam, mainRoleId, mainOptionId, mainIconPath),
        Rank = info.GuessPropertyValue,
        TaskFinishCount = info.TaskFinishCount,
    }
end

---@param roleId number|nil
---@return string|nil
function XUiGridRaceFightPredictSettlement:_GetRoleIcon(roleId)
    if not XTool.IsNumberValid(roleId) then
        return nil
    end
    local roleCfg = self._Control:GetRaceCharacterById(roleId)
    if not roleCfg or string.IsNilOrEmpty(roleCfg.Icon) then
        return nil
    end
    return roleCfg.Icon
end

---@param optionId number|nil
---@return string|nil
function XUiGridRaceFightPredictSettlement:_GetTeamIconByOptionId(optionId)
    local teamCfg = self:_GetTeamConfigByOptionId(optionId)
    if not teamCfg or string.IsNilOrEmpty(teamCfg.Icon) then
        return nil
    end
    return teamCfg.Icon
end

---@param optionId number|nil
---@return XTableRaceTeam|nil
function XUiGridRaceFightPredictSettlement:_GetTeamConfigByOptionId(optionId)
    if not XTool.IsNumberValid(optionId) then
        return nil
    end
    local optionCfg = self._Control:GetRaceGuessParamsById(optionId)
    if not optionCfg or not XTool.IsNumberValid(optionCfg.FixValue) then
        return nil
    end
    local configControl = self._Control:GetConfigControl()
    return configControl:GetRaceTeamById(optionCfg.FixValue)
end

---背景跟随卡片主图对象，空主图不使用原竞猜对象的队伍背景。
---@param isRole boolean
---@param isTeam boolean
---@param roleId number|nil
---@param optionId number|nil
---@param iconPath string|nil
---@return string|nil
function XUiGridRaceFightPredictSettlement:_GetMainBgPath(isRole, isTeam, roleId, optionId, iconPath)
    local teamCfg
    if not string.IsNilOrEmpty(iconPath) then
        if isRole and XTool.IsNumberValid(roleId) then
            local configControl = self._Control:GetConfigControl()
            teamCfg = configControl:GetRaceTeamByCharacterId(roleId)
        elseif isTeam then
            teamCfg = self:_GetTeamConfigByOptionId(optionId)
        end
    end
    if teamCfg and not string.IsNilOrEmpty(teamCfg.PredictSettlementCarBg) then
        return teamCfg.PredictSettlementCarBg
    end
    return self._Control:GetClientConfig(EmptyBgConfigKey)
end

--endregion 预测数据刷新

--region 预测布局与状态

function XUiGridRaceFightPredictSettlement:_ResetView()
    self._PendingResultRoleId = nil
    self._PendingResultIsCorrect = nil
    _SetVisible(self.PanelNormal, false)
    _SetVisible(self.PanelNone, false)
    _SetVisible(self.ListBg, false)
    _SetVisible(self.ListBgNone, false)
    _SetVisible(self.MaskHeadNormal, false)
    _SetVisible(self.MaskHeadNone, false)
    _SetVisible(self.RImgRole, false)
    _SetVisible(self.ImgTeamIcon, false)
    _SetVisible(self.RImgRoleNone, false)
    _SetVisible(self.RImgTeamIconNone, false)
    _SetVisible(self.RImgRoleNoneEmpty, false)
    _SetVisible(self.RImgTeamIconNoneEmpty, false)
    _SetVisible(self.TagParallel, false)

    _SetVisible(self.Win, false)
    _SetVisible(self.Lost, false)
    _SetVisible(self.PanelNumber, false)
    _SetVisible(self.ImgNumber, false)
    _SetVisible(self.TextWin, false)
    _SetVisible(self.TextLost, false)
    _SetVisible(self.PanelIcon, false)
    _SetVisible(self.PanelHeadLost, false)
    if self._HeadIconW and self._HeadIconW:IsNodeShow() then
        self._HeadIconW:Close()
    end
    if self._HeadIconL and self._HeadIconL:IsNodeShow() then
        self._HeadIconL:Close()
    end
    _SetVisible(self.PanelHeadIconW, false)
    _SetVisible(self.PanelHeadIconL, false)
    _SetVisible(self.RImgTeamLogoSmallW, false)
    _SetVisible(self.RImgTeamLogoSmallL, false)

    _SetVisible(self.TagReward, false)
    _SetVisible(self.TagNoReward, false)
    _SetVisible(self.RImgIcon, false)
    _SetVisible(self.PanelAchivement, false)
    _SetVisible(self.PanelAchivementNone, false)
    if not XTool.UObjIsNil(self.TxtNum) then
        self.TxtNum.text = ""
    end
    if not XTool.UObjIsNil(self.TxtValue) then
        self.TxtValue.text = ""
    end
    if not XTool.UObjIsNil(self.TxtValueNone) then
        self.TxtValueNone.text = ""
    end
    if not XTool.UObjIsNil(self.TxtTitle) then
        self.TxtTitle.text = ""
    end
    if not XTool.UObjIsNil(self.TxtDesc) then
        self.TxtDesc.text = ""
    end
end

---@param viewData table
function XUiGridRaceFightPredictSettlement:_RefreshBaseView(viewData)
    self.Transform.name = tostring(viewData.GuessId)
    if not XTool.UObjIsNil(self.TxtTitle) then
        self.TxtTitle.text = viewData.GuessCfg.Name or ""
    end
    if not XTool.UObjIsNil(self.TxtDesc) then
        self.TxtDesc.text = viewData.GuessCfg.Des or ""
    end
    _SetVisible(self.PanelNormal, viewData.IsPredict)
    _SetVisible(self.PanelNone, not viewData.IsPredict)
    _SetVisible(self.TagParallel, viewData.IsPredict and viewData.IsCorrect and viewData.IsParallel and not viewData.IsHideParallel)
end

--endregion 预测布局与状态

--region 竞猜对象主图

---@param viewData table
function XUiGridRaceFightPredictSettlement:_RefreshNormalView(viewData)
    _SetRawImage(self.ListBg, viewData.IsPredict and viewData.MainBgPath or nil)
    local isRole = viewData.IsPredict and viewData.MainIsRole
    local isTeam = viewData.IsPredict and not isRole and viewData.MainIsTeam
    _SetVisible(self.MaskHeadNormal, isRole)
    _SetRawImage(self.RImgRole, isRole and viewData.MainIconPath or nil)
    _SetRawImage(self.ImgTeamIcon, isTeam and viewData.MainIconPath or nil)
end

---@param viewData table
function XUiGridRaceFightPredictSettlement:_RefreshNoneView(viewData)
    _SetRawImage(self.ListBgNone, not viewData.IsPredict and viewData.MainBgPath or nil)
    local isRole = not viewData.IsPredict and viewData.MainIsRole
    local isTeam = not viewData.IsPredict and not isRole and viewData.MainIsTeam
    _SetVisible(self.MaskHeadNone, isRole)
    local hasRoleIcon = _SetRawImage(self.RImgRoleNone, isRole and viewData.MainIconPath or nil)
    local hasTeamIcon = _SetRawImage(self.RImgTeamIconNone, isTeam and viewData.MainIconPath or nil)
    _SetVisible(self.RImgRoleNoneEmpty, isRole and not hasRoleIcon)
    _SetVisible(self.RImgTeamIconNoneEmpty, isTeam and not hasTeamIcon)
end

--endregion 竞猜对象主图

--region 竞猜结果展示

---@param viewData table
---@param index number|nil 第三张不显示名次数字，沿用结果图标分支；其他位置按名次规则展示
function XUiGridRaceFightPredictSettlement:_RefreshResultView(viewData, index)
    local isWin = viewData.IsPredict and viewData.IsCorrect
    local isLost = viewData.IsPredict and not viewData.IsCorrect
    local isRank = viewData.IsPropertyRank and index ~= MainIconSourceIndex.Result
    local showNumber = isRank and isWin and viewData.IsRole
    local showIcon = viewData.IsPredict and not isRank
    _SetVisible(self.Win, isWin)
    _SetVisible(self.Lost, isLost)
    _SetVisible(self.PanelNumber, showNumber)
    self:SetRankIcon(showNumber and viewData.Rank or nil)
    _SetVisible(self.TextWin, isRank and isWin and not viewData.IsRole and viewData.IsTeam)
    _SetVisible(self.TextLost, isRank and isLost)
    _SetVisible(self.PanelIcon, showIcon and isWin)
    _SetVisible(self.PanelHeadLost, showIcon and isLost)
    self:_RefreshResultIcon(showIcon and viewData or nil)
end

---@param viewData table|nil
function XUiGridRaceFightPredictSettlement:_RefreshResultIcon(viewData)
    self._PendingResultRoleId = nil
    self._PendingResultIsCorrect = nil
    local isRole = viewData ~= nil and viewData.IsRole
    local isTeam = viewData ~= nil and not isRole and viewData.IsTeam
    local showHeadWin = isRole and viewData.IsCorrect
    local showHeadLost = isRole and not viewData.IsCorrect
    if not showHeadWin then
        if self._HeadIconW and self._HeadIconW:IsNodeShow() then
            self._HeadIconW:Close()
        end
        _SetVisible(self.PanelHeadIconW, false)
    end
    if not showHeadLost then
        if self._HeadIconL and self._HeadIconL:IsNodeShow() then
            self._HeadIconL:Close()
        end
        _SetVisible(self.PanelHeadIconL, false)
    end
    _SetRawImage(self.RImgTeamLogoSmallW, isTeam and viewData.IsCorrect and viewData.IconPath or nil)
    _SetRawImage(self.RImgTeamLogoSmallL, isTeam and not viewData.IsCorrect and viewData.IconPath or nil)
    if isRole then
        self._PendingResultRoleId = viewData.RoleId
        self._PendingResultIsCorrect = viewData.IsCorrect
        self:_TryRefreshResultHead()
    end
end

---卡片可能先刷新、后延迟打开；子头像的创建和SetRoleId均需等待父卡片实际激活。
function XUiGridRaceFightPredictSettlement:_TryRefreshResultHead()
    if self._PendingResultIsCorrect == nil or not self:IsNodeShow() or not self.GameObject.activeInHierarchy then
        return
    end
    local isCorrect = self._PendingResultIsCorrect
    local head = self._HeadIconW
    local node = self.PanelHeadIconW
    if not isCorrect then
        head = self._HeadIconL
        node = self.PanelHeadIconL
    end
    if not head and not XTool.UObjIsNil(node) then
        _SetVisible(node, true)
        head = XUiGridRaceScheduleHead.New(node, self, false, false, false)
        if isCorrect then
            self._HeadIconW = head
        else
            self._HeadIconL = head
        end
    end
    if head then
        head:SetRoleId(self._PendingResultRoleId)
    end
    self._PendingResultRoleId = nil
    self._PendingResultIsCorrect = nil
end

---仅刷新名次图片，不改变竞猜结果面板状态
---@param rank number|nil 竞猜角色的实际名次
function XUiGridRaceFightPredictSettlement:SetRankIcon(rank)
    local rankImage = self.ImgNumber
    if XTool.UObjIsNil(rankImage) then
        return
    end
    local iconPath
    if XTool.IsNumberValid(rank) and rank == math.floor(rank) then
        iconPath = self._Control:GetClientConfig(RankIconConfigKey, rank)
    end
    local hasIcon = not string.IsNilOrEmpty(iconPath)
    if hasIcon then
        rankImage:SetSprite(iconPath)
    end
    _SetVisible(rankImage, hasIcon)
end

--endregion 竞猜结果展示

--region 预测奖励展示

---@param viewData table
---@param itemIcon string|nil
function XUiGridRaceFightPredictSettlement:_RefreshReward(viewData, itemIcon)
    local hasReward = viewData.IsPredict and viewData.IsCorrect
    _SetVisible(self.TagReward, hasReward)
    _SetVisible(self.TagNoReward, viewData.IsPredict and not viewData.IsCorrect)
    _SetRawImage(self.RImgIcon, hasReward and itemIcon or nil)
    if not XTool.UObjIsNil(self.TxtNum) then
        local text = ""
        if hasReward and viewData.GuessCfg.RewardNum ~= nil then
            text = _FormatCount(self._Control:GetClientConfig(RewardNumberConfigKey), viewData.GuessCfg.RewardNum)
        end
        self.TxtNum.text = text
    end
end

--endregion 预测奖励展示

--region 预测成就展示

---第三张卡隐藏成就数，其余卡片按成就数显示达成或零值条目。
---@param viewData table
---@param index number|nil 第三张隐藏成就，其余位置显示成就
function XUiGridRaceFightPredictSettlement:_RefreshAchievement(viewData, index)
    local showAchievement = index ~= MainIconSourceIndex.Result
    local count = viewData.TaskFinishCount
    local isReach = count ~= nil and count > 0
    _SetVisible(self.PanelAchivement, showAchievement and isReach)
    _SetVisible(self.PanelAchivementNone, showAchievement and not isReach)
    local text = ""
    if showAchievement then
        text = _FormatCount(self._Control:GetClientConfig(AchievementCountConfigKey), isReach and count or 0)
    end
    if not XTool.UObjIsNil(self.TxtValue) then
        self.TxtValue.text = isReach and text or ""
    end
    if not XTool.UObjIsNil(self.TxtValueNone) then
        self.TxtValueNone.text = not isReach and text or ""
    end
end

--endregion 预测成就展示

--region 预测条目导出

return XUiGridRaceFightPredictSettlement

--endregion 预测条目导出
