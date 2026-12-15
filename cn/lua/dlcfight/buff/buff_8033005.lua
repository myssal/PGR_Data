--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033005 : XBuffBase
---@field _hasControl boolean 当前是否持有脚本控制权
---@field _ptBlockApplied boolean 本实例是否已取得一层PT系统屏蔽
local BuffScript = XDlcScriptManager.RegBuffScript(8033005, "XBuffScript8033005", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_SYSTEM_FUNCTION = CS.StatusSyncFight.ESystemFunctionType.Haru2PowerTime

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
function BuffScript:ScriptInit(isGainControl)
    if self._hasControl then
        return
    end
    self._hasControl = true
    self._ptBlockApplied = false
    -- 关闭PT会同步触发结束事件，可能间接添加Buff；初始化只登记，首个逻辑帧再执行。
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 逻辑帧间隔
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._hasControl or self._ptBlockApplied then
        return
    end
    -- 每份Buff独立取得一层屏蔽；先记录，再调用，保证同步结束或移交时能成对释放。
    self._ptBlockApplied = true
    self._proxy:SetSystemFuncEntryEnable(PT_SYSTEM_FUNCTION, false)
end

---@desc 控制权移交时释放本端取得的屏蔽，新控制端获得控制权后重新取得。
function BuffScript:CancelControl()
    self._hasControl = false
    self:ReleasePTBlock()
    BuffBase.CancelControl(self)
end

---@desc Buff结束时只释放本实例的一层屏蔽，不解除其他来源的PT限制。
function BuffScript:Terminate()
    self._hasControl = false
    self:ReleasePTBlock()
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@desc 成对释放已取得的PT屏蔽；尚未执行关闭或已释放时不改变系统计数。
function BuffScript:ReleasePTBlock()
    if not self._ptBlockApplied then
        return
    end
    self._ptBlockApplied = false
    self._proxy:SetSystemFuncEntryEnable(PT_SYSTEM_FUNCTION, true)
end

return BuffScript
