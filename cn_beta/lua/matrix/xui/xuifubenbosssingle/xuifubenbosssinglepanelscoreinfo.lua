local XUiPanelScoreInfo = require("XUi/XUiFubenBossSingle/XUiPanelScoreInfo")

---@class XUiFubenBossSinglePanelScoreInfo : XLuaUi
---囚笼讨伐值奖励独立面板（Ui.stab UiType=NormalPopup：不压栈下层，与 UiObtain 同栈，领奖弹窗可压在它上面）
---面板本体只做宿主：奖励档位列表/领取/进度的逻辑与数据全在 XUiPanelScoreInfo（数据走 Agency 直取，不依赖宿主 UI）
---入口：囚笼主面板"本周奖励"、活动中心幻痛囚笼任务按钮
local XUiFubenBossSinglePanelScoreInfo = XLuaUiManager.Register(XLuaUi, "UiFubenBossSinglePanelScoreInfo")

function XUiFubenBossSinglePanelScoreInfo:OnAwake()
    -- 面板根节点自带 UiObject（PanelScoreContent/GridBossScore/BtnBlock/TxtCurScore），奖励层直接挂在根上
    self._ScoreInfo = XUiPanelScoreInfo.New(self.Transform, self)
    -- 点遮罩关闭整个面板（而非只关奖励层）
    self._ScoreInfo:SetBlockClickCallback(function()
        self:Close()
    end)
end

function XUiFubenBossSinglePanelScoreInfo:OnDispose()
    self._ScoreInfo = nil
end

return XUiFubenBossSinglePanelScoreInfo
