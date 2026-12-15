--[[
    【脚本用途】
    8500060「霸体」主控 Buff：管理一个持续 8 秒的霸体状态。
    与「格挡 8500000」「闪避 8500030」结构对应（同一套三阶段动作、同类持续特效），
    但受击反馈不同：**不产生位移**，只播受击特效 + 模型顿帧（模型抖动由引擎自带的
    「命中部位骨骼抖动」负责，见下方说明）。

    【触发链路】
    状态树「霸体」分支 → XApplyMagic(8500060) → 本脚本生效。
    动作沿用 8500000（进入）/ 8500001（loop）/ 8500004（结束）三阶段。

    【进入时施加】
    8500063 身体特效、8500064 添加霸体（AddNpcState 27 霸体50）。
    ※ 不使用「霸体护盾」buff 8500062：霸体不做独立护盾，表现由 8500063（身体特效）承载。

    【受击反馈（每次「普通命中」，检测 CD 0.25 秒）】
    触发源：框架的子弹命中事件 OnMissileColliderNpc，且本次命中 result == EMissileCollideNpcResult.Normal
    （即没有被判成格挡/闪避的普通命中；三个机制互斥，不会同时存在）。
    1. 特效：施加 8500066（霸体盾牌受击特效）。
    2. 顿帧：施加 8500070（霸体顿帧，主效果 = PauseFrame；参数 倍率0 / 持续0.05秒 / 无淡入淡出
       = 直接停住 3 帧，按 60fps 折算），只缩放自己的动作速度。
    3. 位移：**不做位移**（与格挡后退、闪避侧移区分）。
    4. 有效持续时间 -1 秒（以出生时间为基准）※口径：霸体 1 秒 / 格挡 1 秒 / 闪避 2 秒。
    ※ 模型抖动：由引擎在子弹命中部位时自动播放（子弹表 ShakeHitType：1=必定生效 / 2=受击逻辑判定），
       lua 侧没有主动播放接口，因此这里不处理；若要"霸体下必定抖"，请在子弹表把 ShakeHitType 配成 1。

    【打断判定】
    与格挡一致：每帧检测当前动作是否仍处于 8500000 / 8500001 / 8500004 之一，
    跳出即判定被打断 → 停特效相关状态并移除主 Buff（本脚本随之结束）。

    【清理口径（Terminate）】
    移除 8500060（自身）/ 8500064（霸体）；
    8500063（身体特效）保留，与格挡/闪避口径一致。
    ※ 已去掉原 8500062（霸体护盾）的施加与清理（霸体不做独立护盾）。
]]

local Base = require("Buff/BuffBase/XBuffBase")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

-- ★★ Vector3 不是全局，必须在文件内声明（客户端用 UnityEngine，服务端用 HaruMath）
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

-- ★ 调试打印总开关：需要看运行日志时置 true（正式可置 false）
local DEBUG_LOG = true

-- ★ 日志输出：print 在本工程【不进控制台】，统一走 XLog（带 print 兜底）
local function LOGW(...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do parts[i] = tostring((select(i, ...))) end
    local text = table.concat(parts, " ")
    if XLog and XLog.Warning then XLog.Warning(text) else print(text) end
end

-- ★ 安全错误日志：XBuffBase 没有 LogError 方法（调用会抛 Lua 异常中断回调），统一用这个
local function LOGERR(text)
    if XLog and XLog.Error then
        XLog.Error(text)
    elseif XLog and XLog.Warning then
        XLog.Warning(text)
    else
        print(text)
    end
end

---@class XBuffScript8500060 : XBuffBase
local XBuffScript8500060 = XDlcScriptManager.RegBuffScript(8500060, "XBuffScript8500060", Base)

-- 霸体体系内的动作（与格挡/闪避共用同一套三阶段动作）
local GUARD_ACTION_IDS = { 8500000, 8500001, 8500004 }

function XBuffScript8500060:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    ------------配置------------
    -- 主控 Buff（本脚本挂载的那个）
    self._mainBuffId = 8500060

    -- 进入时施加的效果（两个都由表格承载，lua 只负责「加 buff id」）
    self._stateBuffIds = {
        8500063, -- ★ 初始只加这个（身体特效）
        -- ★ 8500064 等不再由 lua 加（本次口径：初始只加 63）
    }

    -- 受击表现
    self._hitEffectBuffId = 8500066 -- 霸体盾牌受击特效
    self._hitStopBuffId = 8500062 -- ★ 顿帧（本次口径：8500062）
    self._hitCd = 0.1 -- ★ 受击检测 CD（秒）：与格挡口径统一为 0.1
    -- ★★ 与格挡一致的计时器/结束流程参数（霸体【没有护盾】，故不涉及护盾的加/回收）
    self._presetTime = 8.0
    -- ★★【红光提前量】红光(8500076)比"时长到期"提前这么多秒进入，保证红光后还有时间走完
    --   「0.4s 延迟 + 1 秒可拼刀窗口 + 0.1s 余量」= 1.5s（没受击时也能提前进红光；受击时会按被扣时长再提前）
    self._redLead = 1.5
    self._timeLeft   = 8.0
    self._realTime   = 8.0
    self._cutPerHit  = 1.0
    self._cutTotal   = 0.0
    self._preParry   = false
    self._redTime    = 0.0
    self._windowActive = false
    self._windowEnd  = 0.0
    self._sent8500011 = false
    self._startTime  = -1
    self._armed      = false
    self._autoInterval = 1.5 -- ★ 定时器：无论是否被打，每 1.5 秒自动触发一次受击表现
    self._nextAutoTime = -1 -- 下次自动触发时间（首次 Update 初始化为 now + 1.5）
    self._hitCount = 0 -- ★ 触发次数（供 Terminate 判定：>0 则发 8500010）
    self._hitReduceTime = 0.5 -- ★ 霸体每次受击扣 0.5 秒（本次口径；格挡 1 秒 / 闪避 2 秒）

    -- ★ 拼刀（角力2.0）配置
    self._enableInteract = false -- ★已关闭（2026-09-24）：角力2.0 改走【动作 8500063 帧事件 850006301 → buff 8500400 → Buff_8500400.lua 里 Wrestle2Enter】；
                             --  这里保留旧"定时发起"路径但不再启用，避免与 8500400 重复发起 -- 总开关：若 Wrestle2Enter 未绑定给 lua，置 false 即可整体关闭
    self._wrestleCfgId = 8599 -- Wrestle2Config 里为 8503（BossNpcId=8503）新增的配置行 Id
    self._interactDelay = 5.0 -- 进入霸体满 5 秒后发起拼刀（阈值待策划最终确认）
    self._interactDone = false -- 本次霸体是否已发起过拼刀
    self._interactStartTime = -1 -- 进入霸体的时间（首次 Update 时记录）
    self._lastAttackerUUID = 0 -- 最近一次普通命中的发起者（= 玩家），作为拼刀目标

    -- ★★【拼刀模块（子弹对撞；8500300 系列 ←→ 弹刀 8500200 系列）】
    --   派发接口 = 状态树播动作 8500060（其帧事件 850006006 架设拼刀触发子弹 8500316，Tags=5 Interrupt）
    self._clashStateBuffId = 8500300   -- 拼刀状态（空 buff；状态树据此播动作 8500314）
    self._clashHeavyMarkId = 8500307   -- 拼刀·重（标记 buff）
    self._clashLightMarkId = 8500308   -- 拼刀·轻（标记 buff）
    self._windowImmuneBuffId = 8500312 -- 拼刀窗口免伤（添加 Npc 状态 28，1 秒）
    self._clashTriggerTags = { EGameplayTag.Missile_Parry_Trigger_Interrupt }  -- 打断型标签 ⇒ 拼刀
    self._clashHeavyCounterTags = {                                            -- 强反制 ⇒ 重拼刀
        EGameplayTag.Missile_Parry_Counter_Heavy,
        EGameplayTag.Missile_Parry_Counter_Medium,
    }
    self._clashStateHoldTime = 1.5     -- 拼刀状态保持时长（对齐动作 8500314 的 1.5s）
    self._clashStateEnd = 0.0          -- 到期时刻（0 = 无）
    self._applyCounterContext = true   -- 对撞成立时改写 context
    self._debugAllCounter = true       -- ★ 调试：打印每一次子弹对撞事件（排查"有没有触发"）
    -- 角色端拼刀动作：首选 G020 自建 8500315；播不出来自动退回角色自己已有的动作
    self._charActionEnabled = true
    self._charActionByNpcId = { [1052] = 8500315 }
    self._charActionId = 8500315
    self._charFallbackByNpcId = { [1052] = 105270 }   -- 七实：官方 CounterConfig.MultiParryActionID
    self._charFallbackActionId = 0
    self._charActionNotCheckFallback = true
    self._charActionCd = 0.2
    self._lastCharActionUUID = 0
    self._lastCharActionTime = -9999
    self._heavyCount = 0               -- 重拼刀次数
    self._lightCount = 0               -- 轻拼刀次数

    -- 被打断或死亡时的清理集合
    self._breakRemoveBuffIds = {
        8500060,
        8500064,
    }

    -- 正常结束时的清理集合
    self._normalRemoveBuffIds = {
        8500060,
    }

    ------------运行数据------------
    -- 是否已判定霸体被打断
    self._isBroken = false

    -- 上次受击处理时间（用于 0.25 秒 CD）
    self._lastHitTime = -9999

    -- ★ 调试统计：进入时间 / 累计扣减 / 表里基础时长
    self._bornTime = -1 -- 首次 Update 时记录（= 进入霸体的时间）
    self._totalReduceTime = 0 -- 累计被扣掉的时长（秒）
    self._baseDuration = 8.0 -- ★ 与 _presetTime 一致（表里 8500060 的 Duration 由策划同步） -- buff 8500060 在 BuffG015.tab 里的 Duration（秒）

    ------------执行------------
    -- 控制权接管时，已有 Buff 会随 Npc 状态同步，不重复施加。
    if not isGainControl then
        for _, buffId in ipairs(self._stateBuffIds) do
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
        end
    end
end

-- ======================= ★ 拼刀（子弹对撞；8500300 系列） =======================
-- 与弹刀（Buff_8500000 的 Sustain 分支）同思路；本模块只处理【打断型（Interrupt）】标签的拼刀。
-- 判定前事件由引擎在"我方触发盒 × 对方反制盒"相撞时派发（NpcBeforeTriggerCounter，byTarget）。
-- ★ 把 tag（table）打成可读字符串，排查用
local function TAGSTR(t)
    if type(t) ~= "table" then
        return tostring(t)
    end
    local p = {}
    for i, v in ipairs(t) do
        p[#p + 1] = tostring(v)
    end
    return "[" .. table.concat(p, ",") .. "]"
end

function XBuffScript8500060:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- ★ 调试：任何一次对撞事件都打一条（确认事件有没有来）
    if self._debugAllCounter then
        LOGW(string.format("[8500060][拼刀调试] 对撞事件 trigger=%s counter=%s trigTag=%s cntTag=%s missile=%s ctx=%s",
            tostring(triggerNpcUUID), tostring(counterNpcUUID), TAGSTR(triggerTag), TAGSTR(counterTag),
            tostring(triggerMissileTemplateId), tostring(contextId)))
    end

    if triggerNpcUUID ~= self._uuid then   -- 只处理"我方（怪）是触发方"的这次对撞
        return
    end
    if self._isBroken then
        return
    end

    -- ★★【霸体拼刀（85004 系列口径）】红光后 0.4s 起的 1 秒「可拼刀窗口」内，
    --    被「同 tag 子弹」对撞 ⇒ 给自己加 8500011（状态树看到 8500011 就跳去播 8500064）。
    --    ★口径（2026-09-24 更新）：只要"本怪自己放的检测球 8500463"被【敌人子弹】撞上就触发拼刀，
    --    【不校验对方子弹的 tag/类型】（原 Sustain=6 的类型判定已去掉，见下）
    if self._windowActive then
        if not self._sent8500011 then
            self._sent8500011 = true
            self:ApplyMagicLocal(8500011)   -- ★ 拼刀触发成功标记
            self:ApplyMagicLocal(8500453)    -- ★★ 超算空间（世界慢放 0.2 / 只有玩家不受影响 / 5 秒后自动恢复）
            LOGW("[8500060][霸体] ★拼刀触发 ⇒ 施加 8500011（状态树将跳转播 8500064）+ 8500453（超算空间）")
        end
        return   -- 走新口径，不再进入旧的 8500300 系列拼刀逻辑
    end

    -- ★★【停用旧 85003xx 拼刀逻辑（2026-09-24）】只保留上面的"存在8500011"新口径，
    do return end   -- ★停用旧 85003xx（用 do..end 包裹，保证 return 是块内最后一句）
    local isClash = GameplayTag.CSMatchAnyTag(triggerTag, self._clashTriggerTags)
    if not isClash then
        return
    end
    -- 重 / 轻：反制盒为 Heavy / Medium ⇒ 重；其余 ⇒ 轻
    local isHeavy = GameplayTag.CSMatchAnyTag(counterTag, self._clashHeavyCounterTags)
    self:EnterClashState(isHeavy, counterNpcUUID, contextId, triggerMissileTemplateId)
end

--- 进入拼刀状态：
---   ① 命令【对撞的角色】播拼刀硬直动作 8500315（角色端表现）
---   ② 怪自身加 8500300（拼刀状态）+ 8500307/8500308（重/轻标记）⇒ 状态树据此播动作 8500314
---   ③ 加 8500312（窗口免伤）  ④ SetTriggerCounterContextValue 让这次对撞"成立"
function XBuffScript8500060:EnterClashState(isHeavy, counterNpcUUID, contextId, triggerMissileTemplateId)
    if counterNpcUUID and counterNpcUUID ~= 0 then
        self._lastAttackerUUID = counterNpcUUID
    end
    -- ① 角色端
    self:ForceCharacterClashAction(counterNpcUUID)
    -- ② 怪自身：拼刀状态 + 轻重标记
    self:ApplyMagicLocal(self._clashStateBuffId)
    self:ApplyMagicLocal(isHeavy and self._clashHeavyMarkId or self._clashLightMarkId)
    if isHeavy then
        self._heavyCount = self._heavyCount + 1
    else
        self._lightCount = self._lightCount + 1
    end
    -- ③ 延长 1 秒窗口 + 独立计时（保证状态树有时间播完 8500314）
    local now = self._proxy:GetFightTime()
    self._clashStateEnd = now + self._clashStateHoldTime
    if self._windowEnd and self._windowEnd < self._clashStateEnd then
        self._windowEnd = self._clashStateEnd
    end
    -- ④ 免伤兜底 + 让对撞"成立"
    self:ApplyMagicLocal(self._windowImmuneBuffId)
    if self._applyCounterContext and contextId and contextId ~= 0 then
        pcall(function() self._proxy:SetTriggerCounterContextValue(contextId, true) end)
    end
    LOGW(string.format("[8500060][拼刀] ★子弹对撞(Interrupt) → 拼刀状态 8500300 轻重=%s 对撞方=%s missile=%s",
        isHeavy and "重" or "轻", tostring(counterNpcUUID), tostring(triggerMissileTemplateId)))
end

--- 摘掉拼刀状态与轻重标记（到期 / 打断 / 脚本结束 三处都调用）
function XBuffScript8500060:RemoveClashState()
    pcall(function()
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._clashStateBuffId, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._clashHeavyMarkId, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, self._clashLightMarkId, 0)
    end)
    self._clashStateEnd = 0.0
end

--- 施加 magic（给自身，防御式：失败只报错不影响本体）
function XBuffScript8500060:ApplyMagicLocal(magicId)
    if not magicId or magicId == 0 then
        return
    end
    local ok, err = pcall(function()
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, 1)
    end)
    if not ok then
        LOGERR(string.format("8500060 ApplyMagic(%d) 失败: %s", magicId, tostring(err)))
    end
end

--- 命令【角色】播拼刀动作（首选 8500315 → 后备角色已有动作；引擎内部走 RPC 同步到角色所在端）
function XBuffScript8500060:ForceCharacterClashAction(roleUUID)
    if not self._charActionEnabled then
        return false
    end
    if not roleUUID or roleUUID == 0 or roleUUID == self._uuid then
        return false
    end
    if not self._proxy:CheckNpc(roleUUID) or self._proxy:IsNpcDead(roleUUID) then
        return false
    end
    local okPlayer, isPlayer = pcall(function() return self._proxy:IsPlayerNpc(roleUUID) end)
    if okPlayer and isPlayer == false then
        LOGW("[8500060][拼刀] 对撞方不是玩家角色，跳过角色拼刀动作 UUID=" .. tostring(roleUUID))
        return false
    end
    local now = self._proxy:GetFightTime()
    if roleUUID == self._lastCharActionUUID and (now - self._lastCharActionTime) < self._charActionCd then
        return false
    end
    local npcId, tryList = self:GetCharClashActionIds(roleUUID)
    if #tryList == 0 then
        return false
    end
    self._lastCharActionUUID = roleUUID
    self._lastCharActionTime = now
    for i = 1, #tryList do
        local actionId = tryList[i]
        local ok, ret = pcall(function()
            return self._proxy:CastActionToTarget(roleUUID, actionId, self._uuid)
        end)
        if (not ok or not ret) and self._charActionNotCheckFallback then
            ok, ret = pcall(function()
                return self._proxy:CastSkillActionToNpcNotCheck(roleUUID, actionId, self._uuid, 0, 0)
            end)
        end
        if ok and ret then
            LOGW(string.format("[8500060][拼刀] ★已命令角色播拼刀动作 角色=%d(模板%d) 动作=%d%s",
                roleUUID, npcId, actionId, (i > 1 and "（后备动作）" or "（G020自建动作）")))
            return true
        end
    end
    LOGERR(string.format("拼刀角色动作下发失败 UUID=%d 模板=%d 尝试动作=%s（检查：动作是否在角色模板 SkillId 里）",
        roleUUID, npcId, table.concat(tryList, ",")))
    return false
end

--- 解析"角色该播的拼刀动作"：返回 (npcId, {首选, 后备})
function XBuffScript8500060:GetCharClashActionIds(roleUUID)
    local candidates = {}
    local ok, template = pcall(function() return self._proxy:GetNpcTemplate(roleUUID) end)
    if ok and type(template) == "table" then
        candidates[#candidates + 1] = tonumber(template.BaseNpcId)
        candidates[#candidates + 1] = tonumber(template.Id)
    end
    local npcId = 0
    for i = 1, #candidates do
        local id = candidates[i]
        if id and id ~= 0 and (self._charActionByNpcId[id] or self._charFallbackByNpcId[id]) then
            npcId = id
            break
        end
    end
    if npcId == 0 then
        npcId = candidates[1] or 0
    end
    local tryList = {}
    local primary = self._charActionByNpcId[npcId] or self._charActionId
    local backup = self._charFallbackByNpcId[npcId] or self._charFallbackActionId
    if primary and primary ~= 0 then
        tryList[#tryList + 1] = primary
    end
    if backup and backup ~= 0 and backup ~= primary then
        tryList[#tryList + 1] = backup
    end
    return npcId, tryList
end
-- ======================= 拼刀模块结束 =======================

-- 监听「子弹命中」事件（框架全局派发）：只处理「打到自己」且是普通命中（没被格挡/闪避）的场合。
function XBuffScript8500060:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- ★ 与闪避/格挡一致：主触发 3081，兜底 3038（8003 不再注册，如需回退取消注释）
    -- self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)

    -- ★ 双方子弹对撞（拼刀判定）⇒ 只监听"打在本怪身上"的这次判定
    pcall(function()
        -- ★已停用（2026-09-24）：8500300 系列「通用拼刀（子弹对撞）」模块暂缓 —— 它会在对撞时给角色下发动作 8500315，
    --   而 8500315 未登记进角色 SkillId（日志报"技能不存在 8500315 / 模板=0"），且与新的角力2.0（85004xx）重复。
    --   要重新启用：把下面这行取消注释，并把 8500315 登记到目标角色的 SkillId。
    -- ★已恢复（2026-09-24）：霸体拼刀改用 85004 系列口径 —— 红光后 0.4s 起的 1 秒窗口内，
    --   被「同 tag（Missile.Parry.Trigger.Interrupt）子弹」对撞 ⇒ 给自己加 8500011，状态树据此跳转播 8500064
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    end)
end

---@param contextId number @ 伤害上下文 Id
---@param missileUUID number @ 子弹 UUID
---@param launcherNpcUUID number @ 发起者 Npc UUID
---@param targetNpcUUID number @ 目标 Npc UUID（自己）
---@param result EMissileCollideNpcResult @ 命中结果（Normal=0 / Dodge=1 / Block=2）
---@param type number @ 格挡窗口类型
-- ★ 受击开始事件（3081）：与闪避/格挡一致的主触发 —— 转调既有受击处理体（result 按 Normal 处理）
function XBuffScript8500060:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    LOGW(string.format("[8500060][霸体] 受击开始事件 target=%s 自己=%s launcher=%s hitType=%s", tostring(targetUUID), tostring(self._uuid), tostring(launcherUUID), tostring(hitType)))
    if targetUUID ~= self._uuid then
        return
    end
    self:OnMissileColliderNpc(0, 0, launcherUUID, self._uuid, EMissileCollideNpcResult.Normal, 0)
end

-- ★ 兜底事件（3038）：与闪避/格挡一致
function XBuffScript8500060:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    if sourceUUID ~= self._uuid then
        return
    end
    self:OnMissileColliderNpc(0, 0, attackerUUID, self._uuid, EMissileCollideNpcResult.Normal, 0)
end

function XBuffScript8500060:OnMissileColliderNpc(contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
    Base.OnMissileColliderNpc(self, contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)

    -- 全局事件：只处理「打到自己」的普通命中
    if targetNpcUUID ~= self._uuid or result ~= EMissileCollideNpcResult.Normal then
        return
    end

    -- ★★ 与格挡一致的三道闸
    if not self._armed then return end                     -- 开始 0.5s 内不做反馈
    if self._sent8500011 then return end                   -- 已发过 8500011（技能结束）
    if self._windowActive then                             -- 红光后：只加 8500010 并重置 1 秒窗口
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500010, 1)
        self._windowEnd = self._proxy:GetFightTime() + 1.0
        LOGW("[8500060][霸体] 窗口内受击 → 施加 8500010 并重置窗口")
        return
    end
    -- ★ 记录最近一次普通命中的发起者（玩家）：作为拼刀的目标
    self._lastAttackerUUID = launcherNpcUUID

    -- ① 强制转向（先转向）：受击时立刻面朝攻击者（= 角色）
    --    优先「立即转向」LookAtPositionImmediately（瞬转，不会被动作的转向速度拖住），
    --    失败再退回 SetNpcFaceToNpc（平滑）；两者都失败只报错，不影响后续受击特效。
    local faceTarget = launcherNpcUUID
    if faceTarget == nil or faceTarget == 0 then
        faceTarget = self._lastAttackerUUID
    end
    LOGW("[8500060][霸体] 定时触发 转向 faceTarget=" .. tostring(faceTarget))
    if faceTarget ~= nil and faceTarget ~= 0 then
        local okImmediate = false
        local okPos, targetPos = pcall(function()
            return self._proxy:GetNpcPosition(faceTarget)
        end)
        if okPos and targetPos then
            okImmediate = pcall(function()
                self._proxy:LookAtPositionImmediately(self._uuid, targetPos)
            end)
        end

        if okImmediate then
            LOGW("[8500060][霸体] 强制转向(瞬转) 面朝=" .. tostring(faceTarget))
        else
            local okFace = pcall(function()
                self._proxy:SetNpcFaceToNpc(self._uuid, faceTarget)
            end)
            if okFace then
                LOGW("[8500060][霸体] 强制转向(平滑) 面朝=" .. tostring(faceTarget))
            else
                LOGERR("8500060 强制转向失败（LookAtPositionImmediately / SetNpcFaceToNpc 均不可用）")
            end
        end
    end

    -- ★ 打印：本次受击（普通命中）的当前状态（在 CD 判断之前打印，保证每次事件都有记录）
    self:LogArmorState("受击(普通命中)")
    if self._isBroken
        or not self._proxy:CheckNpc(self._uuid)
        or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    -- 受击 CD（0.25 秒）：同一时间窗口内只处理一次
    local now = self._proxy:GetFightTime()
    if now - self._lastHitTime < self._hitCd then
        return
    end
    self._lastHitTime = now

    -- ② 受击特效（后播放）：按表格规则直接施加 8500066（特效名 / 时长 / 是否重播 全由表格 8500066 行决定）
    --    —— lua 不做"先卸再上"等额外处理
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitEffectBuffId, 1)

    -- ② 顿帧：施加 8500070（主效果 PauseFrame，只缩放自己的动作速度）
    -- 同样先卸再上，保证每次受击都重新触发一次顿帧。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitStopBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitStopBuffId, 1)
    -- 受击特效与顿帧日志
    LOGW("[8500060][霸体] 受击触发：已施加受击特效 " .. tostring(self._hitEffectBuffId) .. " / 顿帧 " .. tostring(self._hitStopBuffId))
    -- ④ 模型抖动：lua 无主动接口（探测调用；未暴露则只打提示）
    local okShake = pcall(function()
        self._proxy:PlayBoneShake(self._uuid, "", 0.15, Vector3(0, 0, 0), 0)
    end)
    if not okShake then
        LOGW("[8500060][霸体] 模型抖动：lua 无接口 → 靠子弹表 ShakeHitType 或找程序暴露")
    else
        LOGW("[8500060][霸体] 模型抖动：已调用 PlayBoneShake")
    end

    -- ③ 本机制不做位移（抖动由引擎的命中部位骨骼抖动负责，见文件头说明）

    -- ④ 有效持续时间 -_hitReduceTime 秒（每次受击扣减；口径：每次 1 秒）
    -- ★ 与格挡一致：纯 lua 记账（不再改 buff 真实时长）
    self._realTime = self._realTime - self._cutPerHit
    self._cutTotal = self._cutTotal + self._cutPerHit
    LOGW(string.format("[8500060][霸体] 受击计时：t=%.2f 剩余计数=%.2f 已扣=%.2f", self._presetTime - self._timeLeft, self._realTime, self._cutTotal))

    -- ★ 扣时统计 + 打印：本次扣多少 / 累计扣多少 / 推算剩余 / 是否仍处于霸体状态
    self._totalReduceTime = self._totalReduceTime + self._hitReduceTime
    self:LogArmorState("受击")
end

-- ★ 定时器触发的一次受击表现：朝目标 → 受击特效 8500066（★只加不卸：不关闭旧特效）→ 顿帧 8500070（先卸再上）
function XBuffScript8500060:TimerHitRoutine()
    if self._isBroken or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end

    -- ① 强制转向：必须朝【目标】—— 优先索敌目标，取不到再退回最近攻击者
    local faceTarget = nil
    local okSearch, searchTarget = pcall(function()
        return self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
    end)
    if okSearch and searchTarget ~= nil and searchTarget ~= 0 then
        faceTarget = searchTarget
    else
        faceTarget = self._lastAttackerUUID
    end
    LOGW("[8500060][霸体] 定时触发 转向 faceTarget=" .. tostring(faceTarget))
    if faceTarget ~= nil and faceTarget ~= 0 then
        local okImmediate = false
        local okPos, targetPos = pcall(function()
            return self._proxy:GetNpcPosition(faceTarget)
        end)
        if okPos and targetPos then
            okImmediate = pcall(function()
                self._proxy:LookAtPositionImmediately(self._uuid, targetPos)
            end)
        end
        if not okImmediate then
            pcall(function()
                self._proxy:SetNpcFaceToNpc(self._uuid, faceTarget)
            end)
        end
    end

    -- ② 受击特效：先卸再上（保证每次重播）
    -- ★口径（2026-09-24）：受击特效【只加不卸】（不关闭旧特效）—— 原来的"卸"已停用：
    -- self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitEffectBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitEffectBuffId, 1)
    LOGW("[8500060][霸体] 已施加受击特效 " .. tostring(self._hitEffectBuffId))
    -- ③ 顿帧：先卸再上
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitStopBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitStopBuffId, 1)
    LOGW("[8500060][霸体] 已施加顿帧 " .. tostring(self._hitStopBuffId))
    -- ④ 模型抖动：⚠️ lua 侧【没有】主动接口（只有 SetNpcBoneShakeTimeScale 缩放）；
    --    这里做一次“探测调用”：若程序后续暴露 PlayBoneShake 给 lua，则此处直接生效；
    --    否则只打一条提示，抖动仍需靠【子弹表 ShakeHitType】或让程序暴露接口。
    local okShake = pcall(function()
        self._proxy:PlayBoneShake(self._uuid, "", 0.15, Vector3(0, 0, 0), 0)
    end)
    if not okShake then
        LOGW("[8500060][霸体] 模型抖动：lua 无接口（PlayBoneShake 未暴露）→ 靠子弹表 ShakeHitType 或找程序暴露")
    else
        LOGW("[8500060][霸体] 模型抖动：已调用 PlayBoneShake")
    end

    self._hitCount = self._hitCount + 1
    LOGW("[8500060][霸体] 定时触发 第" .. tostring(self._hitCount) .. "次")
end

-- 当前是否仍处于霸体体系的三个动作之一（三个动作之间来回切换也算「还在」）。
function XBuffScript8500060:IsInGuardActions()
    for _, actionId in ipairs(GUARD_ACTION_IDS) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, actionId) then
            return true
        end
    end

    return false
end

-- 霸体被打断：移除主 Buff（本脚本随之结束，剩余清理交给 Terminate）。
function XBuffScript8500060:BreakGuard()
    if self._isBroken then
        return
    end

    self._isBroken = true

    -- ★ 打印：霸体被打出状态（已跳出 8500000 / 8500001 / 8500004）
    self:LogArmorState("★被打出状态(BreakGuard)")

    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._mainBuffId, 0)
end

-- ★ 计时并（每次霸体只发起一次）拼刀：角力2.0 的 T位流程，由服务器状态机驱动
-- 目标 = self._lastAttackerUUID（最近一次普通命中它的玩家）；是否成功进入以 Wrestle2Start 世界事件为准（状态树可监听）
function XBuffScript8500060:TryStartWrestleByTimer()
    if not self._enableInteract or self._interactDone then
        return
    end

    local now = self._proxy:GetFightTime()
    if self._interactStartTime < 0 then
        self._interactStartTime = now
        return
    end

    if now - self._interactStartTime < self._interactDelay then
        return
    end

    self._interactDone = true
    if self._lastAttackerUUID == 0 then
        return
    end

    -- ★ 打印：发起拼刀（角力2.0），带"进入霸体到发起"的耗时
    self:DBG(
        "★发起拼刀 Wrestle2Enter",
        "目标玩家=", self._lastAttackerUUID,
        "配置Id=", self._wrestleCfgId,
        "进入霸体已过=", string.format("%.2f", (self._interactStartTime >= 0) and (self._proxy:GetFightTime() - self._interactStartTime) or -1)
    )

    -- 防御式调用：该 API 若未导出给 lua，只报错不影响霸体本体
    local ok, err = pcall(function()
        self._proxy:Wrestle2Enter(self._uuid, self._lastAttackerUUID, self._wrestleCfgId)
    end)
    if not ok then
        LOGERR("8500060 发起拼刀失败（Wrestle2Enter 可能未绑定给 lua）: " .. tostring(err))
    end
end

-- ★ 调试打印（开关见文件顶部 DEBUG_LOG）：统一前缀便于日志过滤
function XBuffScript8500060:DBG(...)
    if not DEBUG_LOG then
        return
    end

    LOGW("[8500060][霸体]", ...)
end

-- ★ 打印霸体状态：是否仍处于三动作（= 未被打出）/ 累计扣时 / 推算剩余 / 拼刀是否已发起
function XBuffScript8500060:LogArmorState(tag)
    if not DEBUG_LOG then
        return
    end

    local actionId = -1
    local ok, cur = pcall(function()
        local _, id = self._proxy:TryGetCurrentAction(self._uuid, 0, 0)
        return id
    end)
    if ok and cur then
        actionId = cur
    end

    LOGW(
        "[8500060][霸体]",
        tostring(tag),
        "仍在霸体状态=", tostring(self:IsInGuardActions()),
        "当前动作=", tostring(actionId),
        "累计触发=", string.format("%.2f", self._totalReduceTime),
        "推算剩余=", string.format("%.2f", self._baseDuration - self._totalReduceTime),
        "拼刀已发起=", tostring(self._interactDone)
    )
end

---@param dt number @ delta time
function XBuffScript8500060:Update(dt)
    -- ★ 已放弃定时器触发：改回【每次受击触发】（事件路径 OnMissileColliderNpc）

    -- ★★ 与格挡一致：首帧记时刻；开始 0.5 秒后开启受击反馈（霸体无护盾，故只开反馈）
    if self._startTime < 0 then
        self._startTime = self._proxy:GetFightTime()
    end
    if not self._armed and self._startTime > 0 and (self._proxy:GetFightTime() - self._startTime) >= 0.5 then
        self._armed = true
        LOGW("[8500060][霸体] 开始 0.5 秒 → 开启受击反馈")
    end

    -- ★★ 计时器：t = (8 - _timeLeft) >= 剩余受击计数(_realTime) ⇒ 进入结束流程（红光）
    self._timeLeft = self._timeLeft - dt
    if self._timeLeft < 0 then
        self._timeLeft = 0
    end
    if not self._preParry then
        if (self._presetTime - self._timeLeft) >= (self._realTime - (self._redLead or 0)) then   -- ★ 加红光提前量
            self._preParry = true
            self._redTime = self._proxy:GetFightTime()
            self._proxy:ApplyMagic(self._uuid, self._uuid, 8500076, 1)   -- ★ 红光（霸体专用 8500076，不是 8500015）
        self:ApplyMagicLocal(8500633)   -- ★★ 交互球：霸体=黄球 → 第3颗 高亮(3)（提示光 8500076 时）
            self._windowActive = true   -- ★★ 红光开始 ⇒ 关闭受击表现
            LOGW(string.format("[8500060][霸体] 进入结束流程(红光) t=%.2f 剩余受击计数=%.2f", self._presetTime - self._timeLeft, self._realTime))
        end
    else
        -- 红光后 0.4s ⇒ 开 1 秒窗口（霸体不回收护盾）
        if not self._windowEnd or self._windowEnd <= 0 then
            if self._proxy:GetFightTime() >= self._redTime + 0.4 then
                self._windowEnd = self._proxy:GetFightTime() + 1.0
                self:ApplyMagicLocal(8500010)   -- ★ 红光后 0.4s：加「触发攻击标记」
                LOGW(string.format("[8500060][霸体] 红光后0.4s ⇒ 施加8500010 + 开启 1 秒可拼刀窗口至 %.2f", self._windowEnd))
            end
        end
        -- 1 秒窗口内未受击 ⇒ 施加 8500011
        if self._windowActive and not self._sent8500011 and self._windowEnd > 0 and self._proxy:GetFightTime() >= self._windowEnd then
            self._sent8500011 = true
            -- ★ 口径（2026-09-24）：未触发【不发 8500011】—— 8500011 只用于「拼刀触发成功」标记
            LOGW("[8500060][霸体] 1 秒窗口内未受击 ⇒ 施加 8500011")
        end
    end
    Base.Update(self, dt)

    -- ★ 记录进入霸体的时间（调试打印用，只需一次）
    if self._bornTime < 0 then
        self._bornTime = self._proxy:GetFightTime()
        self:DBG("进入霸体", "t=", string.format("%.3f", self._bornTime), "基础时长=", self._baseDuration)
    end

    if self._isBroken then
        return
    end

    -- ★★ 与闪避/格挡一致：霸体【不做打断判定】—— 只由“时长到期 / 清场 buff”结束
    --     （原打断判定已停用；如需恢复，取消下面 4 行注释即可）
    -- if not self:IsInGuardActions() then
    --     self:BreakGuard()
    --     return
    -- end

    -- ★ 拼刀状态独立到期 ⇒ 摘掉 8500300 + 轻重标记（保证"状态树播完 8500314 之后"才摘）
    if self._clashStateEnd > 0 and self._proxy:GetFightTime() >= self._clashStateEnd then
        self:RemoveClashState()
        LOGW(string.format("[8500060][拼刀] 拼刀状态保持 %.2f 秒结束 ⇒ 已摘除 8500300 t=%.2f",
            self._clashStateHoldTime, self._proxy:GetFightTime()))
    end

    -- ★ 拼刀：进入霸体满 _interactDelay 秒后，对「最近攻击自己的玩家」发起角力2.0
    self:TryStartWrestleByTimer()
end

function XBuffScript8500060:Terminate()
    -- ★ 自然结束（未被打断 / 未死亡）：曾触发过 → 8500010（触发攻击）；否则 → 8500011（技能结束）
    local naturallyEnded = (not self._isBroken) and (not self._proxy:IsNpcDead(self._uuid))
    if naturallyEnded then
        local endBuffId = (self._hitCount > 0) and 8500010 or 0   -- ★口径（2026-09-24）：自然结束不再发 8500011（该 buff 只作"拼刀触发成功"标记，避免误跳 8500064）
        if endBuffId ~= 0 then self._proxy:ApplyMagic(self._uuid, self._uuid, endBuffId, 1) end
        LOGW("[8500060][霸体] 自然结束 → 施加 " .. tostring(endBuffId) .. "（0=不发；8500011 仅用于拼刀触发标记）")
    end
    -- ★ 打印：结束时的清理口径（打断/死亡 = 含 8500064 添加霸体；正常结束 = 保留 8500064 交给状态树）
    self:DBG(
        "结束(Terminate)",
        "清理口径=", (self._isBroken or self._proxy:IsNpcDead(self._uuid)) and "打断/死亡(含8500064)" or "正常结束(保留8500064)",
        "累计触发=", string.format("%.2f", self._totalReduceTime)
    )

    -- 注销子弹命中事件监听（全局事件），避免脚本结束后残留。
    self._proxy:UnregisterEvent(EWorldEvent.OnMissileColliderNpc)
    self._proxy:UnregisterEvent(EWorldEvent.OnNpcBeHitBegin)
    self._proxy:UnregisterEvent(EWorldEvent.NpcDodge)

    -- ★ 拼刀：注销对撞监听 + 摘掉拼刀状态/轻重标记
    pcall(function()
        self._proxy:UnregisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    end)
    self:RemoveClashState()

    -- Npc 已不存在时不再清理 Buff，避免空引用。
    if self._proxy:CheckNpc(self._uuid) then
        local removeIds = self._normalRemoveBuffIds
        if self._isBroken or self._proxy:IsNpcDead(self._uuid) then
            removeIds = self._breakRemoveBuffIds
        end

        for _, buffId in ipairs(removeIds) do
            self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
        end
    end

    Base.Terminate(self)
end

return XBuffScript8500060
