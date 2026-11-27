---@class XUiGachaAlpha700Log : XLuaUi
local XUiGachaAlpha700Log = XLuaUiManager.Register(XLuaUi, "UiGachaAlpha700Log")

function XUiGachaAlpha700Log:OnAwake()
    self._PanelDic = {}
    self._PanelDataDic = {
        [1] = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Reward"), -- 奖励详情
        [2] = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Rule"), -- 基础规则
        [3] = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Detail"), -- 掉落详情
        [4] = require("XUi/XUiGachaAlpha700/Grid/XUiPanelGachaAlpha700Record"), -- 研发记录
    }
    self.BtnTab5.gameObject:SetActiveEx(false)
    self.Panel5.gameObject:SetActiveEx(false)
    self:InitButton()
    self:InitPanel()
end

function XUiGachaAlpha700Log:OnStart(gachaConfig, forceIndex)
    self._GachaConfig = gachaConfig
    self._CurIndex = forceIndex or 1
    local endTime = XFunctionManager.GetEndTimeByTimeId(gachaConfig.TimeId)
    self:SetAutoCloseInfo(endTime, function(isClose)
        if isClose then
            XLuaUiManager.RunMain()
            XUiManager.TipMsg(XUiHelper.GetText("ActivityAlreadyOver"))
        end
    end)
end

function XUiGachaAlpha700Log:OnEnable()
    self.PanelTabTc:SelectIndex(self._CurIndex)
end

function XUiGachaAlpha700Log:InitButton()
    self:RegisterClickEvent(self.BtnTanchuangClose, self.Close)
    self:RegisterClickEvent(self.BtnClose, self.Close)
end

function XUiGachaAlpha700Log:InitPanel()
    self.PanelTabTc:Init({ self.BtnTab1, self.BtnTab2, self.BtnTab3, self.BtnTab4 }, function(index)
        self:OnBtnTabClick(index)
    end)
    for index, panelClass in pairs(self._PanelDataDic) do
        self._PanelDic[index] = panelClass.New(self["Panel" .. index], self)
    end
end

function XUiGachaAlpha700Log:OnBtnTabClick(index)
    if not self._PanelDic[index] then
        XLog.Error("UiGachaAlpha700Log 无效页签: " .. tostring(index))
        return
    end
    for panelIndex, panel in pairs(self._PanelDic) do
        if panelIndex == index then
            panel:Open()
            panel:RefreshUiShow(self._GachaConfig)
        else
            panel:Close()
        end
    end
    self._CurIndex = index
    self:PlayAnimation("QieHuan")
end

return XUiGachaAlpha700Log
