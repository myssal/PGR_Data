local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv2_1A 小节点（Mod1）：进入【极昼形态】后，【苍色穹壁】CD-5s/级
---@class XBuffScript10531202 : XBuffBase
local XBuffScript10531202 = XDlcScriptManager.RegBuffScript(10531202, "XBuffScript10531202", Base)

local LivMod1 = 10535001               --第一风格标记buff（形态替换节点门槛，对齐角色脚本_LivMod1）
local CoreStateBuff = 105305002        --极昼形态标记buff
local ShieldCdReduceMagic = 10531252   --修改技能组当前CD（苍色穹壁，-5s/级，分级参数）
local MaxTalentLevel = 5

--[已废弃-待review] Init 缓存 _talentLevel 已废弃（2026-11-18：断线重连后buff走DeserializeScript+GainControl，不跑Init，缓存值=nil会在事件里崩）：
--function XBuffScript10531202:Init()
--    Base.Init(self)
--
--    local talentLevel = self._proxy:GetBuffLevel() or 0
--    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
--end

--[断线重连兼容] 天赋等级事件里现读（不依赖Init缓存；GetBuffLevel读buff实例等级，重连后由快照恢复，随时有效），106101714 同法
function XBuffScript10531202:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript10531202:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 进入极昼形态时，按天赋等级减苍色穹壁当前CD
function XBuffScript10531202:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= CoreStateBuff then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ShieldCdReduceMagic, talentLevel)
end

return XBuffScript10531202
