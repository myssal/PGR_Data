-- ======== AUTO FIELDS BEGIN ========
---@class XUiRaceMainCenterView : XUiNode 主界面中部视图（双方队伍卡）
---@field GridTeamRight UiObject 右侧队伍卡挂载点
---@field GridTeamLeft UiObject 左侧队伍卡挂载点
---@field BaokaiR UnityEngine.RectTransform 右侧鼓点特效
---@field BaokaiL UnityEngine.RectTransform 左侧鼓点特效
-- ======== AUTO FIELDS END =====---
---@field Parent XUiRaceMain
---@field _Control XRaceControl
---@field private _TeamLeft XUiRaceCommonTeamInfoCellView 左侧队伍卡（红队）
---@field private _TeamRight XUiRaceCommonTeamInfoCellView 右侧队伍卡（蓝队）
local XUiRaceMainCenterView = XClass(XUiNode, "XUiRaceMainCenterView")

function XUiRaceMainCenterView:OnStart()
    --双方队伍卡（左红右蓝，出场名单随进界面定，一次性填充）
    local XUiRaceCommonTeamInfoCellView = require("XUi/XUiRace/common/XUiRaceCommonTeamInfoCellView")
    local XRaceEnum = XMVCA.XRace.Enum
    self._TeamLeft = XUiRaceCommonTeamInfoCellView.New(self.GridTeamLeft, self)
    self._TeamLeft:SetTeamId(XRaceEnum.TeamColor.Blue)
    self._TeamRight = XUiRaceCommonTeamInfoCellView.New(self.GridTeamRight, self)
    self._TeamRight:SetTeamId(XRaceEnum.TeamColor.Red)

    self:_SetEvent(true)
end

function XUiRaceMainCenterView:OnEnable()
    self._IsBeatEffectEnabled = true
    self:_SetBeatEffectsActive(false)
    -- 队伍卡只在 OnStart 填一次；从局内回来时轮次结果已在结算里更新（RequestAllRoundResult），这里重算人数
    if not self._TeamLeft then
        return
    end
    local XRaceEnum = XMVCA.XRace.Enum
    self._TeamLeft:SetTeamId(XRaceEnum.TeamColor.Blue)
    self._TeamRight:SetTeamId(XRaceEnum.TeamColor.Red)
end

function XUiRaceMainCenterView:OnDisable()
    self._IsBeatEffectEnabled = false
    self:_SetBeatEffectsActive(false)
end

function XUiRaceMainCenterView:OnDestroy()
    self:_SetEvent(false)
end

--region ui event
function XUiRaceMainCenterView:_BuildUIEvent()
end
--endregion

--region event
function XUiRaceMainCenterView:_SetEvent(isEnable)
    if isEnable then
        ---@diagnostic disable-next-line: undefined-global
        local listener = self.GameObject:GetComponentInChildren(typeof(CS.XAudioCueEventListener), true)
        if XTool.UObjIsNil(listener) then
            return
        end

        self._BeatListener = listener
        self._BeatCallback = function(tag)
            self:_OnBgmSequenceEvent(tag)
        end
        listener:AddSequenceListener(self._BeatCallback)
    else
        if not XTool.UObjIsNil(self._BeatListener) then
            self._BeatListener:RemoveSequenceListener(self._BeatCallback)
        end
        self._BeatListener = nil
        self._BeatCallback = nil
    end
end

function XUiRaceMainCenterView:_OnBgmSequenceEvent(tag)
    if not self._IsBeatEffectEnabled then 
        return
    end
    if tag == "teamAbounce" then
        self:_ReplayBeatEffect(self.BaokaiL)
    elseif tag == "teamBbounce" then
        self:_ReplayBeatEffect(self.BaokaiR)
    elseif tag == "teamAbounce,teamBbounce" then
        self:_SetBeatEffectsActive(false)
        self:_SetBeatEffectsActive(true)
    end
end
--endregion

function XUiRaceMainCenterView:_SetBeatEffectsActive(isActive)
    self.BaokaiR.gameObject:SetActiveEx(isActive)
    self.BaokaiL.gameObject:SetActiveEx(isActive)
end

function XUiRaceMainCenterView:_ReplayBeatEffect(node)
    node.gameObject:SetActiveEx(false)
    node.gameObject:SetActiveEx(true)
end

return XUiRaceMainCenterView
