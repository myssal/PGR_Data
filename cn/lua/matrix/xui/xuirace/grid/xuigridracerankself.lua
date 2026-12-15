--region 个人排名格子声明

local XUiHeadPortraitDisplayHelper = require("XUi/XUiCommon/XUiHeadPortraitDisplay/XUiHeadPortraitDisplayHelper")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRaceRankSelf : XUiNode
---@field TxtName UnityEngine.UI.Text
---@field GridNameplate XUiComponent.XUiButton
---@field GridNameplate_Champion XUiComponent.XUiButton
---@field NameplatePanel UnityEngine.RectTransform
---@field TxtGuildName UnityEngine.UI.Text
---@field BtnHead UnityEngine.UI.Button
---@field TxtPoint UnityEngine.UI.Text
---@field TxtRank UnityEngine.UI.Text
---@field RImgHead UnityEngine.UI.RawImage
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceRank
---@field _Control XRaceControl
---@field private _NameplateItems table<boolean,table[]> 普通和冠军铭牌实例，仅保存显示缓存
---@field private _OnHeadPortraitStaticSetHandler function|nil 静态头像回调句柄，首次刷新时创建并缓存
---@field private _RaceTitle table|nil 本人的铭牌快照，点击时才解析成详情
---@field private _AnchorNameplate XUiComponent.XUiButton|nil 最右侧铭牌，其节点作详情贴靠锚点
local XUiGridRaceRankSelf = XClass(XUiNode, "XUiGridRaceRankSelf")

local DirectRankLimit = 100
local PercentScale = 100
local MinRankPercent = 1

local ChampionTitleType = 1
local ChampionTitleLevel = 2

local RaceNameplateDetailUiName = "UiRaceNameplateDetail"

--endregion 个人排名格子声明

--region 格子初始化

function XUiGridRaceRankSelf:OnStart()
    self:_InitNameplates()
end

--endregion 格子初始化

--region 个人信息刷新

function XUiGridRaceRankSelf:Refresh(rankInfo, totalCount, raceTitle)
    self.TxtName.text = XPlayer.Name
    self.TxtPoint.text = rankInfo and rankInfo.Score or 0
    self.TxtGuildName.text = XDataCenter.GuildManager.IsJoinGuild()
        and XDataCenter.GuildManager.GetGuildName() or XUiHelper.GetText("RaceNotGuild")
    self:_RefreshHead(XPlayer.CurrHeadPortraitId, XPlayer.CurrHeadFrameId)
    self:_RefreshRank(rankInfo and rankInfo.Rank, totalCount)
    self:_RefreshNameplates(raceTitle)
end

---刷新本人头像。格子只有静态头像节点，没有骨骼动画挂点，
---故关闭动态显示强制走静态图，否则配了动态头像时会被通用接口清空静态路径。
---@param headPortraitId number|nil 玩家头像Id
---@param headFrameId number|nil 玩家头像框Id，格子无头像框节点，预留不消费
function XUiGridRaceRankSelf:_RefreshHead(headPortraitId, headFrameId)
    if not self._OnHeadPortraitStaticSetHandler then
        self._OnHeadPortraitStaticSetHandler = handler(self, self.OnHeadPortraitStaticSet)
    end
    XUiHeadPortraitDisplayHelper.SetPlayerHeadOrFrame(headPortraitId, self._OnHeadPortraitStaticSetHandler, nil, false)
end

---静态头像资源回调，格子无特效挂点故不消费effectPath
---@param imgPath string 头像图片路径，无效头像时为空串
---@param effectPath string 头像特效资源路径
function XUiGridRaceRankSelf:OnHeadPortraitStaticSet(imgPath, effectPath)
    --通用接口在头像无效时也必定回调空串，交由封装清图并隐藏，避免残留上次显示内容。
    XUiHeadPortraitDisplayHelper.ApplyImage(self.RImgHead, self.RImgHead, imgPath)
end

--endregion 个人信息刷新

--region 个人排名文本

---@param rank number|nil 玩家名次
---@param totalCount number|nil 排行榜总人数
function XUiGridRaceRankSelf:_RefreshRank(rank, totalCount)
    if type(rank) ~= "number" or rank <= 0 or rank >= math.huge or rank ~= math.floor(rank) then
        self.TxtRank.text = XUiHelper.GetText("RaceNotListed")
    elseif rank <= DirectRankLimit then
        self.TxtRank.text = rank
    else
        self:_RefreshPercentRank(rank, totalCount)
    end
end

---@param rank number 玩家名次
---@param totalCount number|nil 排行榜总人数
function XUiGridRaceRankSelf:_RefreshPercentRank(rank, totalCount)
    if type(totalCount) ~= "number" or totalCount <= 0
        or totalCount >= math.huge or totalCount ~= math.floor(totalCount) then
        self.TxtRank.text = XUiHelper.GetText("RaceNotListed")
        return
    end
    local percent = math.max(MinRankPercent, math.floor(rank * PercentScale / totalCount))
    self.TxtRank.text = percent .. "%"
end

--endregion 个人排名文本

--region 铭牌生成与刷新

function XUiGridRaceRankSelf:_InitNameplates()
    if self._NameplateItems then
        return
    end
    self._NameplateItems = { [false] = {}, [true] = {} }
    --两个模板在容器内有各自的固定兄弟序，让它们参与显示会打乱排序，故只作克隆源。
    if not XTool.UObjIsNil(self.GridNameplate) then
        self.GridNameplate.gameObject:SetActiveEx(false)
    end
    if not XTool.UObjIsNil(self.GridNameplate_Champion) then
        self.GridNameplate_Champion.gameObject:SetActiveEx(false)
    end
    if not XTool.UObjIsNil(self.NameplatePanel) then
        self.NameplatePanel.gameObject:SetActiveEx(false)
    end
end

---@param isChampion boolean 是否使用冠军模板
---@param index number 同类模板的缓存序号
---@return table|nil 包含Button、GameObject及IconPath的显示缓存
function XUiGridRaceRankSelf:_GetOrCreateNameplate(isChampion, index)
    local items = self._NameplateItems[isChampion]
    local item = items[index]
    if item and not XTool.UObjIsNil(item.GameObject) then
        return item
    end
    local template
    if isChampion then
        template = self.GridNameplate_Champion
    else
        template = self.GridNameplate
    end
    if XTool.UObjIsNil(template) or XTool.UObjIsNil(self.NameplatePanel) then
        return nil
    end
    --模板本身是XUiButton，克隆结果同类型，可直接拿到按钮而不必向实例要组件。
    local button = XUiHelper.Instantiate(template, self.NameplatePanel)
    if XTool.UObjIsNil(button) then
        return nil
    end
    local gameObject = button.gameObject
    gameObject:SetActiveEx(false)
    --监听只在实例创建时绑定一次，放到刷新里会反复叠加。
    button:AddEventListener(handler(self, self.OnGridNameplateClick))
    item = { Button = button, GameObject = gameObject }
    items[index] = item
    return item
end

---@param raceTitle table|nil 服务器穿戴铭牌快照
function XUiGridRaceRankSelf:_RefreshNameplates(raceTitle)
    self:_InitNameplates()
    --只留快照，详情在点击时才向赛事模块现算。
    self._RaceTitle = raceTitle
    self._AnchorNameplate = nil
    if XTool.UObjIsNil(self.NameplatePanel) then
        return
    end
    local usedCounts = { [false] = 0, [true] = 0 }
    local count = 0
    local configs = self._Control:GetTitleConfigsBySnapshot(raceTitle)
    for _, config in ipairs(configs) do
        if not string.IsNilOrEmpty(config.Icon) then
            local isChampion = config.Type == ChampionTitleType and config.Level == ChampionTitleLevel
            local index = usedCounts[isChampion] + 1
            local item = self:_GetOrCreateNameplate(isChampion, index)
            if item then
                usedCounts[isChampion] = index
                if item.IconPath ~= config.Icon then
                    item.Button:SetRawImageEx(config.Icon)
                    item.IconPath = config.Icon
                end
                --激活项依次放到前面，模板和闲置实例保持隐藏。
                item.GameObject.transform:SetSiblingIndex(count)
                item.GameObject:SetActiveEx(true)
                count = count + 1
                --容器不自适应宽度，贴靠锚点取最后激活项，即最右侧那块铭牌。
                self._AnchorNameplate = item.Button
            end
        end
    end
    for isChampion, items in pairs(self._NameplateItems) do
        for index = usedCounts[isChampion] + 1, #items do
            local item = items[index]
            if not XTool.UObjIsNil(item.GameObject) then
                item.GameObject:SetActiveEx(false)
            end
        end
    end
    self.NameplatePanel.gameObject:SetActiveEx(count > 0)
end

--endregion 铭牌生成与刷新

--region 玩家详情交互

---两种样式共用同一处理函数：点哪一块打开的都是本人当前佩戴的全部头衔
function XUiGridRaceRankSelf:OnGridNameplateClick()
    if XTool.IsTableEmpty(XMVCA.XRace:ExGetChatNameplateDetails(self._RaceTitle)) then
        return
    end
    if XTool.UObjIsNil(self._AnchorNameplate) then
        return
    end
    --本人格子，放开详情里跳转铭牌设置的入口。
    XLuaUiManager.Open(RaceNameplateDetailUiName, self._RaceTitle, true, self._AnchorNameplate.transform)
end

--endregion 玩家详情交互

--region 格子导出

return XUiGridRaceRankSelf

--endregion 格子导出
