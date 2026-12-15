local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv9_1 大节点（Mod1，恒定1级，不读GetBuffLevel）：进极昼强化下一次【长夜祈光】
--进入【极昼形态】→ 挂"强化武装"标记10531273（常驻直到放出长夜祈光才消耗，极昼结束不消失——
--2026-10-13 用户定稿方案A：可以攒着，极昼外放也生效）
--强化长夜祈光释放（CastActionAfter 动作1053040）→ 摘标记 + 全队存活玩家（含自己）获得【圣光祈祷】10531274：攻击力+30%，持续8s
--小节点联动：10531274落buff事件即信号，lv9_1A/1B/1C各自签收挂自己的buff，本脚本不关心
--苍色穹壁等效触发在 lv9_1C（Buff_10531221），且不消耗标记（用户定：苍色的治疗获得强化长夜，不占用技能3的长夜强化）
---@class XBuffScript10531218 : XBuffBase
local XBuffScript10531218 = XDlcScriptManager.RegBuffScript(10531218, "XBuffScript10531218", Base)

local LivMod1 = 10535001              --第一风格标记buff（对齐角色脚本 _LivMod1；本节点Mod1专属）
local CoreStateBuff = 105305002       --极昼形态标记buff
local PrayerAction = 1053040          --长夜祈光动作（事件SkillActionId=动作ID）
local ArmedMarkBuff = 10531273        --[已配表] 强化武装标记（Duration=-1，Limit=1，DyingRemove=0——2026-10-13用户定：死亡也保留强化，无图标纯标记）
local HolyPrayerBuff = 10531274       --[已配表] 圣光祈祷（属性1 param3=3000=攻击力+30%，Duration=8s，DyingRemove=0角色死亡不清，圣光祈祷系唯一带图标，AF=FxR4LifuMd010031Attack60Glow1 受益者随身特效）

function XBuffScript10531218:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

--[天赋树] 重连会恢复武装标记，但不会重跑它的按钮特效；拿回主控后重建现存标记。
function XBuffScript10531218:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    if not isGainControl then
        return
    end

    -- GainControl 正在遍历 Buff，延到后续脚本更新再摘挂。
    self._proxy:AddTimerTask(0, function()
        self:RestoreArmedMark()
    end)
end

function XBuffScript10531218:RestoreArmedMark()
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1)
        or not self._proxy:CheckBuffByKind(self._uuid, ArmedMarkBuff) then
        return
    end

    self._proxy:RemoveBuff(self._uuid, ArmedMarkBuff)
    self._proxy:ApplyMagic(self._uuid, self._uuid, ArmedMarkBuff, 1)
end

-- 进入极昼形态 → 挂武装标记（重复进极昼=重复挂，Limit=1天然幂等）
function XBuffScript10531218:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= CoreStateBuff then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv9_1 进入极昼，但非第一风格，跳过挂武装标记")
        return
    end

    --XLog.Warning("[天赋树Debug] lv9_1 进入极昼：挂武装标记")
    self._proxy:ApplyMagic(self._uuid, self._uuid, ArmedMarkBuff, 1)
end

-- 长夜祈光释放（CastActionAfter≈释放瞬间，用户确认可接受）→ 有标记则消耗并全队挂圣光祈祷
function XBuffScript10531218:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= PrayerAction then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv9_1 长夜祈光，但非第一风格，跳过: skillId =", skillId)
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, ArmedMarkBuff) then
        return  --没进过极昼的普通长夜祈光，正常流程（每次放技能3都会走到这，不打日志防刷屏）
    end

    XLog.Warning("[天赋树Debug] lv9_1 强化长夜祈光释放：消耗武装标记，全队挂圣光祈祷")
    self._proxy:RemoveBuff(self._uuid, ArmedMarkBuff)
    self:TeamHolyPrayer()
end

-- 全队存活玩家（含自己）挂圣光祈祷（存活筛选对齐lv5_1的TeamPrayerHeal/106101712）
function XBuffScript10531218:TeamHolyPrayer()
    self:ApplyHolyPrayer(self._uuid)
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid
            and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self:ApplyHolyPrayer(uuid)
            --XLog.Warning("[天赋树Debug] lv9_1 圣光祈祷命中队友: uuid =", uuid)
        end
    end
end

--[天赋树] 强制重建式挂法（2026-11-12）：先删后挂，保证每次触发都是全新实例、NpcAddBuff必发
--背景：表侧"刷新时间"模式重复挂只刷新不发事件（XBuffComponent.AddBuffInternal 刷新分支提前return），
--"覆盖"模式局测不生效（原因未查明）——小节点10531275/76/77全靠这个事件签收续期，必须保证它发。
--RemoveBuff同步生效（XBuffComponent.DoRemoveBuff 立即摘除查询表并发NpcRemoveBuff，无人监听274的移除无副作用），
--同帧紧跟ApplyMagic即为干净新建，与274表侧重复添加配置彻底解耦
function XBuffScript10531218:ApplyHolyPrayer(uuid)
    if self._proxy:CheckBuffByKind(uuid, HolyPrayerBuff) then
        self._proxy:RemoveBuff(uuid, HolyPrayerBuff)
    end
    self._proxy:ApplyMagic(self._uuid, uuid, HolyPrayerBuff, 1)
end

-- 天赋被移除 → 清残留武装标记
function XBuffScript10531218:Terminate()
    Base.Terminate(self)

    self._proxy:RemoveBuff(self._uuid, ArmedMarkBuff)
end

return XBuffScript10531218
