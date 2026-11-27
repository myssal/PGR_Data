local XUiSettleWin = require("XUi/XUiSettleWin/XUiSettleWin")
local XUiGridWinRole = require("XUi/XUiSettleWin/XUiGridWinRole")
local XUiPanelExpBar = require("XUi/XUiSettleWinMainLine/XUiPanelExpBar")
local XUiStageSettleSound = require("XUi/XUiSettleWin/XUiStageSettleSound")

--- 大好感DLC关卡结算：复用UiSettleWin预制体与流程，关卡数据取大世界侧
--- 大世界Stage没有传统StageInfo/按钮功能/经验等字段，覆写取数环节避免通用逻辑空引用
---@class XUiMainLineBWFavorStorySettle : XUiSettleWin
local XUiMainLineBWFavorStorySettle = XLuaUiManager.Register(XUiSettleWin, "UiMainLineBWFavorStorySettle")

function XUiMainLineBWFavorStorySettle:OnStart(data, cb, closeCb, onlyTouchBtn)
    self.WinData = data
    -- 大好感DLC关卡没有传统StageInfo，StageCfg直接取大世界配置，避免父类读取传统副本数据报错
    self.StageInfos = nil
    self.StageCfg = XMVCA.XBigWorldGamePlay:GetStageCfg(data.StageId, true)
    self.CurrentStageId = data.StageId
    self.CurrAssistInfo = data.ClientAssistInfo
    self.Cb = cb
    self.CloseCb = closeCb
    self.OnlyTouchBtn = onlyTouchBtn
    self.IsFirst = true
    self.Data = data
    self:InitInfo(data)
    XLuaUiManager.SetMask(true)
    self:PlayRewardAnimation()
    -- 大好感只显示点击继续，不展示"再次挑战"血清消耗，无需创建UiEncorePrice
    self.UiStageSettleSound = XUiStageSettleSound.New(self, self.CurrentStageId, true)
end

function XUiMainLineBWFavorStorySettle:SetBtnsInfo(data)
    -- 大好感关卡固定只显示点击继续按钮
    self.PanelTouch.gameObject:SetActiveEx(true)
    self.PanelBtns.gameObject:SetActiveEx(false)
end

function XUiMainLineBWFavorStorySettle:SetStageInfo(data)
    local stageConfig = XMVCA.XBigWorldGamePlay:GetStageCfg(data.StageId, true)
    self.TxtChapterName.text = ""
    self.TxtStageName.text = stageConfig and stageConfig.Name or ""
end

function XUiMainLineBWFavorStorySettle:InitRewardCharacterList(data)
    local charExp = data.CharExp or {}
    for i = 1, #charExp do
        local ui = CS.UnityEngine.Object.Instantiate(self.GridWinRole)
        local grid = XUiGridWinRole.New(self, ui)
        local charId = charExp[i].Id
        local isRobot = XRobotManager.CheckIsRobotId(charId)

        grid.Transform:SetParent(self.PanelRoleContent, false)
        if isRobot then
            grid:UpdateRobotInfo(charId)
        elseif XMVCA.XCharacter:GetCharacter(charId) then
            -- 玩家已拥有剧情角色：使用玩家当前头像与等级经验数据
            grid:UpdateRoleInfo(charExp[i], 0)
        else
            -- 玩家未拥有剧情角色：显示角色默认头像
            self:_UpdateDefaultRoleInfo(grid, charExp[i])
        end
        grid.GameObject:SetActiveEx(true)
    end
end

---未拥有角色时的结算展示：默认头像，等级经验按传入的默认数据。
---@param grid XUiGridSettleWinRole
---@param charExpData { Id:number, Level:number, Exp:number }
function XUiMainLineBWFavorStorySettle:_UpdateDefaultRoleInfo(grid, charExpData)
    local charId = charExpData.Id
    local level = charExpData.Level or 1
    local exp = charExpData.Exp or 0
    local maxExp = XMVCA.XCharacter:GetNextLevelExp(charId, level)
    grid.PlayerExpBar = grid.PlayerExpBar or XUiPanelExpBar.New(grid.PanelPlayerExpBar)
    grid.PlayerExpBar:LetsRoll(level, exp, maxExp, level, exp, maxExp, 0)
    grid.PlayerExpBar:SetShareTag(false)

    local icon = XMVCA.XCharacter:GetCharBigHeadIcon(charId)
    if icon then
        grid.RImgIcon:SetRawImage(icon)
    end
end

function XUiMainLineBWFavorStorySettle:UpdatePlayerInfo(data)
    if not data or not next(data) then return end

    local lastLevel = data.RoleLevel
    local lastExp = data.RoleExp
    local lastMaxExp = XPlayerManager.GetMaxExp(lastLevel, XPlayer.IsHonorLevelOpen())
    local curLevel = XPlayer.GetLevelOrHonorLevel()
    local curExp = XPlayer.Exp
    local curMaxExp = XPlayerManager.GetMaxExp(curLevel, XPlayer.IsHonorLevelOpen())
    local txtLevelName = XPlayer.IsHonorLevelOpen() and CS.XTextManager.GetText("HonorLevel") or nil
    -- 大好感关卡无经验产出，经验增量按0处理
    local addExp = 0
    self.PlayerExpBar = self.PlayerExpBar or XUiPanelExpBar.New(self.PanelPlayerExpBar)
    self.PlayerExpBar:LetsRoll(lastLevel, lastExp, lastMaxExp, curLevel, curExp, curMaxExp, addExp, txtLevelName)
end

function XUiMainLineBWFavorStorySettle:OnBtnBlockClick()
    -- 大世界Stage未配置跳转，直接关闭结算界面
    self:HidePanel()

    if self.CloseCb then
        self:CloseCb()
    end
end

return XUiMainLineBWFavorStorySettle
