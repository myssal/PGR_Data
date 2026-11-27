---@class XBigWorldSetAgency : XAgency
---@field private _Model XBigWorldSetModel
local XBigWorldSetAgency = XClass(XAgency, "XBigWorldSetAgency")
function XBigWorldSetAgency:OnInit()
    --初始化一些变量
end

function XBigWorldSetAgency:InitRpc()
    --实现服务器事件注册
    --XRpc.XXX
end

function XBigWorldSetAgency:InitEvent()
    self:AddAgencyEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_AFTER_ENTER_GAME, self._OnAfterEnterGame, self)
end

function XBigWorldSetAgency:RemoveEvent()
    self:RemoveAgencyEvent(XMVCA.XBigWorldService.DlcEventId.EVENT_AFTER_ENTER_GAME, self._OnAfterEnterGame, self)
end

function XBigWorldSetAgency:_OnAfterEnterGame()
    local setting = self._Model:GetSettingBySetType(XEnumConst.BWSetting.SetType.Graphics)
    if setting then
        setting:TryRecordDailyBigWorldSetting()
    end
end

---获取当前玩法设置界面的默认页签类型。
---@return number[]
function XBigWorldSetAgency:GetDefaultSetTypes()
    return XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDefaultSetTypes()
end

function XBigWorldSetAgency:IsMainLineWorld()
    return XMVCA.XBigWorldGamePlay:GetCurrentAgency():GetDataBelongType() == XEnumConst.BWDataBelong.MainLine
end

function XBigWorldSetAgency:OpenSettingUi()
    XMVCA.XBigWorldUI:Open(self:IsMainLineWorld() and "UiMainLineBWSet" or "UiBigWorldSet")
end

function XBigWorldSetAgency:SetSpecialScreenOff(value)
    self._Model:SetSpecialScreenOff(value)
end

function XBigWorldSetAgency:GetBigWorldShowInputMapIds()
    return self._Model:GetBigWorldShowInputMapIds()
end

return XBigWorldSetAgency