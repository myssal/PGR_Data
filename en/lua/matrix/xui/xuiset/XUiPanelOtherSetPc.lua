local XUiPanelOtherSet = require("XUi/XUiSet/XUiPanelOtherSet")
---@class XUiPanelOtherSetPc : XUiPanelOtherSet
---@field private _lockRangeLevel number 面板暂存的锁定范围等级，点击保存后才写入本地设置。
local XUiPanelOtherSetPc = XClass(XUiPanelOtherSet, "XUiPanelOtherSetPc")
local XCursorHelper = CS.XPc.XCursorHelper
local XRLFightSettingsDLC = CS.StatusSyncFight.XRLFightSettingsDLC

function XUiPanelOtherSetPc:OnStart()
    self.Super.OnStart(self)
    self._IsDirtyPc = false
    self._CursorSizeIndex = XCursorHelper.CursorSizeIndex
    self._lockRangeLevel = XRLFightSettingsDLC.SearchRangeLevel
    self:InitPc()
end

function XUiPanelOtherSetPc:InitPc()
    self:InitCursorToggles()
    self:InitLockRangeToggles()
end

---初始化锁定范围选项，只暂存选中的等级，保存前不影响战斗索敌。
function XUiPanelOtherSetPc:InitLockRangeToggles()
    self:UpdateLockRangeToggles()
    self.TogLockRangeSmall.onValueChanged:AddListener(function(value)
        if value then
            self._lockRangeLevel = 1
        end
    end)
    self.TogLockRangeMedium.onValueChanged:AddListener(function(value)
        if value then
            self._lockRangeLevel = 2
        end
    end)
    self.TogLockRangeLarge.onValueChanged:AddListener(function(value)
        if value then
            self._lockRangeLevel = 3
        end
    end)
end

---按暂存等级刷新三个选项，不触发用户选择回调。
function XUiPanelOtherSetPc:UpdateLockRangeToggles()
    self.TogLockRangeSmall:SetIsOnWithoutNotify(self._lockRangeLevel == 1)
    self.TogLockRangeMedium:SetIsOnWithoutNotify(self._lockRangeLevel == 2)
    self.TogLockRangeLarge:SetIsOnWithoutNotify(self._lockRangeLevel == 3)
end

---每次打开面板时回读已保存的锁定范围，丢弃上次未保存的选择。
function XUiPanelOtherSetPc:GetCache()
    XUiPanelOtherSetPc.Super.GetCache(self)
    self._lockRangeLevel = XRLFightSettingsDLC.SearchRangeLevel
    self:UpdateLockRangeToggles()
end

---取消修改时恢复已保存的锁定范围和选中状态。
function XUiPanelOtherSetPc:CancelChange()
    XUiPanelOtherSetPc.Super.CancelChange(self)
    self._lockRangeLevel = XRLFightSettingsDLC.SearchRangeLevel
    self:UpdateLockRangeToggles()
end

function XUiPanelOtherSetPc:InitCursorToggles()
    self:UpdateCursorToggles()

    self.TogCursorSize_0.onValueChanged:AddListener(function()
        if self._RevertingCursorSize then
            return
        end
        if self.TogCursorSize_0.isOn then
            self._IsDirtyPc = true
            self._CursorSizeIndex = 0
        end
    end)

    self.TogCursorSize_1.onValueChanged:AddListener(function()
        if self._RevertingCursorSize then
            return
        end
        if self.TogCursorSize_1.isOn then
            self._IsDirtyPc = true
            self._CursorSizeIndex = 1
        end
    end)

    self.TogCursorSize_2.onValueChanged:AddListener(function()
        if self._RevertingCursorSize then
            return
        end
        if self.TogCursorSize_2.isOn then
            self._IsDirtyPc = true
            self._CursorSizeIndex = 2
        end
    end)
end

function XUiPanelOtherSetPc:UpdateCursorToggles()
    self.TogCursorSize_0.isOn = self._CursorSizeIndex == 0
    self.TogCursorSize_1.isOn = self._CursorSizeIndex == 1
    self.TogCursorSize_2.isOn = self._CursorSizeIndex == 2
end

function XUiPanelOtherSetPc:RevertCursorSetting()
    self._RevertingCursorSize = true
    self._CursorSizeIndex = 1
    self:UpdateCursorToggles()
    self._RevertingCursorSize = false
end

function XUiPanelOtherSetPc:SaveChange()
    XUiPanelOtherSetPc.Super.SaveChange(self)
    self._IsDirtyPc = false
    XCursorHelper.CursorSizeIndex = self._CursorSizeIndex
    XRLFightSettingsDLC.SearchRangeLevel = self._lockRangeLevel
    CS.XFightUiManager.NoUiMode = self._IsNoUiMode
end

function XUiPanelOtherSetPc:CheckDataIsChange()
    return self._IsDirtyPc
            or self._lockRangeLevel ~= XRLFightSettingsDLC.SearchRangeLevel
            or XUiPanelOtherSetPc.Super.CheckDataIsChange(self)
end

function XUiPanelOtherSetPc:ResetToDefault()
    XUiPanelOtherSetPc.Super.ResetToDefault(self)
    self:RevertCursorSetting()
    XCursorHelper.CursorSizeIndex = self._CursorSizeIndex
    -- 与其他战斗选项一致，恢复默认后仍由保存按钮确认。
    self._lockRangeLevel = XRLFightSettingsDLC.DEFAULT_SEARCH_RANGE_LEVEL
    self:UpdateLockRangeToggles()
end

return XUiPanelOtherSetPc