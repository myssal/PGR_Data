local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv5 大节点（恒定1级，不读GetBuffLevel）：FC联动节点（LV5整层是FC节点，所有效果前置=处于FC期间）
--效果①进入FC → 刷新技能4【赤染棘冠】CD（magic 10581253：G=技能组105806，I留空=原生清空）+ 立即获得1层【大颂奏】（存量10530804）
--  ⚠️这+1层大颂奏会天然触发LV2节点效果（用户定：存在即算"获得"）；isResume断线恢复跳过一次性收益
--  ⚠️扣CD时机=技能生效帧（前摇结束后）：进FC瞬间技能4还在前摇→此刻清CD会被随后的扣CD覆盖
--    → 挂起刷新标记 _pendingRefreshCd，等动作退出事件（NpcExitAction，扣CD已发生）补刷（2026-11-10 bug修复）
--效果②FC期间释放【赤染棘冠】（动作1053034）→ 立刻进入【极昼状态】：
--  不在极昼 → 挂标记A 10581262 → 帧事件三行（105303415/416/423，t=0.73s，条件=10581262）：
--    极昼开启105305002 + 裁决1标记1053050010（裁决I释放条件：1053.json 1053032=1053050010+105305002+空地）+ 发送事件coreMagicD120清12层
--  已在极昼 → 挂标记B 10581263 → Char_1053签收调RefreshCoreStateByTalent（+8s方案，与1形态FC连续进极昼一致），帧事件不触发
--  0.73s前被打断：标记A两秒自然过期，不进极昼不清层（帧事件F列不配=打断不执行）
--形态守卫：本节点Mod2专属（第二风格标记buff 10580005）
---@class XBuffScript10581204 : XBuffBase
local XBuffScript10581204 = XDlcScriptManager.RegBuffScript(10581204, "XBuffScript10581204", Base)

local LivMod2 = 10580005              --第二风格标记buff（对齐角色脚本 _LivMod2）
local CoreStateBuff = 105305002       --极昼形态标记buff
local Skill4Action = 1053034          --赤染棘冠动作（事件SkillActionId=动作ID；⚠️勿与技能ID 105834 混淆）
local RefreshCdMagic = 10581253       --[待配表] 修改技能组当前CD：G=105806（赤染棘冠组），I留空=原生清空当前CD
local GrandSongAddMagic = 10530804    --[存量] 大颂奏+1（修改属性值 49|1）
local EnterCoreStateMarkBuff = 10581262 --[待配表] FC赤染进极昼标记A（Duration=2s，Limit=1，DyingRemove=1，无图标）
local RefreshCoreStateMarkBuff = 10581263 --[待配表] 极昼刷新通知标记B（Duration=0即焚，Char_1053签收调RefreshCoreStateByTalent）

local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 -- EFullChainState.InHyperCompute

--[断线重连兼容] 接管时也走 ScriptInit；FC 状态在技能释放时现读，不依赖恢复事件。
function XBuffScript10581204:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._pendingRefreshCd = false       --[天赋树] 进FC时技能4前摇未结束（扣CD未发生）→ 挂起刷新，等动作退出后补刷
end

function XBuffScript10581204:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction) --[天赋树] 技能4前摇跨进FC的补刷出口
end

-- 进入FC → 效果①（isResume断线恢复不重复发一次性收益）
function XBuffScript10581204:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    if isResume then
        --XLog.Warning("[天赋树Debug] Mod2 lv5 断线恢复进FC，跳过一次性收益")
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        --XLog.Warning("[天赋树Debug] Mod2 lv5 进入FC，但非第二风格，跳过")
        return
    end

    --[天赋树] 技能4扣CD在生效帧（前摇结束后）：进FC瞬间技能4还在前摇 → 此刻清CD会被随后的扣CD覆盖
    --→ 挂起刷新标记，等动作退出事件补刷，保证刷在扣CD之后；大颂奏+1不受影响照常发
    local hasCurAction, curActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasCurAction and curActionId == Skill4Action then
        self._pendingRefreshCd = true
        --XLog.Warning("[天赋树Debug] Mod2 lv5 进FC时赤染棘冠前摇中：挂起CD刷新，等动作退出补刷")
    else
        self._proxy:ApplyMagic(self._uuid, self._uuid, RefreshCdMagic, 1)
        --XLog.Warning("[天赋树Debug] Mod2 lv5 进入FC：刷新赤染棘冠CD")
    end
    self._proxy:ApplyMagic(self._uuid, self._uuid, GrandSongAddMagic, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv5 进入FC：大颂奏+1")
end

function XBuffScript10581204:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._pendingRefreshCd = false --[天赋树] 兜底清挂起标记，防残留到下一次FC
    --XLog.Warning("[天赋树Debug] Mod2 lv5 FC结束")
end

--[天赋树] 补刷出口：进FC时挂起的技能4刷新，等动作退出（扣CD已发生）后补刷
--打断（isAbort）不区分：打断没扣CD，多刷一次清空也是无害的
function XBuffScript10581204:OnNpcExitActionEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if not self._pendingRefreshCd then
        return
    end

    if launcherId ~= self._uuid or skillId ~= Skill4Action then
        return
    end

    self._pendingRefreshCd = false
    self._proxy:ApplyMagic(self._uuid, self._uuid, RefreshCdMagic, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv5 赤染棘冠动作退出：补刷CD，isAbort=" .. tostring(isAbort))
end

-- 效果②FC期间开始释放赤染棘冠（CastActionBefore=开始释放即触发"立刻"进极昼，isAbort守卫）
function XBuffScript10581204:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= Skill4Action then
        return
    end

    local context = self._proxy:GetFullChainContext()
    if not context or not context.CurFullChainState
        or context.CurFullChainState:GetHashCode() ~= FULL_CHAIN_HYPER_COMPUTE_STATE then
        return  --非FC期间的赤染棘冠，正常流程（不打日志防刷屏）
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        --XLog.Warning("[天赋树Debug] Mod2 lv5 FC期间赤染棘冠，但非第二风格，跳过")
        return
    end

    if self._proxy:CheckBuffByKind(self._uuid, CoreStateBuff) then
        --已在极昼：挂刷新标记B（Char_1053签收→RefreshCoreStateByTalent +8s方案），帧事件条件不满足不触发
        self._proxy:ApplyMagic(self._uuid, self._uuid, RefreshCoreStateMarkBuff, 1)
        --XLog.Warning("[天赋树Debug] Mod2 lv5 极昼中放赤染棘冠：寄极昼刷新标记 10581263")
    else
        --不在极昼：挂进极昼标记A → 0.73s帧事件三行（极昼开启+裁决1标记+清12层）
        self._proxy:ApplyMagic(self._uuid, self._uuid, EnterCoreStateMarkBuff, 1)
        --XLog.Warning("[天赋树Debug] Mod2 lv5 FC期间赤染棘冠：挂进极昼标记 10581262，等0.73s帧事件")
    end
end

return XBuffScript10581204
