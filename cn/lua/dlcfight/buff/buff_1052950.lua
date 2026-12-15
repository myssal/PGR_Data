--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052950 : XBuffBase
---@field _meteorHitTargets table<number, table<number, boolean>>|false 陨星子弹各自的命中记录，结束时失效
local XBuffScript1052950 = XDlcScriptManager.RegBuffScript(1052950, "XBuffScript1052950", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local pairs = pairs
local max = math.max
local min = math.min
local EWorldEvent = EWorldEvent
local DmgReduction = ENpcAttrib.DmgReduction

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHARACTER_TEMPLATE_ID = 1052
local METEOR_MISSILE_ID = 10523209
local METEOR_DEBUFF_ID = 1052951
local MAX_TALENT_LEVEL = 5
local REDUCTION_PER_LEVEL = { 100, 150, 200, 250, 300 } -- 万分比，每层1%~3%。

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param missileUUID number
---@param targetNpcUUID number
---@param launcherNpcUUID number
function XBuffScript1052950:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if launcherNpcUUID ~= self._uuid or not targetNpcUUID or targetNpcUUID == 0
        or not self._proxy:CheckNpc(targetNpcUUID)
        or self._proxy:CompareNpcCamp(self._uuid, targetNpcUUID) then
        return
    end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= CHARACTER_TEMPLATE_ID then
        return
    end
    local found, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not found or missileId ~= METEOR_MISSILE_ID then
        return
    end

    -- 每颗子弹独立保存目标集合，避免并发陨星互相覆盖；子弹死亡后释放。
    local meteorHitTargets = self._meteorHitTargets
    local targets = meteorHitTargets[missileUUID]
    if not targets then
        targets = {}
        meteorHitTargets[missileUUID] = targets
    end
    if targets[targetNpcUUID] then
        return
    end
    targets[targetNpcUUID] = true
    local level = max(1, min(self._proxy:GetBuffLevel() or 1, MAX_TALENT_LEVEL))
    self._proxy:ApplyMagic(self._uuid, targetNpcUUID, METEOR_DEBUFF_ID, level)
end

---@param missileUUID number
function XBuffScript1052950:OnMissileDeadEvent(missileUUID)
    Base.OnMissileDeadEvent(self, missileUUID)
    self._meteorHitTargets[missileUUID] = nil
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript1052950:Terminate()
    Base.Terminate(self)
    self._meteorHitTargets = false
end

--------------------------------------------------------------------属性和伤害计算公式--------------------------------------------------------------------
---@param eventArgs ChangeDamageBeforeCalcEventArgs
function XBuffScript1052950:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    if not eventArgs or eventArgs.Target ~= self._uuid then
        return
    end

    -- 监听归属受击七实，不依赖攻击者的减伤Buff脚本在换主控后仍保留监听。
    local proxy = self._proxy
    local found, attacker = proxy.Level:TryGetActor(eventArgs.Launcher)
    if not found then
        return
    end

    -- Copy复用引擎缓冲列表；遍历期间只读取，结束后才修改本次伤害上下文。
    local buffs = attacker.BuffComponent:GetBuffTable():Copy()
    local reduction = 0
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Template.Id == METEOR_DEBUFF_ID and buff.IsAlive and not buff.IsEnd then
            local caster = buff.Caster
            if caster and caster.UUID == self._uuid then
                local level = max(1, min(buff.Lv, MAX_TALENT_LEVEL))
                reduction = reduction + REDUCTION_PER_LEVEL[level]
            end
        end
    end
    if reduction > 0 then
        proxy:AddDamageMagicContextValue(eventArgs.ContextId, DmgReduction, reduction, 0)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript1052950:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    local meteorHitTargets = self._meteorHitTargets
    if meteorHitTargets then
        for missileUUID in pairs(meteorHitTargets) do
            meteorHitTargets[missileUUID] = nil
        end
    else
        self._meteorHitTargets = {}
    end
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

return XBuffScript1052950
