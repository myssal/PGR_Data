local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv5_1A 小节点（Mod1，FC节点）：FC期间开始释放【裁决辉迹I/II】，立刻额外获得颂奏层数
--FC前置（2026-10-10 用户明确）：LV5整层是FC节点，只有FC期间释放的裁决辉迹才给层——_inFullChain标记
--由Enter/FullChainHyperComputeEnd维护，对齐1055角色脚本 _isFullChainHyperComputeActive 的FC判断范式。
--给层方式（2026-10-10 用户定稿v4）：10531267是纯通知标记（不带层数、无Limit概念）——
--开始释放即寄单（CastActionBefore，不等放完），Char_1053签收时读本天赋本体(10531211)的等级现算层数
--（天赋级层/次，lv1~5=1/2/3/4/5层/次），极昼中也入账不丢弃；极昼中顶到满层的换组副作用由CoreManager极昼守卫压住。
---@class XBuffScript10531211 : XBuffBase
local XBuffScript10531211 = XDlcScriptManager.RegBuffScript(10531211, "XBuffScript10531211", Base)

local JudgementSkill1 = 1053032          --裁决辉迹I（对齐角色脚本 _skill32Id）
local JudgementSkill2 = 1053033          --裁决辉迹II（对齐角色脚本 _skill33Id）
local FcJudgementSongMarkBuff = 10531267 --[待配表] lv5_1A加层通知标记（纯信号不带层数，角色脚本签收即焚；Limit无要求，配1即可）

--[已废弃-待review] Init 初始化 _inFullChain 已废弃（2026-11-19：断线重连后buff走DeserializeScript+GainControl，不跑Init，
--_inFullChain=nil → FC期间裁决辉迹给层被 not nil 守卫静默拦死——QA"天赋重连后效果不生效"同型问题）：
--function XBuffScript10531211:Init()
--    Base.Init(self)
--
--    self._inFullChain = false
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--运行时状态初值必须放这里，重连后才能正常工作
function XBuffScript10531211:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._inFullChain = false            --当前是否在FC超算空间中（FC节点前置，对齐1055的 _isFullChainHyperComputeActive）
end

function XBuffScript10531211:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

-- FC状态标记维护（对齐1055角色脚本：进FC置true、结束置false；isResume断线恢复同样置true，无一次性收益无需区分）
function XBuffScript10531211:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._inFullChain = true
    --XLog.Warning("[天赋树Debug] lv5_1A 进入FC，裁决辉迹给层开启")
end

function XBuffScript10531211:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._inFullChain = false
    --XLog.Warning("[天赋树Debug] lv5_1A FC结束，裁决辉迹给层关闭")
end

-- 开始释放裁决辉迹I/II → 立刻寄加层通知（纯信号，层数由角色脚本按天赋等级现算）
function XBuffScript10531211:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= JudgementSkill1 and skillId ~= JudgementSkill2 then
        return
    end

    --FC节点前置：只有FC期间释放的裁决辉迹才给层
    if not self._inFullChain then
        --XLog.Warning("[天赋树Debug] lv5_1A 裁决辉迹不在FC期间，不给层: skillId =", skillId)
        return
    end

    --XLog.Warning("[天赋树Debug] lv5_1A 寄加层通知: skillId =", skillId)
    self._proxy:ApplyMagic(self._uuid, self._uuid, FcJudgementSongMarkBuff, 1)
end

return XBuffScript10531211
