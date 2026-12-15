local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiSignFirstRecharge = require("XUi/XUiSignIn/XUiSignFirstRecharge")

---首次采购：子 Prefab 取自 SignFirstRecharge.tab 的 PrefabPath（主表 Prefab 列为空），
---内容由 XUiSignFirstRecharge（普通 XClass 小面板，非 XUiNode）驱动；主表 SubTableKey 为 SignFirstRecharge.tab 主键
local XUiActivityEntrySignFirstRecharge = XClass(XUiActivityEntryBase, "XUiActivityEntrySignFirstRecharge")

function XUiActivityEntrySignFirstRecharge.GetSubPrefabPath(config)
    local cfg = XSignInConfigs.GetFirstRechargeConfig(tonumber(config.SubTableKey))
    return cfg and cfg.PrefabPath or nil
end

function XUiActivityEntrySignFirstRecharge:OnInitExtra()
    self._SignFirstRecharge = XUiSignFirstRecharge.New(self.SubPrefabGo, self.RootUi)
end

function XUiActivityEntrySignFirstRecharge:OnShowContent()
    self._SignFirstRecharge:OnShow()
    self:RefreshSignFirstRecharge()
end

function XUiActivityEntrySignFirstRecharge:OnHideContent()
    self._SignFirstRecharge:OnHide()
end

function XUiActivityEntrySignFirstRecharge:RefreshSignFirstRecharge()
    local configId = tonumber(self.Config.SubTableKey)
    self._SignFirstRecharge:Refresh(configId)

    -- 底图走 SignFirstRecharge.tab 配置，否则共享 Bg 无贴图会显示白块
    local cfg = XSignInConfigs.GetFirstRechargeConfig(configId)
    if cfg and not string.IsNilOrEmpty(cfg.FullScreenBg) then
        self:GetCommonComp("Bg"):SetFullScreenBg(cfg.FullScreenBg)
    end
end

function XUiActivityEntrySignFirstRecharge:OnDisposeExtra()
    if self._SignFirstRecharge then
        self._SignFirstRecharge:OnDestroy()
    end
    self._SignFirstRecharge = nil
end

return XUiActivityEntrySignFirstRecharge
