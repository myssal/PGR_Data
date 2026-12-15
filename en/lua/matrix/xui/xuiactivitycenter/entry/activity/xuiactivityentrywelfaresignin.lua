local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiSignPrefabContent = require("XUi/XUiSignIn/XUiSignPrefabContent")
local XUiSClassConstructWelfare = require("XUi/XUiSClassConstructWelfare/XUiSClassConstructWelfare")

-- 签到轮次面板最大数量（与 XUiSignPrefabContent.MAX_COUNT 及子 Prefab 结构对齐）
local MAX_PANEL_ROUND_COUNT = 10

local XUiActivityEntryWelfareSignIn = XClass(XUiActivityEntryBase, "XUiActivityEntryWelfareSignIn")

--region 虚方法 override

---子 Prefab 加载路径改走签到表索引（主表 Prefab 列对该 Entry 不生效）：
---SubTableKey → Welfare.SubConfigId → SignIn.PrefabPath，签到轮次结构与 prefab 天然同源
---@param config table 主表整行
---@return string|nil
function XUiActivityEntryWelfareSignIn.GetSubPrefabPath(config)
    local welfareKey = tonumber(config.SubTableKey)
    if not XTool.IsNumberValid(welfareKey) then return nil end
    local welfareCfg = XSignInConfigs.GetWelfareConfig(welfareKey)
    if not welfareCfg or not XTool.IsNumberValid(welfareCfg.SubConfigId) then return nil end
    local signInCfg = XSignInConfigs.GetSignInConfig(welfareCfg.SubConfigId)
    return signInCfg and signInCfg.PrefabPath or nil
end

function XUiActivityEntryWelfareSignIn:OnInitContent()
    self:GetCommonComp("GotoBtn"):RegisterClick(self, self._OnGotoClick)
end

---子 Prefab 内容驱动按 Welfare.FunctionType 分派：
---普通签到（Sign）轮次节点分布在 PanelRound1~N 子级，委托 XUiSignPrefabContent；
---S 级新手礼包（SClassConstructNovice）是单礼包领取面板、没有 PanelRound，委托 XUiSClassConstructWelfare
function XUiActivityEntryWelfareSignIn:OnInitExtra()
    if self.GameObject then
        if self:_IsSClassConstruct() then
            self._SClassWelfare = XUiSClassConstructWelfare.New(self.GameObject, self.RootUi)
        else
            self._SignPrefabContent = XUiSignPrefabContent.New(self.GameObject, self.RootUi)
        end
    end
end

function XUiActivityEntryWelfareSignIn:OnRefreshExtra()
    local signInId = self:_GetSignInId()
    if not XTool.IsNumberValid(signInId) then return end

    if self._SClassWelfare then
        self._SClassWelfare:Refresh(signInId)
    elseif self._SignPrefabContent then
        self._SignPrefabContent:Refresh(signInId, true)
    end

    -- 加载签到全屏背景图（SignIn.tab FullScreenBg → Bg Comp SetFullScreenBg）
    local signCfg = XSignInConfigs.GetSignInConfig(signInId)
    if signCfg and not string.IsNilOrEmpty(signCfg.FullScreenBg) then
        self:GetCommonComp("Bg"):SetFullScreenBg(signCfg.FullScreenBg)
    end
end

---红点走活动中心红点树（主表 RedPointParam1=signInId），Entry 无需写红点代码

---把主表外键解析为 signInId（Welfare→SignIn 两级跳，规则归 Entry 自己）
---第一级：经面板 Control 通用单表加载器取 Welfare 表（SubTablePath 全路径）的 SubTableKey 行
---第二级：Welfare 行的 SubConfigId 即 signInId
---@return number signInId，无效返回 0
function XUiActivityEntryWelfareSignIn:_GetSignInId()
    local welfareRow = self:_GetWelfareRow()
    if not welfareRow or not XTool.IsNumberValid(welfareRow.SubConfigId) then
        return 0
    end
    return welfareRow.SubConfigId
end

---Welfare 行同时提供 SubConfigId（signInId）与 FunctionType（内容驱动类型），两处消费只取一次
---@return table|nil
function XUiActivityEntryWelfareSignIn:_GetWelfareRow()
    if not self.RootUi then return nil end
    local control = self.RootUi:GetControl()
    if not control then return nil end

    -- Welfare 表为 Int 主键，主表 SubTableKey 在 XTable 中为 string，需转 number
    local welfareKey = tonumber(self.Config.SubTableKey)
    if not welfareKey then return nil end

    -- Entry 自己知道第一级是 Welfare 表 → 直接传 XTable 映射类名字面量
    return control:GetSubTableRow(self.Config.SubTablePath, welfareKey, "XTableWelfare")
end

---@return boolean
function XUiActivityEntryWelfareSignIn:_IsSClassConstruct()
    local welfareRow = self:_GetWelfareRow()
    return welfareRow ~= nil
        and welfareRow.FunctionType == XAutoWindowConfigs.AutoFunctionType.SClassConstructNovice
end

--endregion

--region 生命周期

function XUiActivityEntryWelfareSignIn:OnHideContent()
    self:GetCommonComp("GotoBtn"):UnregisterClick()
    if self._SClassWelfare then
        self._SClassWelfare:OnHide()
    elseif self._SignPrefabContent then
        self._SignPrefabContent:OnHide()
    end
end

function XUiActivityEntryWelfareSignIn:OnShowContent()
    if self._SClassWelfare then
        self._SClassWelfare:OnShow()
    elseif self._SignPrefabContent then
        self._SignPrefabContent:OnShow()
    end
end

function XUiActivityEntryWelfareSignIn:OnDisposeExtra()
    if self.GameObject then
        for i = 1, MAX_PANEL_ROUND_COUNT do
            local panelRound = self.GameObject.transform:Find("PanelRound" .. i)
            if panelRound then
                panelRound.gameObject:SetActiveEx(false)
            end
        end
    end
    self._SignPrefabContent = nil
    self._SClassWelfare = nil
end

--endregion

return XUiActivityEntryWelfareSignIn
