--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033013 : XBuffBase
---@field _completed boolean 已处理本次触发，避免持续结束后来重新开启的PT
local BuffScript = XDlcScriptManager.RegBuffScript(8033013, "XBuffScript8033013", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_NONE_STATE = 0
local PT_END_STATE = 1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因接管控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._completed = isGainControl and self._completed == true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---原生PT结束可能触发其他Buff的增删，放在首次Update而非初始化期间执行。
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if self._completed then
        return
    end

    local proxy = self._proxy
    local npc = proxy.Level:GetActor(self._uuid)
    local controller = npc.OriginController or npc.Controller
    local useOwner = controller ~= nil and controller.Player ~= nil
    if not useOwner then
        -- Boss等非玩家单位没有小队PT，改为结束当前本端玩家的PT。
        controller = proxy.Level.CurrentController
    end
    if not controller or not controller.IsLocalController or not controller.Player then
        return
    end

    local player = controller.Player
    local powerTime = player.PowerTimeComponent
    if not powerTime or not powerTime.PowerTimeFSM then
        return
    end

    -- 在原生事件派发前锁存，防止重入或后续更新重复结束PT。
    self._completed = true
    if useOwner then
        local state = proxy:Haru2GetPTState()
        if state == PT_NONE_STATE or state == PT_END_STATE then
            return
        end
        -- 归属玩家一致时使用基本值参数的FastCall代理接口。
        if not proxy:Haru2SetPTStateOptimise(PT_END_STATE) then
            XLog.Error("[Buff8033013] 强制结束持有者所属玩家PT失败，持有者UUID/玩家UUID/原PT状态：", self._uuid, player.UUID, state)
        end
    else
        local state = powerTime.CurrentState
        if state == EHaru2PTState.None or state == EHaru2PTState.End then
            return
        end
        -- 代理PT接口绑定Boss归属，不能用于此分支；直接推进已定位玩家的原生状态机。
        if not powerTime.PowerTimeFSM:Switch(EHaru2PTState.End) then
            XLog.Error("[Buff8033013] 强制结束当前玩家PT失败，持有者UUID/玩家UUID/原PT状态：", self._uuid, player.UUID, state)
        end
    end
end

return BuffScript
