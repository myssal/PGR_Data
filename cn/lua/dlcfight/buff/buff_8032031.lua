--v7
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032031 : XBuffBase
---@field _transferred boolean 是否已将本次强化交给助战卡俄斯
---@field _retryTimer number 等待助战创建或添加结果同步的重试间隔
local BuffScript = XDlcScriptManager.RegBuffScript(8032031, "XBuffScript8032031", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_FULL_MAGIC_ID = 700990100 -- 纯PT充能，不添加Buff。
local CHAOS_NPC_KIND = 7013
local CHAOS_BREAK_BUFF_ID = 8032029
local BUFF_KIND = 8032031
local TRANSFER_RETRY_INTERVAL = 0.2
local PT_GAIN_CAPTION = "Caption10010833"

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function BuffScript:Ctor(proxy)
    self._transferred = false
    self._retryTimer = 0
end

---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 保留原有PT充能；控制权迁移不重复充能，初始化期间不添加其他Buff。
    if not isGainControl then
        self._proxy:ApplyMagic(self._uuid, self._uuid, PT_FULL_MAGIC_ID, 1)
        if self._proxy:IsPlayerNpc(self._uuid) then
            -- 仅在本次获得Buff时播放；Caption自带CV，控制权迁移不重复，字幕不排队以保持触发时机。
            self._proxy:PlayDramaCaption(PT_GAIN_CAPTION, false)
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if dt <= 0 or self._transferred then
        return
    end
    -- 热重载不会重新运行旧实例的Ctor；将本次新增字段初始化一次，兼容当前战斗中已有的8032031。
    if self._retryTimer == nil then
        self._retryTimer = 0
        self._transferred = false
    end
    self._retryTimer = self._retryTimer - dt
    if self._retryTimer > 0 then
        return
    end
    self._retryTimer = TRANSFER_RETRY_INTERVAL
    local proxy = self._proxy
    local npcUUID = self._uuid
    local holder = proxy.Level:GetActor(npcUUID)
    local controller = holder.OriginController or holder.Controller
    if not controller then
        return
    end
    -- 从持有者自己的编队寻找7013，包含后台助战；不误选其他玩家或Boss召唤的8036。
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
    if proxy:GetBuffStacks(chaosUUID, CHAOS_BREAK_BUFF_ID) == 0 then
        proxy:ApplyMagic(npcUUID, chaosUUID, CHAOS_BREAK_BUFF_ID, 1)
        if self._transferred then
            return
        end
        -- 跨端添加可能稍后同步；未确认之前保留8032031，以现有单层Buff限制安全重试。
        if proxy:GetBuffStacks(chaosUUID, CHAOS_BREAK_BUFF_ID) == 0 then
            return
        end
    end
    self._transferred = true
    -- 交接后移除8032031，允许后续重新添加并充能；它不再监听攻击或播放破韧反馈。
    proxy:RemoveBuff(npcUUID, BUFF_KIND)
end

---@return nil
function BuffScript:Terminate()
    self._transferred = true
    self._retryTimer = 0
    Base.Terminate(self)
end

return BuffScript
