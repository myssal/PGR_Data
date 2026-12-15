--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500080 : XBuffBase
local XBuffScript8500080 = XDlcScriptManager.RegBuffScript(8500080, "XBuffScript8500080", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BALL_SLOT_MAX_COUNT = 6
local BALL_ACTIVE = 2
local BALL_HIGHLIGHT = 3
local RED_BALL = 1
local YELLOW_BALL = 3
local BREAK_MAGIC_BY_COLOR = { 8500029, 8500059, 8500089 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript8500080:InitEventCallBackRegister()
    BuffBase.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterUUID integer
---@param npcUUID integer
---@param buffTableId integer
---@param buffKinds table
---@param buffUUID integer
function XBuffScript8500080:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    BuffBase.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffUUID)
    -- 引擎在脚本初始化以后派发添加事件，只处理本次添加的Buff实例。
    if npcUUID ~= self._uuid or buffTableId ~= self._buffId or buffUUID ~= self._buffUUID then
        return
    end
    -- 仅对正在使用的激活球生效，待用主Buff不参与普通破防清理。
    if not self._proxy:CheckBuffByKind(self._uuid, 8500091) then
        return
    end
    local color = self._proxy:GetBuffLevel()
    local breakMagic = BREAK_MAGIC_BY_COLOR[color]
    if color < RED_BALL or color > YELLOW_BALL or not breakMagic then
        return
    end
    for slot = 1, BALL_SLOT_MAX_COUNT do
        local ball = self._proxy:GetBallSlotContext(slot, self._uuid)
        if ball.Color == color and (ball.State == BALL_ACTIVE or ball.State == BALL_HIGHLIGHT) then
            self._proxy:ApplyMagic(self._uuid, self._uuid, breakMagic, 1)
            return
        end
    end
end

return XBuffScript8500080
