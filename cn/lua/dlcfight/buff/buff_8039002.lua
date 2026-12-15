--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8039002 : XBuffBase
---@field _ownsLock boolean 本实例是否持有一份锁定削韧引用
local BuffScript = XDlcScriptManager.RegBuffScript(8039002, "XBuffScript8039002", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local LOCK_BREAK_FLAG = 41 -- ENpcFlag.LockBreak，锁定削韧，不禁止韧性恢复。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function BuffScript:Ctor(proxy)
    self._ownsLock = false
end

---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._ownsLock then
        return
    end
    self._ownsLock = true
    -- 控制权接管时，标记计数已随Npc同步；只接管移除责任，不重复添加。
    if not isGainControl then
        self._proxy:AddNpcFlag(self._uuid, LOCK_BREAK_FLAG)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function BuffScript:Terminate()
    if self._ownsLock then
        self._ownsLock = false
        -- 只撤销本实例的一份引用，保留其他Buff或系统持有的锁定。
        self._proxy:RemoveNpcFlag(self._uuid, LOCK_BREAK_FLAG)
    end
    Base.Terminate(self)
end

return BuffScript
