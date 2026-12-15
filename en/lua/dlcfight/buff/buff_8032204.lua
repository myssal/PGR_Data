--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032204 : XBuffBase
---@field _hasControl boolean 当前是否持有脚本控制权
---@field _chaosUUID number 已接管暂停标记的卡俄斯UUID，0表示尚未找到
---@field _retryTimer number 等待编队、角色创建或Buff同步的重试间隔
local BuffScript = XDlcScriptManager.RegBuffScript(8032204, "XBuffScript8032204", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHAOS_NPC_KIND = 7013
local CHAOS_PAUSE_BUFF_KIND = 8032203
local CHAOS_PAUSE_MAGIC_ID = 8032203
local RETRY_INTERVAL = 0.2

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- 同一编队内可能有多份8032204，最后一份结束时才移除卡俄斯的暂停标记。
---@type table<number, number>
local _chaosPauseCounts = {}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因获得控制权初始化
function BuffScript:ScriptInit(isGainControl)
    if self._hasControl then
        return
    end
    self._hasControl = true
    self._chaosUUID = 0
    self._retryTimer = 0
    -- 仅登记请求；首个逻辑帧添加8032203，避免初始化期间执行添加Buff的Magic。
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 逻辑帧间隔
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._hasControl or dt <= 0 then
        return
    end
    self._retryTimer = self._retryTimer - dt
    if self._retryTimer > 0 then
        return
    end
    self._retryTimer = RETRY_INTERVAL
    local proxy = self._proxy
    local chaosUUID = self._chaosUUID
    if chaosUUID ~= 0 then
        if proxy:CheckNpc(chaosUUID) then
            -- 已绑定后不再遍历编队；跨端添加未同步或标记被提前移除时补加。
            if not proxy:IsNpcDead(chaosUUID) and not proxy:CheckBuffByKind(chaosUUID, CHAOS_PAUSE_BUFF_KIND) then
                proxy:ApplyMagic(self._uuid, chaosUUID, CHAOS_PAUSE_MAGIC_ID, 1)
            end
            return
        end
        -- 角色对象被重建时释放旧UUID的计数，再从持有者编队寻找新对象。
        self:ReleaseChaosPause(false)
    end
    self:ApplyChaosPause()
end

---@desc 控制权交接只释放本端计数，不把仍有效的暂停标记提前移除。
function BuffScript:CancelControl()
    self._hasControl = false
    self._retryTimer = 0
    self:ReleaseChaosPause(false)
    BuffBase.CancelControl(self)
end

---@desc 8032204结束时移除本次控制的卡俄斯暂停标记。
function BuffScript:Terminate()
    self._hasControl = false
    self._retryTimer = 0
    self:ReleaseChaosPause(true)
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@desc 从Buff持有者自己的编队寻找7013，包含后台助战，不使用全场或当前主控角色筛选。
function BuffScript:ApplyChaosPause()
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) then
        return
    end
    local holder = proxy.Level:GetActor(npcUUID)
    local controller = holder.OriginController or holder.Controller
    if not controller then
        return
    end
    local enumerator = controller.AllPlayerNpcs:GetEnumerator()
    local chaosUUID = 0
    while enumerator:MoveNext() do
        local npc = enumerator.Current
        if npc.Template.Kind == CHAOS_NPC_KIND and not npc.IsDead and npc.BuffComponent then
            chaosUUID = npc.UUID
            break
        end
    end
    enumerator:Dispose()
    if chaosUUID == 0 then
        return
    end
    self._chaosUUID = chaosUUID
    local pauseCount = _chaosPauseCounts[chaosUUID] or 0
    _chaosPauseCounts[chaosUUID] = pauseCount + 1
    if not proxy:CheckBuffByKind(chaosUUID, CHAOS_PAUSE_BUFF_KIND) then
        proxy:ApplyMagic(npcUUID, chaosUUID, CHAOS_PAUSE_MAGIC_ID, 1)
    end
end

---@param removeBuff boolean 是否因8032204移除而撤销卡俄斯的8032203
function BuffScript:ReleaseChaosPause(removeBuff)
    local chaosUUID = self._chaosUUID
    if not chaosUUID or chaosUUID == 0 then
        return
    end
    self._chaosUUID = 0
    local pauseCount = _chaosPauseCounts[chaosUUID] - 1
    if pauseCount > 0 then
        _chaosPauseCounts[chaosUUID] = pauseCount
        return
    end
    _chaosPauseCounts[chaosUUID] = nil
    local proxy = self._proxy
    if removeBuff and proxy:CheckNpc(chaosUUID) then
        proxy:RemoveBuff(chaosUUID, CHAOS_PAUSE_BUFF_KIND)
    end
end

return BuffScript
