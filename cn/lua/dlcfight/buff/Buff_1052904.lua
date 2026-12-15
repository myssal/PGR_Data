--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------

local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript1052904 : XBuffBase
---@field _pendingThreatGain boolean 是否需要在首次更新时补充仇恨增益
local XBuffScript1052904 = XDlcScriptManager.RegBuffScript(1052904, "XBuffScript1052904", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

local STRONG_ATTACK_BUFF_ID = 1052254
local TAUNT_BUFF_ID = 105257
local THREAT_GAIN_MAGIC_ID = 1052822
local TAUNT_DAMAGE_MAGIC_ID = 1052823
local TAUNT_EXTRA_DURATION = 3

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XBuffScript1052904:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 初始化期间不添加Buff，首次更新再补；控制权恢复时以现有Buff为准。
    self._pendingThreatGain = not self._proxy:CheckBuffByKind(self._uuid, THREAT_GAIN_MAGIC_ID)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XBuffScript1052904:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if casterNpcUUID ~= self._uuid then
        return
    end
    if buffId == STRONG_ATTACK_BUFF_ID then
        -- 战吼额外强攻时长由二技能授予帧结算，这里只保留原有的嘲讽目标增伤。
        self._proxy:ApplyMagic(self._uuid, self._uuid, TAUNT_DAMAGE_MAGIC_ID, 1, 0, 0)
    elseif buffId == TAUNT_BUFF_ID then
        self._proxy:ChangeBuffTimeByTemplateId(TAUNT_BUFF_ID, TAUNT_EXTRA_DURATION, EBuffModifyType.Value, EBuffValueRefType.BornTime)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param dt number 帧间隔
function XBuffScript1052904:Update(dt)
    Base.Update(self, dt)
    if self._pendingThreatGain then
        self._pendingThreatGain = false
        self._proxy:ApplyMagic(self._uuid, self._uuid, THREAT_GAIN_MAGIC_ID, 1, 0, 0)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript1052904:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

return XBuffScript1052904
