local XBigWorldSettle = require("XModule/XBigWorldInstance/Settle/XBigWorldSettle")

---@class XMainLineBWSettle : XBigWorldSettle 主线大世界副本结算
local XMainLineBWSettle = XClass(XBigWorldSettle, "XMainLineBWSettle")

function XMainLineBWSettle:Ctor()
    XBigWorldSettle.Ctor(self)

    -- 好感剧情结算数据：固定字段只构建一次，每次结算仅刷新关卡、玩家等级与剧情角色
    self._FavorStoryWinData = {
        CharExp = {},
        RoleExp = 0,
        RoleCoins = 0,
        StarsMap = {},
        UrgentId = 0,
        RewardGoodsList = {},
    }
    self._OnFavorStorySettleClosed = function()
        XMVCA.XBigWorldGamePlay:ExitWorld()
    end
end

---主线副本结算：好感剧情关卡胜利改用普通Stage结算界面，其余沿用通用结算。
function XMainLineBWSettle:DoSettle(settleData)
    if self:_IsFavorStorySettle(settleData) then
        -- Stage完成通知与副本结算指令可能都触发，避免重复打开
        if not XLuaUiManager.IsUiLoad("UiMainLineBWFavorStorySettle") then
            self:_OpenFavorStorySettlement()
        end
        return
    end
    XBigWorldSettle.DoSettle(self, settleData)
end

---本次副本结算是否为好感剧情关卡的胜利结算。
---@param settleData table|nil
---@return boolean
function XMainLineBWSettle:_IsFavorStorySettle(settleData)
    if not settleData or settleData.IsWin ~= true then
        return false
    end

    local gamePlayAgency = XMVCA.XBigWorldGamePlay
    if not gamePlayAgency:IsInGame() then
        return false
    end
    return XMVCA.XFavorability:IsFavorStoryLevel(gamePlayAgency:GetCurrentLevelId())
end

---好感剧情关卡结算：使用普通Stage结算界面（复用UiSettleWin预制体的专用界面），结算关闭后退出大世界。
function XMainLineBWSettle:_OpenFavorStorySettlement()
    local winData = self._FavorStoryWinData
    local stageId = XMVCA.XBigWorldGamePlay:GetCurrentStageId()
    winData.StageId = stageId
    winData.RoleLevel = XPlayer.GetLevelOrHonorLevel()
    winData.CharExp = self:_GetFavorStoryCharExpList(stageId)
    XLuaUiManager.Open("UiMainLineBWFavorStorySettle", winData, nil, self._OnFavorStorySettleClosed, true)
end

---好感剧情结算角色数据：取CharacterStory配置的剧情角色，玩家有该角色用玩家等级经验，没有则按1级默认数据展示。
---@param stageId number
---@return table[]
function XMainLineBWSettle:_GetFavorStoryCharExpList(stageId)
    local charExpList = {}
    local characterId = XMVCA.XFavorability:GetFavorStoryCharacterIdByStageId(stageId)
    if not XTool.IsNumberValid(characterId) then
        return charExpList
    end

    local character = XMVCA.XCharacter:GetCharacter(characterId)
    table.insert(charExpList, {
        Id = characterId,
        Level = character and character.Level or 1,
        Exp = character and character.Exp or 0,
    })
    return charExpList
end

return XMainLineBWSettle
