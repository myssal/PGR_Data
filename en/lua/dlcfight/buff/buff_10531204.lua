local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv4_1 大节点（Shared）：每次被动治疗【援助治疗】一位目标获得1层【备弹】(上限5层，表侧配)
--发射链路：技能1(光羽弥撒1053010/1053011)动作帧事件发送 talentlv4_LaunchMissile1~5（双形态共用，条件=天赋buff），
--第N颗仅在备弹≥N层时由本脚本发射（每层备弹=1颗）；发射ID双形态共用10531段，子弹ID按形态区分
--清层由表侧负责（技能1帧事件清全层），lua不消耗备弹
--[Mod2攒层补链路 2026-11-11] 每获得1层【大颂奏】获得5层【备弹】：Mod2无援助治疗（1053080012），原攒层链路在Mod2是死的；
--大颂奏(属性49)两条增长路径(30s计时/颂奏消耗累计)在Char_1053均已被_isMod2把门，天然只在Mod2触发，本段无需形态守卫
--大节点无等级成长，恒定1级
---@class XBuffScript10531204 : XBuffBase
local XBuffScript10531204 = XDlcScriptManager.RegBuffScript(10531204, "XBuffScript10531204", Base)

local BeidanBuff = 10531261            --备弹层数buff（纯标记，表侧配MaxStack=5）
local CoreHealHitMagic = 1053080012    --援助治疗瞬发命中magic（dot 1053080011 不计，避免每秒跳层）
local LivMod2 = 10580005               --第二风格标记buff（对齐角色脚本_LivMod2）
local GrandSongAttrib = ENpcAttrib.CustomEnergyGroup2 --大颂奏（属性49，Mod2专属资源）
local BeidanPerGrandSong = 5           --[Mod2攒层补链路] 每获得1层大颂奏→备弹+5层

--帧事件事件名 → 第N颗子弹
local LaunchEventIndex = {
    talentlv4_LaunchMissile1 = 1,
    talentlv4_LaunchMissile2 = 2,
    talentlv4_LaunchMissile3 = 3,
    talentlv4_LaunchMissile4 = 4,
    talentlv4_LaunchMissile5 = 5,
}

--发射ID（双形态共用10531段，对齐光羽1~5）
local BeidanLaunchIds = { 10531004, 10531005, 10531006, 10531007, 10531008 }
--子弹ID按形态区分：Mod1=10531段；Mod2=10581段（对齐既有光羽7~10的Mod2子弹规律）[待确认]
local BeidanMissileIdsMod1 = { 10531004, 10531005, 10531006, 10531007, 10531008 }
local BeidanMissileIdsMod2 = { 10581004, 10581005, 10581006, 10581007, 10581008 }

function XBuffScript10531204:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCure)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, GrandSongAttrib) --[Mod2攒层补链路]
end

-- 被动治疗一位目标（援助治疗瞬发命中）→ 备弹+1层（上限5层由表侧buff配置控制）
function XBuffScript10531204:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    --[天赋树Debug] lv4_1 攒层探针（QA反馈：治疗两名队友只+1层）：确认1053080012事件到达次数与launcher判定，联机回归后grep删除
    if magicId == CoreHealHitMagic then
        --XLog.Warning("[天赋树Debug] lv4_1 事件到达: launcherId =", launcherId, ", self._uuid =", self._uuid, ", targetId =", targetId, ", value =", value)
    end

    if launcherId ~= self._uuid or magicId ~= CoreHealHitMagic then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BeidanBuff, 1)
    --[天赋树Debug]
    --XLog.Warning("[天赋树Debug] lv4_1 备弹+1已发起, 当前层数 =", self._proxy:GetBuffStacks(self._uuid, BeidanBuff))
end

--[Mod2攒层补链路] 获得大颂奏（delta>0）→ 每1层给5层备弹（上限5层由表侧buff封顶，消耗不触发；属性49只在Mod2增长，天然形态隔离；进战赠送层也算——2026-11-11 用户定，与Mod2 LV2口径不同）
function XBuffScript10531204:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= GrandSongAttrib or delta <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BeidanBuff, 1, 0, BeidanPerGrandSong * delta)
    --XLog.Warning("[天赋树Debug] lv4_1 大颂奏获得→备弹: delta =", delta, ", BeidanPerGrandSong =", BeidanPerGrandSong, ", 当前备弹层数 =", self._proxy:GetBuffStacks(self._uuid, BeidanBuff))
end

-- 技能1帧事件通知：第N颗仅在备弹≥N层时发射（清层由表侧负责，lua只发不扣）
function XBuffScript10531204:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid then
        return
    end

    local index = LaunchEventIndex[eventName]
    if not index then
        return
    end

    local stacks = self._proxy:GetBuffStacks(self._uuid, BeidanBuff) or 0
    if stacks < index then
        return
    end

    --无锁定目标时第N颗不发（不清层，层数由表侧统一清）
    local lockTargetUuid = self._proxy:GetLockTarget()
    if not lockTargetUuid or lockTargetUuid == 0 then
        return
    end

    local missileIds = BeidanMissileIdsMod1
    if self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        missileIds = BeidanMissileIdsMod2
    end
    self._proxy:LaunchMissileToSearchTarget(self._uuid, lockTargetUuid, BeidanLaunchIds[index], missileIds[index], 1)
end

return XBuffScript10531204
