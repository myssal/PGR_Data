local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiSignCard = require("XUi/XUiSignIn/XUiSignCard")

---月卡购买：子 Prefab 复用福利面板的 Sign/SignCard.prefab（主表 Prefab 列直接指向），
---卡片内容由 XUiSignCard（普通 XClass 小面板，非 XUiNode）驱动；主表 SubTableKey 为 SignCard.tab 主键
local XUiActivityEntrySignCard = XClass(XUiActivityEntryBase, "XUiActivityEntrySignCard")

function XUiActivityEntrySignCard:OnInitExtra()
    self._SignCard = XUiSignCard.New(self.SubPrefabGo, self.RootUi)
end

---月卡数据要发请求，不能进 Center 的 Refresh 链（模块约定 Refresh 纯刷界面），
---改由显示时机 + 购买/跨天事件驱动
function XUiActivityEntrySignCard:OnGetLuaEvents()
    return {
        XEventId.EVENT_CARD_REFRESH_WELFARE_BTN,
        XEventId.EVENT_SIGN_IN_FIVE_OCLOCK_REFRESH,
    }
end

function XUiActivityEntrySignCard:OnNotify(evt)
    self:RefreshSignCard()
end

function XUiActivityEntrySignCard:OnShowContent()
    self._SignCard:OnShow()
    self:RefreshSignCard()
end

function XUiActivityEntrySignCard:RefreshSignCard()
    local signCardId = tonumber(self.Config.SubTableKey)
    self._SignCard:Refresh(signCardId, false, false)

    -- 底图走 SignCard.tab 配置（与福利面板同源），否则共享 Bg 无贴图会显示白块
    local signCardCfg = XSignInConfigs.GetSignCardConfig(signCardId)
    if signCardCfg and not string.IsNilOrEmpty(signCardCfg.FullScreenBg) then
        self:GetCommonComp("Bg"):SetFullScreenBg(signCardCfg.FullScreenBg)
    end
end

function XUiActivityEntrySignCard:OnDisposeExtra()
    if self._SignCard then
        self._SignCard:OnDestroy()
    end
    self._SignCard = nil
end

return XUiActivityEntrySignCard
