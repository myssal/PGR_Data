--v2
local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv7_1 大节点（Shared双形态，恒定1级，不读GetBuffLevel）：【终焉审判】
--敌人OD状态结束进入长瘫痪（OD Break）时，对该目标施加【终焉审判】：全场友军对其增伤+25%，持续整个Break窗口
--实现=给boss挂易伤debuff 10531268（属性98易伤+2500直接配在buff行自己身上，修改属性类效果不需要单独的效果magic），
--boss侧承伤debuff天然覆盖全场友军；多Boss并存时各挂各的、各摘各的（_judgedTargets按目标独立管理）
--窗口结束=NpcODExitBreakAfter；boss窗口期内死亡该事件可能不发 → NpcDie兜底清集合（debuff随boss死亡自然消失，符合用户定：boss死亡清除所有相关debuff）
---@class XBuffScript10531212 : XBuffBase
local XBuffScript10531212 = XDlcScriptManager.RegBuffScript(10531212, "XBuffScript10531212", Base)

local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local MANAGER_BUFF_ID = 10531278
local JudgementDebuff = 10531268   --[待配表] 终焉审判debuff（挂boss：易伤+25%；Duration=-1由lua管移除；DyingRemove=1随boss死亡消失）

--[已废弃-待review] Init 初始化 _judgedTargets 已废弃（2026-11-19：断线重连后buff走DeserializeScript+GainControl，不跑Init，
--集合=nil → 窗口结束/目标死亡事件里索引 self._judgedTargets[targetUUID] 直接崩——QA"天赋重连后报错"同型问题）：
--function XBuffScript10531212:Init()
--    Base.Init(self)
--
--    self._judgedTargets = {}
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--运行时状态初值必须放这里，重连后才能正常工作
function XBuffScript10531212:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._judgedTargets = {}         --当前处于终焉审判中的目标集合 [targetUUID]=true（多Boss并存各自独立）
end

function XBuffScript10531212:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcODExitBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

-- OD结束进入长瘫痪 → 对该目标施加终焉审判
function XBuffScript10531212:OnNpcODBreakAfter(targetUUID)
    Base.OnNpcODBreakAfter(self, targetUUID)

    if not targetUUID or targetUUID == 0 then
        return
    end

    if not self._proxy:CheckNpc(targetUUID) then
        --XLog.Warning("[天赋树Debug] lv7_1 OD Break目标无效，跳过: targetUUID =", targetUUID)
        return
    end

    --XLog.Warning("[天赋树Debug] lv7_1 施加终焉审判: targetUUID =", targetUUID)
    self._proxy:ApplyMagic(self._uuid, targetUUID, JudgementDebuff, 1)
    self._judgedTargets[targetUUID] = true

    -- 原有效果不等待外挂；调试开关只控制日志。
    local proxy = self._proxy
    if proxy:CheckBuffByKind(targetUUID, MANAGER_BUFF_ID) then
        return
    end
    if IsDebug then
        Warning("[终焉审判外挂] 请求挂载", "sourceUUID", self._uuid, "targetUUID", targetUUID, "buffId", MANAGER_BUFF_ID)
    end
    proxy:ApplyMagic(self._uuid, targetUUID, MANAGER_BUFF_ID, 1)
end

-- Break窗口结束 → 只摘除该目标的终焉审判（其他还在Break中的boss不受影响）
function XBuffScript10531212:OnNpcODExitBreakAfter(targetUUID)
    Base.OnNpcODExitBreakAfter(self, targetUUID)

    if not self._judgedTargets[targetUUID] then
        return
    end

    --XLog.Warning("[天赋树Debug] lv7_1 终焉审判窗口结束，移除debuff: targetUUID =", targetUUID)
    if self._proxy:CheckNpc(targetUUID) then
        self._proxy:RemoveBuff(targetUUID, JudgementDebuff)
    end
    self._judgedTargets[targetUUID] = nil
end

-- boss窗口期内死亡：ODExitBreak可能不发，兜底清集合（debuff已随boss死亡自然消失，无需主动Remove）
function XBuffScript10531212:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if not self._judgedTargets[npcUUID] then
        return
    end

    --XLog.Warning("[天赋树Debug] lv7_1 终焉审判目标死亡，清集合: npcUUID =", npcUUID)
    self._judgedTargets[npcUUID] = nil
end

-- 玩家退出不结束Boss窗口；退窗、死亡仍由原事件和外挂回收。
function XBuffScript10531212:Terminate()
    Base.Terminate(self)
end

return XBuffScript10531212
