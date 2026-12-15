local XUiCommonRollingNumber = require("XUi/XUiCommon/XUiCommonRollingNumber")
---@class XUiGridDlcRelinkCharacter : XUiNode
---@field private _Control XDlcRelinkControl
local XUiGridDlcRelinkCharacter = XClass(XUiNode, "XUiGridDlcRelinkCharacter")

function XUiGridDlcRelinkCharacter:OnStart(callBack)
    self.CallBack = callBack
    self.BtnCharacter:AddEventListener(handler(self, self.OnBtnCharacterClick))
    self.TxtNow.gameObject:SetActiveEx(false)
    self.RImgSelect.gameObject:SetActiveEx(false)

    -- 当前评分（作为下次滚动的起始值）
    self.CurScore = 0
    -- 评分滚动时长（秒）
    self.RollingDuration = self._Control:GetTonumberClientConfig("AbilityRollingDuration")
    ---@type XUiCommonRollingNumber
    self.ScoreRolling = XUiCommonRollingNumber.New(nil, handler(self, self.OnScoreRollingRefresh), nil)
end

function XUiGridDlcRelinkCharacter:GetCharacterId()
    return self.CharacterId
end

function XUiGridDlcRelinkCharacter:Refresh(characterId)
    self.CharacterId = characterId
    -- 角色小头像
    local fashionId = XMVCA.XCharacter:GetCharacterTemplate(characterId).DefaultNpcFashtionId
    self.RImgHead:SetRawImage(XDataCenter.FashionManager.GetFashionSmallHeadIcon(fashionId))
    -- 角色评分
    self:RefreshScore(false)
    -- 角色职业图标
    self:RefreshOccupation()
    -- 角色解锁状态
    local isUnlock = self._Control:CheckCharacterUnlock(characterId)
    if self.ImgLock then
        self.ImgLock.gameObject:SetActiveEx(not isUnlock)
    end
    -- 未解锁角色时隐藏角色评分
    self.TxtScore.transform.parent.gameObject:SetActiveEx(isUnlock)
end

function XUiGridDlcRelinkCharacter:OnGetLuaEvents()
    return {
        XEventId.EVENT_DLC_RELINK_SWITCH_STYLE,
        XEventId.EVENT_DLC_RELINK_USE_EQUIP_PRESET,
        XEventId.EVENT_DLC_RELINK_WEAR_MULTI_EQUIP,
        XEventId.EVENT_DLC_RELINK_TALENT_CHANGE,
    }
end

function XUiGridDlcRelinkCharacter:OnNotify(event, ...)
    local args = { ... }
    if event == XEventId.EVENT_DLC_RELINK_SWITCH_STYLE then
        if args[1] == self.CharacterId then
            self:RefreshOccupation()
            self:RefreshScore(true)
        end
    elseif event == XEventId.EVENT_DLC_RELINK_USE_EQUIP_PRESET
        or event == XEventId.EVENT_DLC_RELINK_WEAR_MULTI_EQUIP
        or event == XEventId.EVENT_DLC_RELINK_TALENT_CHANGE then
        if args[1] == self.CharacterId then
            self:RefreshScore(true)
        end
    end
end

function XUiGridDlcRelinkCharacter:OnDestroy()
    if self.ScoreRolling then
        self.ScoreRolling:Kill()
        self.ScoreRolling = nil
    end
end

-- 刷新角色评分
---@param isRolling boolean 是否播放数字滚动效果
function XUiGridDlcRelinkCharacter:RefreshScore(isRolling)
    local score = self._Control:GetCharacterTotalScore(self.CharacterId)
    if isRolling and score ~= self.CurScore then
        self.TxtScore.text = self.CurScore
        self.ScoreRolling:Play(self.CurScore, score, self.RollingDuration)
    else
        self.ScoreRolling:Kill()
        self.TxtScore.text = score
    end
    self.CurScore = score
end

-- 评分数字滚动刷新回调
function XUiGridDlcRelinkCharacter:OnScoreRollingRefresh(value)
    self.TxtScore.text = value
end

-- 刷新职业图标
function XUiGridDlcRelinkCharacter:RefreshOccupation()
    local styleType = self._Control:GetStyleTypeByCharacterId(self.CharacterId)
    local occupationIcon = self._Control:GetCharacterOccupationIcon(self.CharacterId, styleType)
    if not string.IsNilOrEmpty(occupationIcon) then
        self.RImgType:SetRawImage(occupationIcon)
    end
end

-- 设置选中状态
function XUiGridDlcRelinkCharacter:SetSelect(isSelect)
    self.RImgSelect.gameObject:SetActiveEx(isSelect)
end

-- 设置当前状态
function XUiGridDlcRelinkCharacter:SetNow(isNow)
    self.TxtNow.gameObject:SetActiveEx(isNow)
end

function XUiGridDlcRelinkCharacter:OnBtnCharacterClick()
    if self.CallBack then
        self.CallBack(self)
    end
end

return XUiGridDlcRelinkCharacter
