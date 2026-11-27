local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv4_2 大节点（Shared）：【纯挚宣誓】派生窗口期间，普攻最后一段额外累积1层颂奏
--窗口buff双路径：无lv4_2B天赋=105305004(3s)，有lv4_2B天赋=10531265(8s)（帧事件条件互斥，表侧控制）
--大节点无等级成长，恒定1级
--加层不直接碰层数系统：挂【天赋加层标记】buff，由角色脚本统一走 CoreManager 入账（层数/UI/换组/援助治疗子弹不错乱）
---@class XBuffScript10531207 : XBuffBase
local XBuffScript10531207 = XDlcScriptManager.RegBuffScript(10531207, "XBuffScript10531207", Base)

local TalentSongAddMarkBuff = 10531262 --[待配表] 天赋加层标记buff（瞬时，可叠层，层数=要加的颂奏层数）
local Skill2ChainWindowBuff = 105305004 --纯挚宣誓派生窗口buff（无lv4_2B天赋路径，3s）
local TalentChainWindowBuff = 10531265  --[待配表] 纯挚宣誓派生窗口buff（有lv4_2B天赋路径，8s）
local CoreStateBuff = 105305002        --极昼形态标记buff（极昼期间不可累计颂奏）
local Atk06Id = 1053006                --普攻最后一段（对齐角色脚本 _atk06Id）
local SongEnergyMax = 120              --颂奏能量上限（属性48，10点=1层，上限12层）

function XBuffScript10531207:Init()
    Base.Init(self)
end

function XBuffScript10531207:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

-- 纯挚宣誓窗口内普攻尾段 → 额外+1层颂奏（标记中转，角色脚本入账）
function XBuffScript10531207:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or skillId ~= Atk06Id then
        return
    end

    --[天赋树Debug] 普攻尾段判定：把三道守卫的结果打出来（窗口=105305004或10531265任一在场）
    local hasWindow = self._proxy:CheckBuffByKind(self._uuid, Skill2ChainWindowBuff)
        or self._proxy:CheckBuffByKind(self._uuid, TalentChainWindowBuff)
    local inCoreState = self._proxy:CheckBuffByKind(self._uuid, CoreStateBuff)
    local songEnergy = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.CustomEnergyGroup1) or 0
    --XLog.Warning("[天赋树Debug] lv4_2 普攻尾段: hasWindow =", hasWindow, ", inCoreState =", inCoreState, ", songEnergy =", songEnergy)

    if not hasWindow then
        return
    end

    --极昼形态期间不可累计颂奏（对齐角色脚本叠层守卫）
    if inCoreState then
        return
    end

    if songEnergy >= SongEnergyMax then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, TalentSongAddMarkBuff, 1)
    --XLog.Warning("[天赋树Debug] lv4_2 触发成功，寄出加层标记 TalentSongAddMarkBuff =", TalentSongAddMarkBuff)
end

return XBuffScript10531207
