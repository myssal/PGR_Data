--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7009036 : XBuffBase
---@field _hiddenEquipUUID number 已隐藏的左手刀实例，0 表示等待装备创建
local XBuffScript7009036 = XDlcScriptManager.RegBuffScript(7009036, "XBuffScript7009036", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local LEFT_HAND_EQUIP_ID = 700902

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否重新获得控制权
function XBuffScript7009036:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hiddenEquipUUID = 0
    self:TryHideLeftHandEquip()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 逻辑帧时间
function XBuffScript7009036:Update(dt)
    Base.Update(self, dt)
    if self._hiddenEquipUUID == 0 then
        self:TryHideLeftHandEquip()
    end
end

---@return nil
function XBuffScript7009036:Terminate()
    local hiddenEquipUUID = self._hiddenEquipUUID
    self._hiddenEquipUUID = 0
    if hiddenEquipUUID > 0 then
        local found, npc = self._proxy.Level:TryGetActor(self._uuid)
        if found and npc.Active and npc.IsLocalControl then
            local equip = npc:GetEquipById(LEFT_HAND_EQUIP_ID)
            if equip and equip.Active and equip.UUID == hiddenEquipUUID then
                self._proxy:SetNpcEquipHide(self._uuid, hiddenEquipUUID, false)
            end
        end
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript7009036:TryHideLeftHandEquip()
    local found, npc = self._proxy.Level:TryGetActor(self._uuid)
    if not found or not npc.Active or not npc.IsLocalControl then
        return
    end

    local equip = npc:GetEquipById(LEFT_HAND_EQUIP_ID)
    if equip and equip.Active then
        self._hiddenEquipUUID = equip.UUID
        self._proxy:SetNpcEquipHide(self._uuid, self._hiddenEquipUUID, true)
    end
end

return XBuffScript7009036
