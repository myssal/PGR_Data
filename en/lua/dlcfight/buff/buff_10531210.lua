local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv5_1 大节点（Mod1）：FullChain联动（大节点恒定1级，不读GetBuffLevel）
--①进入FC（连锁超算空间开启）→ 刷新技能1/技能2当前CD + 颂奏层数直接补满12层
--②FC期间进入【极昼形态】→ 自动向全队（含自己）释放一次【长夜祈光】的治疗效果
--层数系统不直接碰：补满走"补满标记"buff 10531266，角色脚本签收后统一入账（触发正常的档位buff/换组/援助治疗连带）
--治疗magic复用长夜祈光本体（Mod1固定105308002+特效105306019/105306020，对齐角色脚本Skill31_healSelf/healTeam的magic选择）
--isResume=断线重连恢复FC：只恢复FC状态标记，不重复发一次性收益（刷CD/补满），对齐106101712的处理
---@class XBuffScript10531210 : XBuffBase
local XBuffScript10531210 = XDlcScriptManager.RegBuffScript(10531210, "XBuffScript10531210", Base)

local LivMod1 = 10535001                 --第一风格标记buff（对齐角色脚本 _LivMod1）
local CoreStateBuff = 105305002          --极昼形态标记buff
local Skill1CdRefreshMagic = 10531257    --[待配表] 修改技能组当前CD：技能1默认组105304，清零
local Skill2CdRefreshMagic = 10531258    --[待配表] 修改技能组当前CD：技能2默认组105305，清零
local FullSongMarkBuff = 10531266        --[待配表] 补满颂奏标记buff（角色脚本签收：读属性48算缺口→补满12层→即焚）
local TeamPrayerHealMagic = 105308002    --长夜祈光治疗magic（Mod1，对齐角色脚本 _skill31HealMagic）
local TeamPrayerHealEffect = 105306019   --队友受疗特效（对齐角色脚本 _healTeamEffect）
local SelfPrayerHealEffect = 105306020   --自己受疗特效（对齐角色脚本 _healSelfEffect）

--[已废弃-待review] Init 初始化 _inFullChain 已废弃（2026-11-19：断线重连后buff走DeserializeScript+GainControl，不跑Init，
--_inFullChain=nil → "FC期间进极昼自动全队祈光"被 not nil 守卫静默拦死——QA"天赋重连后效果不生效"同型问题）：
--function XBuffScript10531210:Init()
--    Base.Init(self)
--
--    self._inFullChain = false
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--运行时状态初值必须放这里，重连后才能正常工作
function XBuffScript10531210:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._inFullChain = false            --当前是否在FC超算空间中
end

function XBuffScript10531210:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 进入FC：刷新技能1/2 CD + 寄补满颂奏标记（一次性收益，isResume恢复不重复发）
-- 注意：FC进入事件会双通道触发两次（预测+同步确认，106101712有同款"重复进入保护"注释）——
-- 本函数天然幂等（刷CD两次=同一效果，补满标记签收按缺口入账），无需额外防重
function XBuffScript10531210:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._inFullChain = true
    if isResume then
        --XLog.Warning("[天赋树Debug] lv5_1 FC断线恢复（isResume），只恢复FC标记，跳过一次性收益")
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv5_1 非第一风格，跳过进FC收益")
        return
    end

    --XLog.Warning("[天赋树Debug] lv5_1 进入FC：刷新技能1/2 CD + 寄补满颂奏标记")
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1CdRefreshMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill2CdRefreshMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, FullSongMarkBuff, 1)
end

-- FC结束：清状态标记
function XBuffScript10531210:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._inFullChain = false
    --XLog.Warning("[天赋树Debug] lv5_1 FC结束")
end

-- FC期间进入极昼形态 → 自动全队长夜祈光（每次进极昼都触发；单FC内二次进极昼几乎不可能，不做次数锁）
function XBuffScript10531210:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= CoreStateBuff then
        return
    end

    if not self._inFullChain then
        --XLog.Warning("[天赋树Debug] lv5_1 进入极昼，但不在FC中，跳过全队祈光")
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv5_1 进入极昼，但非第一风格，跳过全队祈光")
        return
    end

    --XLog.Warning("[天赋树Debug] lv5_1 FC期间进入极昼：自动全队长夜祈光")
    self:TeamPrayerHeal()
end

-- 全队长夜祈光治疗效果：自己+所有存活队友（筛选逻辑对齐106101712的GetLivePlayerUuids）
function XBuffScript10531210:TeamPrayerHeal()
    self._proxy:ApplyMagic(self._uuid, self._uuid, TeamPrayerHealMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, SelfPrayerHealEffect, 1)
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid
            and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self._proxy:ApplyMagic(self._uuid, uuid, TeamPrayerHealMagic, 1)
            self._proxy:ApplyMagic(self._uuid, uuid, TeamPrayerHealEffect, 1)
            --XLog.Warning("[天赋树Debug] lv5_1 全队祈光命中队友: uuid =", uuid)
        end
    end
end

return XBuffScript10531210
