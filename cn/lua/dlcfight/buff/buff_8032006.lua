--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032006 : XBuffBase
---@field private _pendingSuperArmor boolean 是否等待首次更新添加霸体Buff
local XBuffScript8032006 = XDlcScriptManager.RegBuffScript(8032006, "XBuffScript8032006", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUPER_ARMOR_MAGIC_ID = 8038002

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8032006:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅首次添加时安排霸体；控制权转移不重复添加，初始化期间不嵌套添加Buff。
    self._pendingSuperArmor = not isGainControl and self._proxy:CheckNpc(self._uuid)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8032006:Update(dt)
    Base.Update(self, dt)
    if not self._pendingSuperArmor then
        return
    end

    -- 8032006为零时长Buff，在首次更新、自动移除前添加霸体；先标记避免同步重入。
    self._pendingSuperArmor = false
    local npcUUID = self._uuid
    self._proxy:ApplyMagic(npcUUID, npcUUID, SUPER_ARMOR_MAGIC_ID, 1)
end

function XBuffScript8032006:Terminate()
    self._pendingSuperArmor = false
    Base.Terminate(self)
end

return XBuffScript8032006
