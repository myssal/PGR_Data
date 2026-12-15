--region 排名格子声明

local XUiHeadPortraitDisplayHelper = require("XUi/XUiCommon/XUiHeadPortraitDisplay/XUiHeadPortraitDisplayHelper")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRaceRank : XUiNode
---@field ImgRank01 UnityEngine.UI.Image
---@field ImgRank02 UnityEngine.UI.Image
---@field ImgRank03 UnityEngine.UI.Image
---@field ImgRank04 UnityEngine.UI.Image
---@field ImgRankNumber1 UnityEngine.UI.Image
---@field ImgRankNumber2 UnityEngine.UI.Image
---@field ImgRankNumber3 UnityEngine.UI.Image
---@field TxtName UnityEngine.UI.Text
---@field GridNameplate_Champion XUiComponent.XUiButton
---@field GridNameplate XUiComponent.XUiButton
---@field NameplatePanel UnityEngine.RectTransform
---@field TxtGuildName UnityEngine.UI.Text
---@field BtnHead UnityEngine.UI.Button
---@field TxtPoint UnityEngine.UI.Text
---@field PointTitile UnityEngine.UI.Text
---@field RImgHead UnityEngine.UI.RawImage
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceRank
---@field _Control XRaceControl
---@field private _IsInitialized boolean|nil 是否已初始化
---@field private _RankBgs UnityEngine.UI.Image[] 排名底图
---@field private _RankImgs UnityEngine.UI.Image[] 排名数字图片
---@field private _NameplateItems table<boolean,table[]> 普通和冠军铭牌实例，仅保存显示缓存
---@field private _OnHeadPortraitStaticSetHandler function|nil 静态头像回调句柄，首次刷新时创建并缓存
---@field private _RaceTitle table|nil 本行的铭牌快照，点击时才解析成详情
---@field private _AnchorNameplate XUiComponent.XUiButton|nil 本行最右侧铭牌，其节点作详情贴靠锚点
local XUiGridRaceRank = XClass(XUiNode, "XUiGridRaceRank")

local TopRankCount = 3
local CommonRankBgIndex = 4
local RankNumberCount = 3

local ChampionTitleType = 1
local ChampionTitleLevel = 2

local RaceNameplateDetailUiName = "UiRaceNameplateDetail"

--endregion 排名格子声明

--region 格子初始化

function XUiGridRaceRank:Init()
    if self._IsInitialized then
        return
    end
    self._IsInitialized = true
    self._RankBgs = { self.ImgRank01, self.ImgRank02, self.ImgRank03, self.ImgRank04 }
    self._RankImgs = { self.ImgRankNumber1, self.ImgRankNumber2, self.ImgRankNumber3 }
    self:_InitNameplates()
end

--endregion 格子初始化

--region 玩家信息刷新

function XUiGridRaceRank:Refresh(rankInfo)
    self:Init()
    rankInfo = rankInfo or {}
    self:_RefreshPlayerInfo(rankInfo)
    self:_RefreshHead(rankInfo.HeadPortraitId, rankInfo.HeadFrameId)
    self:_RefreshRank(rankInfo.Rank)
    self:_RefreshNameplates(rankInfo.RaceTitle)
end

function XUiGridRaceRank:_RefreshPlayerInfo(rankInfo)
    self.TxtName.text = rankInfo.Name or ""
    self.TxtGuildName.text = string.IsNilOrEmpty(rankInfo.GuildName)
        and XUiHelper.GetText("RaceNotGuild") or rankInfo.GuildName
    self.TxtPoint.text = rankInfo.Score or 0
end

---刷新玩家头像。格子只有静态头像节点，没有骨骼动画挂点，
---故关闭动态显示强制走静态图，否则配了动态头像的玩家会被通用接口清空静态路径。

---@param headPortraitId number|nil 玩家头像Id
---@param headFrameId number|nil 玩家头像框Id，格子无头像框节点，预留不消费
function XUiGridRaceRank:_RefreshHead(headPortraitId, headFrameId)
    if not self._OnHeadPortraitStaticSetHandler then
        self._OnHeadPortraitStaticSetHandler = handler(self, self.OnHeadPortraitStaticSet)
    end
    XUiHeadPortraitDisplayHelper.SetPlayerHeadOrFrame(headPortraitId, self._OnHeadPortraitStaticSetHandler, nil, false)
end

---静态头像资源回调，格子无特效挂点故不消费effectPath

---@param imgPath string 头像图片路径，无效头像时为空串
---@param effectPath string 头像特效资源路径
function XUiGridRaceRank:OnHeadPortraitStaticSet(imgPath, effectPath)
    --格子会被动态列表复用，通用接口在头像无效时也必定回调空串，交由封装清图并隐藏，避免残留上一个玩家的头像。
    XUiHeadPortraitDisplayHelper.ApplyImage(self.RImgHead, self.RImgHead, imgPath)
end

--endregion 玩家信息刷新

--region 排名图片刷新

---@param rank number|nil 玩家名次
function XUiGridRaceRank:_RefreshRank(rank)
    local isValid = type(rank) == "number" and rank > 0
        and rank < math.huge and rank == math.floor(rank)
    local bgIndex
    if isValid then
        bgIndex = rank <= TopRankCount and rank or CommonRankBgIndex
    end
    -- 固定遍历数量，避免缺失的组件中断数组遍历。
    for index = 1, CommonRankBgIndex do
        local image = self._RankBgs[index]
        if not XTool.UObjIsNil(image) then
            image.gameObject:SetActiveEx(index == bgIndex)
        end
    end

    local sprites = isValid and self._Control:GetRankSprites(rank) or {}
    for index = 1, RankNumberCount do
        local image = self._RankImgs[index]
        if not XTool.UObjIsNil(image) then
            local sprite = sprites[index]
            local hasSprite = not string.IsNilOrEmpty(sprite)
            image.gameObject:SetActiveEx(hasSprite)
            if hasSprite then
                image:SetSprite(sprite)
            end
        end
    end
end

--endregion 排名图片刷新

--region 铭牌生成与刷新

function XUiGridRaceRank:_InitNameplates()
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
function XUiGridRaceRank:_GetOrCreateNameplate(isChampion, index)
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
    local button = XUiHelper.Instantiate(template, self.NameplatePanel.transform)
    if XTool.UObjIsNil(button) then
        return nil
    end
    local gameObject = button.gameObject
    gameObject:SetActiveEx(false)
    --监听只在实例创建时绑定一次：格子走动态列表复用，放到刷新里会反复叠加。
    button:AddEventListener(handler(self, self.OnGridNameplateClick))
    item = { Button = button, GameObject = gameObject }
    items[index] = item
    return item
end

---@param raceTitle table|nil 服务器穿戴铭牌快照
function XUiGridRaceRank:_RefreshNameplates(raceTitle)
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

---两种样式共用同一处理函数：点哪一块打开的都是该玩家当前佩戴的全部头衔
function XUiGridRaceRank:OnGridNameplateClick()
    if XTool.IsTableEmpty(XMVCA.XRace:ExGetChatNameplateDetails(self._RaceTitle)) then
        return
    end
    if XTool.UObjIsNil(self._AnchorNameplate) then
        return
    end
    --列表惯性未停时锚点会继续位移，先停住再打开，避免详情贴靠错位。
    self.Parent:StopRankScroll()
    --榜单格子展示的都是他人头衔，不放开跳转铭牌设置的入口。
    XLuaUiManager.Open(RaceNameplateDetailUiName, self._RaceTitle, false, self._AnchorNameplate.transform)
end

--endregion 玩家详情交互

--region 格子导出

return XUiGridRaceRank

--endregion 格子导出
