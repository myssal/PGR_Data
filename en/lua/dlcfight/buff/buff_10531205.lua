local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv4_1A 小节点（Shared）：每次使用技能3【长夜祈光】时获得1层/级【备弹】
--链路（2026-10-10 用户定稿v3）：1053040(长夜祈光 t=0.6s)/1053041(苍色穹壁 t=1s) 帧事件发送 Lv4_missileCount
--（条件=10531205，表侧把门）→ 本脚本收 → 立刻给 天赋级 层备弹
--触发帧=技能真正生效的帧（与治疗同帧），不是按下瞬间——用户原则：不能光看释放还要看技能CD，防"按下被打断白嫖备弹"
--lv9_1C 特判（苍色穹壁视作技能3）由表侧条件控制：1053041 那行的条件应为 10531205&10531221
---@class XBuffScript10531205 : XBuffBase
local XBuffScript10531205 = XDlcScriptManager.RegBuffScript(10531205, "XBuffScript10531205", Base)

local BeidanBuff = 10531261            --备弹层数buff（与lv4_1同一资源）
local GainEventName = "Lv4_missileCount" --帧事件发送事件名（1053040 t=0.6s / 1053041 t=1s，表侧条件=10531205）
local MaxTalentLevel = 5

--[已废弃-待review] v2 的 CastActionBefore 方案常量（触发改帧事件后废弃）：
--local Skill3ActionId = 1053040         --技能3【长夜祈光】动作
--local Skill4ActionId = 1053041         --技能4【苍色穹壁】动作（lv9_1C 特判用）
--local Lv9_1CBuff = 10531221            --lv9_1C 天赋本体buff

--[已废弃-待review] Init 缓存 _talentLevel 已废弃（2026-11-18：断线重连后buff走DeserializeScript+GainControl，不跑Init，缓存值=nil会在事件里崩）：
--function XBuffScript10531205:Init()
--    Base.Init(self)
--
--    local talentLevel = self._proxy:GetBuffLevel() or 0
--    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
--end

--[断线重连兼容] 天赋等级事件里现读（不依赖Init缓存；GetBuffLevel读buff实例等级，重连后由快照恢复，随时有效），106101714 同法
function XBuffScript10531205:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript10531205:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    --[已废弃-待review] v2 注册：self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- 收到帧事件加层通知 → 立刻获得 天赋级 层备弹（上限仍由备弹buff表侧MaxStack控制）
function XBuffScript10531205:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid or eventName ~= GainEventName then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BeidanBuff, 1, 0, talentLevel)
    XLog.Warning("[天赋树Debug] lv4_1A 收到加层通知，备弹+层: skillId =", skillId, ", talentLevel =", talentLevel)
end

--[已废弃-待review] v2 实现（2026-10-10 触发时机从"施放按下"改为"帧事件发送事件"，用户定稿）：
--  function XBuffScript10531205:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
--      ...判定 skillId==1053040，或 1053041+CheckBuff(10531221) 特判，ApplyMagic 给层...
--  废弃原因：不能光看释放还要看技能CD——按下瞬间给层会被"打断白嫖"，挪到技能生效帧（帧事件）由表侧把门

--[已废弃-待review] v1 实现（2026-10-10 更早的治疗通知版）：
--  注册=EWorldEvent.NpcCure；按治疗magic集合{105308002,1053080023}过滤、0.5s防抖按cast去重。
--  废弃原因：治疗通知链路间接（要等治疗落地/多目标去重）

return XBuffScript10531205
