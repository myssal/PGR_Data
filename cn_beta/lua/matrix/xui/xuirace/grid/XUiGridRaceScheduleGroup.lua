--region 赛程分组声明

---@class XUiGridRaceScheduleGroup : XUiNode
---@field Parent XUiPanelRaceScheduleTable
---@field private _Control XRaceControl 赛事控制器
---@field RImgIcon UnityEngine.UI.RawImage|nil 总冠军所属队伍的队徽
---@field PanelChampionTeamEmblem UnityEngine.RectTransform|nil 总冠军队徽面板
---@field BtnClick XUiComponent.XUiButton|nil 本组详情入口，有可看的战绩后显示
---@field BtnBefore XUiComponent.XUiButton|nil 赛前态展示按钮，不绑点击且常驻Disable
---@field private _Heads XUiGridRaceScheduleHead[] 参赛角色头像缓存
---@field private _ChampionHead XUiGridRaceScheduleHead|nil 冠军头像
---@field private _PointsRace table 积分赛数据
---@field private _Eliminator table 淘汰赛数据
---@field private _PromotionNum number 晋升人数
---@field private _PointGroupId number 积分赛分组编号
---@field private _RoundId number 淘汰赛轮次编号
---@field private _IsFinal boolean|nil 是否总决赛节点
local XUiGridRaceScheduleGroup = XClass(XUiNode, "XUiGridRaceScheduleGroup")

--endregion 赛程分组声明

--region 分组初始化

function XUiGridRaceScheduleGroup:OnStart()
    self._Heads = {}
    self:_RefreshChampionTeamIcon()
    if self.BtnClick then
        XUiHelper.RegisterClickEvent(self, self.BtnClick, self.OnBtnClick)
    end
end

--endregion 分组初始化

--region 积分赛展示

function XUiGridRaceScheduleGroup:InitPointsRace(pointGroupId)
    self._PointsRace = self._Control:GetPointsRaceData(pointGroupId)
    local roundIds = self._PointsRace:GetRounds()
    for i, roundId in ipairs(roundIds) do
        local cfg = self._Control:GetRaceRoundById(roundId)
        local etcd = self._Control:GetEtcdRoundConfig(roundId)
        if i == 1 then
            self.TxtNameBN.text = cfg.Name
            self.TxtNameBP.text = cfg.Name
            self.TxtNameAN.text = cfg.Name
            self.TxtNameAP.text = cfg.Name
        elseif i == #roundIds then
            self._PromotionNum = etcd.PromotionNum --晋升数量（积分赛每组有多场，第一场策划会配置晋升8人【无人被淘汰】，最后一场配置晋升4人【4人被淘汰】）
        end
        local txtName = string.format("TxtTime%s", i)
        self[txtName].text = XTime.TimestampToGameDateTimeString(etcd.StartTimeLong, "MM/dd")
    end
    self._PointGroupId = pointGroupId
end

function XUiGridRaceScheduleGroup:UpdatePointsRace()
    local isGroupEnd = self._PointsRace:IsGroupEnd()
    local roleCount = self._PointsRace:GetRoleCount()
    --详情入口只要有一场打完就放开，晋升淘汰标记仍须等整组结束才判定得出
    self:_RefreshBtnClick(self._PointsRace:IsAnyMatchEnd())
    for i = 1, roleCount do
        ---@type XUiGridRaceScheduleHead
        local head = self._Heads[i]
        if not head then
            local nodeName = string.format("Node%s", i)
            local go = self.Parent:InstantiateHead(self[nodeName])
            head = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead").New(go, self)
            self._Heads[i] = head
        end
        local roleId = self._PointsRace:GetShowRoleId(i)
        if not XTool.IsNumberValid(roleId) then
            head:SetRoleId()
        elseif isGroupEnd then
            local isUp = self._PointsRace:IsRoleUp(roleId)
            local isDown = self._PointsRace:IsRoleDown(roleId)
            head:SetRoleId(roleId, isUp, isDown)
        else
            head:SetRoleId(roleId, false, false)
        end
    end
    self:_HideUnusedHeads(roleCount)
end

--endregion 积分赛展示

--region 淘汰赛展示

function XUiGridRaceScheduleGroup:InitEliminator(roundId, isFinal)
    self._Eliminator = self._Control:GetEliminatorData(roundId)
    local cfg = self._Control:GetRaceRoundById(roundId)
    local etcd = self._Control:GetEtcdRoundConfig(roundId)
    self._RoundId = roundId
    self._IsFinal = isFinal
    self:_RefreshChampionTeamIcon()
    self._PromotionNum = etcd.PromotionNum
    self.TxtNameBN.text = cfg.Name
    self.TxtNameBP.text = cfg.Name
    self.TxtNameAN.text = cfg.Name
    self.TxtNameAP.text = cfg.Name
    self.TxtTime.text = XTime.TimestampToGameDateTimeString(etcd.StartTimeLong, "MM/dd")
end

function XUiGridRaceScheduleGroup:UpdateEliminator()
    local isMatchEnd = self._Eliminator:IsMatchEnd()
    local roleIds = self._Eliminator:GetShowRoleIds()
    local roleCount = self._Eliminator:GetRoleCount()
    self:_RefreshBtnClick(isMatchEnd)
    if self._IsFinal then
        --总决赛的角色显示 要把AB和CD组的晋升角色排在同一边
        roleIds = XTool.Clone(roleIds)
        local roleFromDict = {}
        local etcd = self._Control:GetEtcdRoundConfig(self._RoundId)
        for _, roundId in pairs(etcd.FromRoundIds) do
            local data = self._Control:GetEliminatorData(roundId)
            for _, roleId in pairs(data:GetUpRoleIds()) do
                roleFromDict[roleId] = roundId
            end
        end
        table.sort(roleIds, function(a, b)
            local aSort = roleFromDict[a] or 0
            local bSort = roleFromDict[b] or 0
            if aSort ~= bSort then
                return aSort < bSort
            end
            return a < b
        end)
    end
    for i = 1, roleCount do
        ---@type XUiGridRaceScheduleHead
        local head = self._Heads[i]
        if not head then
            local nodeName = string.format("Node%s", i)
            local go = self.Parent:InstantiateHead(self[nodeName])
            head = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead").New(go, self)
            self._Heads[i] = head
        end
        local roleId = roleIds[i]
        if not XTool.IsNumberValid(roleId) then
            head:SetRoleId()
        elseif isMatchEnd then
            local isUp = self._Eliminator:IsRoleUp(roleId)
            local isDown = self._Eliminator:IsRoleDown(roleId)
            head:SetRoleId(roleId, isUp, isDown)
        else
            head:SetRoleId(roleId, false, false)
        end
    end
    self:_HideUnusedHeads(roleCount)
    --总冠军
    if self._IsFinal then
        if not self._ChampionHead then
            local go = self.Parent:InstantiateHead(self.Champion)
            ---@type XUiGridRaceScheduleHead
            self._ChampionHead = require("XUi/XUiRace/Grid/XUiGridRaceScheduleHead").New(go, self, true)
        end
        local roleId = isMatchEnd and self._Eliminator:GetRankRoleId(1)
        self._ChampionHead:SetRoleId(roleId, true, false)
        self:_RefreshChampionTeamIcon(roleId)
    else
        self:_RefreshChampionTeamIcon()
    end
end

--endregion 淘汰赛展示

--region 头像缓存显隐

---@param roleCount number 当前角色数量
function XUiGridRaceScheduleGroup:_HideUnusedHeads(roleCount)
    for index = roleCount + 1, #self._Heads do
        local head = self._Heads[index]
        if head then
            head:SetRoleId()
        end
    end
end

--endregion 头像缓存显隐

--region 总冠军队徽

---@param roleId number|nil 冠军未产生时不传角色
function XUiGridRaceScheduleGroup:_RefreshChampionTeamIcon(roleId)
    local rImgIcon = self.RImgIcon
    local hasIcon = not XTool.UObjIsNil(rImgIcon)
    local iconPath
    if self._IsFinal and hasIcon and XTool.IsNumberValid(roleId) then
        iconPath = self._Control:GetTeamIconByCharacterId(roleId)
    end

    local isVisible = hasIcon and not string.IsNilOrEmpty(iconPath)
    if hasIcon then
        if isVisible then
            rImgIcon:SetRawImage(iconPath)
        end
        rImgIcon.gameObject:SetActiveEx(isVisible)
    end

    local panelTeamEmblem = self.PanelChampionTeamEmblem
    if not XTool.UObjIsNil(panelTeamEmblem) then
        panelTeamEmblem.gameObject:SetActiveEx(isVisible)
    end
end

--endregion 总冠军队徽

--region 分组详情交互

---有战绩可看时才允许查看本组详情，否则改展示赛前态按钮
---积分赛一组多场，任一场结束即放开；淘汰赛一组一场，等该场结束
---赛前态按钮只作展示：视觉停在Normal，状态设为Disable以屏蔽按下态
---@param isEnd boolean 是否已有可查看的战绩
function XUiGridRaceScheduleGroup:_RefreshBtnClick(isEnd)
    if self.BtnClick then
        self.BtnClick.gameObject:SetActiveEx(isEnd)
    end
    if self.BtnBefore then
        self.BtnBefore.gameObject:SetActiveEx(not isEnd)
        --两次设置缺一不可：先落Normal明确外观，再转Disable。
        --prefab未配DisableObj时Disable分支不改显示对象，故外观保持Normal，而按下态因状态已是Disable被拦掉。
        self.BtnBefore:SetButtonState(XUiButtonState.Normal)
        self.BtnBefore:SetButtonState(XUiButtonState.Disable)
    end
end

function XUiGridRaceScheduleGroup:OnBtnClick()
    if self._Eliminator then
        if not self._Eliminator:IsOpen() then
            --比赛未开启
            local etcd = self._Control:GetEtcdRoundConfig(self._RoundId)
            local timeStr = XTime.TimestampToGameDateTimeString(etcd.StartTimeLong, XUiHelper.GetText("RaceTimeFormat"))
            self._Control:OpenTip("RaceRoundStartTime", timeStr)
            return
        end
        self.Parent.Parent:JumpToEliminator(self._RoundId)
    else
        self.Parent.Parent:JumpToPointsRace(self._PointGroupId)
    end
end

--endregion 分组详情交互

--region 赛程分组导出

return XUiGridRaceScheduleGroup

--endregion 赛程分组导出
