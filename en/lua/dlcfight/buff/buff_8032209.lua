--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032209 : XBuffBase
---@field _hasControl boolean 当前是否持有脚本控制权
---@field _chaosUUID number 本次关联的助战卡俄斯UUID，0表示尚未找到
---@field _pendingApply boolean 是否等待给卡俄斯添加隐身Buff
---@field _retryTime number 等待编队或角色创建的重试间隔
local BuffScript = XDlcScriptManager.RegBuffScript(8032209, "XBuffScript8032209", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHAOS_NPC_KIND = 7013
local CHAOS_HIDE_BUFF_ID = 7009002
local RETRY_INTERVAL = 0.2

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._hasControl = false
    self._chaosUUID = 0
    self._pendingApply = true
    self._retryTime = 0
end

---@param isGainControl boolean 是否因接管控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hasControl = true
    self._pendingApply = true
    self._retryTime = 0
    -- 接管时只认领已有目标；初始化不执行添加Buff的Magic。
    if isGainControl and self._chaosUUID == 0 then
        self._chaosUUID = self:FindChaosNpc()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 逻辑帧间隔，单位为秒
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._hasControl or not self._pendingApply or dt <= 0 then
        return
    end
    self._retryTime = self._retryTime - dt
    if self._retryTime > 0 then
        return
    end
    self._retryTime = RETRY_INTERVAL
    local proxy = self._proxy
    local chaosUUID = self._chaosUUID
    if chaosUUID == 0 or not proxy:CheckNpc(chaosUUID) then
        chaosUUID = self:FindChaosNpc()
    end
    if chaosUUID == 0 then
        return
    end
    -- 先记录目标和完成标记，避免添加事件重入时漏掉移除责任。
    self._chaosUUID = chaosUUID
    self._pendingApply = false
    if not proxy:CheckBuffByKind(chaosUUID, CHAOS_HIDE_BUFF_ID) then
        proxy:ApplyMagic(self._uuid, chaosUUID, CHAOS_HIDE_BUFF_ID, 1)
    end
end

---@return nil
function BuffScript:CancelControl()
    -- 控制权交接不等于Buff移除，不在这里提前解除隐身。
    self._hasControl = false
    Base.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    local hasControl = self._hasControl
    local chaosUUID = self._chaosUUID
    self._hasControl = false
    self._pendingApply = false
    self._chaosUUID = 0
    self._retryTime = 0
    if hasControl and chaosUUID ~= 0 and self._proxy:CheckNpc(chaosUUID) then
        -- 使用原来绑定的UUID，玩家切人后也不会误移除其它编队角色的Buff。
        self._proxy:RemoveBuff(chaosUUID, CHAOS_HIDE_BUFF_ID)
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---从持有者所属编队寻找卡俄斯，包含后台助战，不使用全场NPC或当前主控筛选。
---@return number 卡俄斯UUID，0表示暂未找到
function BuffScript:FindChaosNpc()
    local proxy = self._proxy
    if not proxy:CheckNpc(self._uuid) then
        return 0
    end
    local holder = proxy.Level:GetActor(self._uuid)
    local controller = holder.OriginController or holder.Controller
    if not controller then
        return 0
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
    return chaosUUID
end

return BuffScript
