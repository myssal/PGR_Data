local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv7_1A 小节点（1~5级）：技能4【赤染棘冠】消耗极昼10/20/30/40/50%自身最大生命值，
--等效恢复队友（不含自己，用户定）20/40/60/70/80%最大生命值，并获得1层【奥义蓄能】
--触发=帧事件发送事件（动作1053034新增行：t=0.73s，条件=10581206，事件名 talentMod2Sk4Cost）——
--0.73s与技能生效帧对齐，打断不白付代价（帧事件F列不配=打断不执行）
--⭐扣血防致死（用户定：不允许自残致死，锁1血）：先挂瞬时锁1血10581267（0.5s）再发扣血magic，
--LockLife钳制自动留1血（XAttribComponent写入钳制）；10581267在场同时是lv7_1锁血检测的自残排除标记
--治疗=治疗Relink 10581256（K=1 useTargetAttrib=按队友各自最大生命，J=2000|4000|6000|7000|8000分级）
---@class XBuffScript10581206 : XBuffBase
local XBuffScript10581206 = XDlcScriptManager.RegBuffScript(10581206, "XBuffScript10581206", Base)

local InstantLockBuff = 10581267   --[待配表] 瞬时锁1血（添加Npc状态|43，Duration=0.5s，Limit=1，DyingRemove=1）
local SelfCostMagic = 10581257     --[待配表] 自残扣血（RealDamage真实伤害，J=hpPermyriad=1000|2000|3000|4000|5000=最大生命10~50%分级）
local TeamHealMagic = 10581256     --[待配表] 治疗Relink（G=0生命，H=3最大值，I=0，J=2000|4000|6000|7000|8000分级，K=1按队友最大生命，L=1）
local UltChargeBuff = 10581266     --[待配表] 奥义蓄能（lv7_1大节点的蓄能buff，本节点负责+1层）
local CostEventName = "talentMod2Sk4Cost" --[待配表] 帧事件发送事件名（动作1053034，t=0.73s，条件=10581206）
local LivMod2 = 10580005        --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxTalentLevel = 5

function XBuffScript10581206:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

-- 帧事件发送事件：赤染棘冠0.73s生效帧（条件=本天赋在场才发，表侧帧事件+条件buff开关）
function XBuffScript10581206:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid or eventName ~= CostEventName then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    --等级事件里现读（等级会变的场景不只在Init缓存）
    local level = self._proxy:GetBuffLevel() or 0
    level = math.min(math.max(level, 0), MaxTalentLevel)
    if level <= 0 then
        return
    end

    --①扣血：先瞬时锁1血（防自残致死+标记lv7_1跳过锁血判定），再发扣血magic
    self._proxy:ApplyMagic(self._uuid, self._uuid, InstantLockBuff, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, SelfCostMagic, level)
    --XLog.Warning("[天赋树Debug] Mod2 lv7_1A 赤染棘冠耗血: level =", level, "，消耗最大生命", level * 10, "%")

    --②治疗队友（不含自己）：存活筛选对齐lv9_1的TeamHolyPrayer
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid
            and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self._proxy:ApplyMagic(self._uuid, uuid, TeamHealMagic, level)
            --XLog.Warning("[天赋树Debug] Mod2 lv7_1A 治疗队友: uuid =", uuid)
        end
    end

    --③奥义蓄能+1层
    self._proxy:ApplyMagic(self._uuid, self._uuid, UltChargeBuff, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv7_1A 奥义蓄能+1")
end

return XBuffScript10581206
