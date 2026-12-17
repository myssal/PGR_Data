--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033010 : XBuffBase
---@field _hasControl boolean 当前是否允许处理本次PT屏蔽清理
---@field _isProcessing boolean 是否正在清理，防止系统功能通知同步重入
local BuffScript = XDlcScriptManager.RegBuffScript(8033010, "XBuffScript8033010", BuffBase)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BUFF_KIND = 8033010
local PT_SYSTEM_FUNCTION = CS.StatusSyncFight.ESystemFunctionType.Haru2PowerTime
-- BindingFlags.Instance(4) | BindingFlags.NonPublic(32)，只读当前客户端的私有计数字典。
local INSTANCE_NON_PUBLIC_FLAGS = 36
local PT_DISABLE_COUNT_FIELD = "_funcEntryDisableDic"
local MAX_RELEASES_PER_UPDATE = 64

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    self._hasControl = true
    self._isProcessing = false
    -- 开放PT会同步通知系统功能和UI；初始化只登记，首个逻辑帧再执行清理。
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次逻辑帧间隔，单位为秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._hasControl or self._isProcessing then
        return
    end
    -- PT屏蔽计数仅存于客户端；不在服务器盲目循环发送开放请求。
    if not IsClient then
        self._hasControl = false
        XLog.Error("[Buff8033010] 当前不是客户端，无法读取PT屏蔽计数，本次不解除屏蔽。")
        self._proxy:RemoveBuffByKindAndCount(self._uuid, BUFF_KIND, 1)
        return
    end

    self._isProcessing = true
    local systemFuncManager = CS.StatusSyncFight.XFightClient.FightInstance.SystemFuncManager
    local countField = systemFuncManager:GetType():GetField(PT_DISABLE_COUNT_FIELD, INSTANCE_NON_PUBLIC_FLAGS)
    if not countField then
        self._hasControl = false
        self._isProcessing = false
        XLog.Error("[Buff8033010] 无法读取PT屏蔽计数字段，本次不解除屏蔽。")
        self._proxy:RemoveBuffByKindAndCount(self._uuid, BUFF_KIND, 1)
        return
    end

    local counts = countField:GetValue(systemFuncManager)
    local blockCount = self:GetPTBlockCount(counts)
    local releaseCount = 0
    while blockCount > 0 and releaseCount < MAX_RELEASES_PER_UPDATE do
        -- 只通过公开代理解除一层，使PT和UI收到原生变更通知，不直接改写私有计数。
        self._proxy:SetSystemFuncEntryEnable(PT_SYSTEM_FUNCTION, true)
        if not self._hasControl then
            return
        end
        releaseCount = releaseCount + 1
        -- 每解除一层后重新读取；计数已经归零时绝不多调用一次开放。
        blockCount = self:GetPTBlockCount(counts)
    end

    self._isProcessing = false
    if blockCount <= 0 then
        self._hasControl = false
        self._proxy:RemoveBuffByKindAndCount(self._uuid, BUFF_KIND, 1)
    end
    -- 超过单帧处理上限则保留Buff，下一帧继续检查；不影响其他功能及仅隐藏UI的计数。
end

---@return nil
function BuffScript:CancelControl()
    self._hasControl = false
    BuffBase.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._hasControl = false
    self._isProcessing = false
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param counts userdata 当前客户端系统管理器的功能屏蔽计数字典
---@return number PT功能屏蔽层数，字典中没有PT项时为0
function BuffScript:GetPTBlockCount(counts)
    local blockCount = 0
    local enumerator = counts:GetEnumerator()
    while enumerator:MoveNext() do
        local entry = enumerator.Current
        if entry.Key == PT_SYSTEM_FUNCTION then
            blockCount = entry.Value
            break
        end
    end
    -- 结束枚举后才允许修改计数，避免字典修改导致枚举失效；不跨帧持有C#枚举器。
    enumerator:Dispose()
    return blockCount
end

return BuffScript
