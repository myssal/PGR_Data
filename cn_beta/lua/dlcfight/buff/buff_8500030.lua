--[[
    【脚本用途】
    8500030「闪避」主控 Buff：管理一个持续 8 秒的闪避状态。
    与「格挡 8500000」结构对应（同一套三阶段动作、同类特效、同样 0.25 秒受击 CD），差异见下。
    【与格挡的差异】
    1. 进入时多施加 8500031（闪避效果）：它的主效果 magic 是 NpcDodge，
       给怪物挂上框架的 Dodge 特殊状态 —— 命中会被判定为「闪避」，即无视受击。
       （框架里 Dodge/Block 只能由 Buff 的主效果 magic 添加，所以必须本脚本负责施加）
    2. 受击时不做后退，而是「向左或右横向位移 3 米 / 0.25 秒」（12 米/秒）；
       左右交替进行，首次选左还是选右在进入时随机决定。
       每次受击扣除的持续时间是 2 秒（格挡是 1 秒）。
    3. 不可被打断：不像格挡那样「跳出三动作就自尽」，
       只在持续时间耗尽（8 秒）或被 8500035 / 8500037（状态树收场）移除时结束。
       ⇒ 因此本脚本**刻意没有** IsInGuardActions / BreakGuard 这两段，收场完全交给时长与状态树。
    4. 触发事件不同：进入 Dodge 特殊状态后，框架**不再派发受击事件**（等于无敌），
       所以本脚本监听框架的「闪避成功」事件 EWorldEvent.NpcDodge
       （该事件是全局派发，处理时按 SourceUUID 过滤出自己）。
    【触发链路】
    状态树「闪避」分支 → XApplyMagic(8500030) → 本脚本生效。
    动作沿用 8500000（进入）/ 8500001（闪避 loop）/ 8500004（闪避结束）三阶段。
    ⚠️ 与格挡共用同一套动作，因此 8500000 与 8500030 必须互斥（表 Mutex 或状态树 8500037 清场），
       否则动作 8500000 首帧的 Magic|8500000 会在闪避期间也把格挡入口 buff 挂上。
    【清理口径（Terminate）】
    移除 8500030（自身）/ 8500031（Dodge 状态，必须收掉）/ 8500032（闪避护盾）/ 8500034（霸体）；
    8500033（身体特效）保留，与格挡保留 8500003 的口径一致。
]]
local Base = require("Buff/BuffBase/XBuffBase")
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
---@class XBuffScript8500030 : XBuffBase
local XBuffScript8500030 = XDlcScriptManager.RegBuffScript(8500030, "XBuffScript8500030", Base)
function XBuffScript8500030:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._tickCount = 0   -- ★★ 存活帧数（排查：脚本到底活多久）
    -- ★★ 侧移改由 Update 首帧调用（ScriptInit 阶段 _dashTotal 等字段还没赋值）    -- ★★ 排查标记：确认是否被反复触发（次数/时间点）
    LOGW("[8500030][闪避] 闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发闪避触发触发触发 t=" .. string.format("%.3f", self._proxy:GetFightTime()))
    ------------配置------------
    -- 主控 Buff（本脚本挂载的那个）
    self._mainBuffId = 8500030
    -- 进入闪避时施加的效果（三个特效都由表格承载，lua 只负责「加 buff id」）
    self._stateBuffIds = {
        8500031, -- 闪避效果（主效果 NpcDodge → Dodge 特殊状态）
        -- ★ 创建时【不施加】8500032（受击特效大）：只在受击时刷新，见 _shieldBuffId
        -- 8500032, -- 闪避护盾/受击特效大（特效名/挂点见表格该行）
        8500033, -- 身体特效（材质类，特效配置见表格该行）
        -- ★ 8500034（添加霸体）改由【动作表】加，lua 不再加
    }
    -- 受击表现
    self._hitEffectBuffId = 8500036 -- 闪避盾牌受击特效
    self._shieldBuffId = 8500032 -- 闪避护盾（受击时刷新一次，表现由表格承载）
    self._hitCd = 0.25 -- 受击检测 CD（秒）
    self._startTime = -1     -- ★ 进入时刻
    self._armed = false      -- ★ 是否已过 0.5 秒（未过 ⇒ 不加护盾、不做受击反馈）
    -- ★★ 计时器模型（不动 buff 真实时长，纯 lua 记账）
    self._presetTime = 8.0   -- A：预设时间
    self._timeLeft   = 8.0   -- B：倒计时（每帧 -dt，8→0）
    self._realTime   = 8.0   -- C：实际持续时间（每次受击 -1）
    self._cutPerHit  = 1.0   -- 每次受击扣减量（1 秒）
    self._cutTotal   = 0.0   -- C 被减去的总和
    self._sent8500011 = false
    self._autoInterval = 1.5 -- ★ 定时器：无论是否被打，每 1.5 秒自动触发一次受击表现
    self._nextAutoTime = -1 -- 下次自动触发时间（首次 Update 初始化为 now + 1.5）
    self._dashTotal = 2.5 -- ★ 横向位移距离（米）：本次口径 2.5 米
    self._dashSpeed = 12.0 -- 匀速速度：3 米 / 0.25 秒
    self._hitReduceTime = 1.0 -- ★ 每次受击扣 1 秒（纯 lua 计时，不改 buff 真实时长）
    -- 结束时必须移除的 Buff（8500033 身体特效保留）
    self._removeBuffIds = {
        8500030,
        8500031,
        8500032,
        8500034,
    }
    ------------运行数据------------
    self._lastHitTime = -9999 -- 上次受击处理时间（用于 0.25 秒 CD）
    -- 横向位移：剩余距离与单位方向
    self._dashLeft = 0
    self._dashDirX = 0
    self._dashDirZ = 0
    -- ★ 位移（方案 A）插值用：起点 / 总距离 / 已用时间 / 总时长 —— 每帧用 SetNpcPosition 直接推进
    self._dashFromX = 0
    self._dashFromZ = 0
    self._dashTotalDist = 0
    self._dashElapsed = 0
    self._dashDuration = 0
    -- ★ 位移诊断标志
    self._dashLogStarted = false
    self._dashLogDone = false
    self._dashFallbackTried = false
    -- 本次闪避的首次方向随机：Random(0, 2) 返回 0 或 1，之后再左右交替
    self._goLeft = self._proxy:Random(0, 2) == 0
    -- ★ 最近一次闪避的攻击者（玩家）：供后续交互使用（霸体由 8500034 施加，强攻击由状态树切 8503010）
    self._lastAttackerUUID = 0
    -- ★ 调试统计：进入时间 / 累计扣减 / 闪避次数 / 表里基础时长
    self._bornTime = -1 -- 首次 Update 时记录（= 进入闪避的时间）
    self._totalReduceTime = 0 -- 累计被扣掉的时长（秒）
    self._dodgeCount = 0 -- 本次闪避期间成功的闪避次数
    self._baseDuration = 8.0 -- ★ 持续时间 8 秒（本次口径） -- buff 8500030 在 BuffG015.tab 里的 Duration（秒）
    ------------执行------------
    -- 控制权接管时，已有 Buff 会随 Npc 状态同步，不重复施加。
    if not isGainControl then
        for _, buffId in ipairs(self._stateBuffIds) do
            self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1)
        end
    end
end
-- 监听「闪避成功」事件（框架全局派发，处理里按 SourceUUID 过滤自己）。
-- 注意：进入 Dodge 特殊状态后框架不再派发受击事件（等于无敌），所以这里不能用 OnNpcBeHitBegin。
function XBuffScript8500030:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- ★ 触发点：用「闪避成功」事件（NpcDodge = 3038）—— 它在闪避行为 BehaviorComponent.Run(Dodge) 之后同帧派发，
    --   最贴合"闪避动作起跑的同时"播特效/位移。若还需"无敌/0伤害时也给反馈"，可再启用下面那行 8003 兜底。
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
    -- ★ 受击开始事件（3081）：与格挡/状态树统一的主触发（3038 保留作兜底）
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    -- self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)   -- 兜底用（未启用）
end
---@param sourceUUID number @ 触发闪避的目标（自己）
---@param attackerUUID number @ 被闪避的攻击者
---@param dodgeType number @ 闪避窗口类型
---@param missileTemplateId number @ 子弹配置ID
-- ★ 子弹命中事件（8003）：命中自己且被判为「闪避」时，走与 OnNpcDodge 完全相同的处理
--   参数：contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result(0=Normal/1=Dodge/2=Block), type
function XBuffScript8500030:OnMissileColliderNpc(contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
    Base.OnMissileColliderNpc(self, contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
    LOGW(string.format(
        "[8500030][闪避] 命中事件 target=%s 自己=%s result=%s(0=Normal/1=Dodge/2=Block) type=%s launcher=%s",
        tostring(targetNpcUUID), tostring(self._uuid), tostring(result), tostring(type), tostring(launcherNpcUUID)
    ))
    -- 只处理「打到自己」且本次命中被判为闪避的场合
    if targetNpcUUID ~= self._uuid or result ~= EMissileCollideNpcResult.Dodge then
        return
    end
    -- 复用原有闪避处理体（转向 → 受击特效 + 护盾刷新 → 侧移 → 扣时）
    self:OnNpcDodge(self._uuid, launcherNpcUUID, type, 0)
end
-- ★ 受击开始事件（3081）：与格挡/状态树统一的主触发；复用 OnNpcDodge 的完整受击包
function XBuffScript8500030:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    LOGW(string.format("[8500030][闪避] 受击开始事件 target=%s 自己=%s launcher=%s hitType=%s", tostring(targetUUID), tostring(self._uuid), tostring(launcherUUID), tostring(hitType)))
    if targetUUID ~= self._uuid then
        return
    end
    -- 复用 OnNpcDodge（内含 0.25 秒限频，与 3038 共用，避免同一拍播两次）
    self:OnNpcDodge(self._uuid, launcherUUID, 0, 0)
end
-- ★ 进入闪避立即侧移一次（不依赖受击事件；闪避脚本可能被互斥/重建，所以此刻就位移）
function XBuffScript8500030:DoEnterDash()
    local sign = self._goLeft and -1 or 1
    self._goLeft = not self._goLeft
    local okPos, pos = pcall(function() return self._proxy:GetNpcPosition(self._uuid) end)
    local okWt, wt = pcall(function() return self._proxy:TransformPointByActor(self._uuid, Vector3((self._dashTotal or 3.0) * sign, 0, 0)) end)
    LOGW(string.format("[8500030][闪避] 进入侧移 开始 sign=%s okPos=%s okWt=%s pos=%s wt=%s", tostring(sign), tostring(okPos), tostring(okWt), tostring(pos), tostring(wt)))
    if not okPos or not okWt or not pos or not wt then
        LOGW("[8500030][闪避] 进入侧移：算点失败（GetNpcPosition 或 TransformPointByActor 不可用/返回空）")
        return
    end
    -- ★★ 临时注销瞬移（SetNpcPosition）：只测试疾跑 NpcMoveTo(Sprint)
    -- local okTp = pcall(function()
    --     self._proxy:SetNpcPosition(self._uuid, Vector3(wt.x, pos.y, wt.z), false)
    -- end)
    -- pcall(function() self._proxy:TeleportResetNpcOnGround(self._uuid) end)
    local okTp = false   -- 瞬移已注销
    pcall(function() self._proxy:NpcStopMove(self._uuid) end)
    local okRun = pcall(function()
        self._proxy:NpcMoveTo(self._uuid, Vector3(wt.x, pos.y, wt.z), ENpcMoveType.Sprint)
    end)
    LOGW(string.format("[8500030][闪避] 进入侧移 sign=%s 目标=(%.2f,%.2f) 瞬移=%s 疾跑=%s", tostring(sign), wt.x, wt.z, tostring(okTp), tostring(okRun)))
end
function XBuffScript8500030:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    -- 全局事件：只处理自己触发的闪避
    if sourceUUID ~= self._uuid then
        return
    end
    -- ★★ 已发过 8500011（技能已结束）⇒ 之后受击【不再跑任何受击表现】（特效/位移/转向都不跑）
    -- ★★ 红光已开始（结束流程中）⇒ 不再跑受击表现
    -- ★ 开始后 0.5 秒内：不做任何受击反馈
    if not self._armed then
        return
    end
    if self._noHitFx then
        return
    end
    if self._sent8500011 then
        return
    end
    -- ★ 记录闪避的攻击者（玩家）
    self._lastAttackerUUID = attackerUUID
    -- ① 强制转向（先转向）：必须朝【目标】—— 优先索敌目标，取不到再退回最近攻击者
    --    优先「立即转向」LookAtPositionImmediately（瞬转，不会被动作的转向速度拖住），
    --    失败再退回 SetNpcFaceToNpc（平滑）；两者都失败只报错，不影响后续受击特效。
    local faceTarget = nil
    local okSearch, searchTarget = pcall(function()
        return self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy)
    end)
    if okSearch and searchTarget ~= nil and searchTarget ~= 0 then
        faceTarget = searchTarget
    else
        faceTarget = self._lastAttackerUUID
    end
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
            LOGW("[8500030][闪避] 强制转向(瞬转) 面朝=" .. tostring(faceTarget))
        else
            local okFace = pcall(function()
                self._proxy:SetNpcFaceToNpc(self._uuid, faceTarget)
            end)
            if okFace then
                LOGW("[8500030][闪避] 强制转向(平滑) 面朝=" .. tostring(faceTarget))
            else
                self:LogError("8500030 强制转向失败（LookAtPositionImmediately / SetNpcFaceToNpc 均不可用）")
            end
        end
    end
    -- ★ 打印：本次受击（闪避判定）的当前状态（在 CD 判断之前打印，保证每次事件都有记录）
    self:LogDodgeState("受击(闪避判定)")
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    -- 受击 CD（0.25 秒）：同一时间窗口内只处理一次
    local now = self._proxy:GetFightTime()
    if now - self._lastHitTime < self._hitCd then
        return
    end
    self._lastHitTime = now
    -- ② 受击表现（后播放）：施加 8500036（受击特效）+ 8500032（护盾，受击时刷新一次）
    --    特效名 / 时长 / 是否重播 全由表格这两行决定（lua 不做"先卸再上"）
    -- 与格挡一致：先卸再上（保证 1 秒内连续受击也会重播）
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._hitEffectBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._hitEffectBuffId, 1)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self._shieldBuffId, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, self._shieldBuffId, 1)
    -- ② 横向位移 3 米：左右交替（本次取当前方向，然后翻转给下一次）
    local sign = self._goLeft and -1 or 1
    self._goLeft = not self._goLeft
    -- ★ 位移前计算：若“本次受击扣 1s 后”将触发计时器结束（B > C-1）⇒ 位移改为【侧后方 6 米】
    local willEnd = (self._timeLeft > (self._realTime - self._cutPerHit))
    local localDir
    if willEnd then
        local s = 4.0 * 0.7071
        localDir = Vector3(s * sign, 0, -s)          -- 侧后方：侧 2.83m + 后 2.83m ⇒ 总 4m
        LOGW("[8500030][闪避] 本次受击将触发结束 ⇒ 位移改为【侧后方 4 米】")
    else
        localDir = Vector3((self._dashTotal or 3.0) * sign, 0, 0)   -- 常规：本地侧向 2.5 米
    end
    -- 用 TransformPointByActor 把「本地坐标」换算成世界坐标，免去朝向手性换算
    local worldTarget = self._proxy:TransformPointByActor(self._uuid, localDir)
    local atkPos = nil
    if atkUUID ~= nil and atkUUID ~= 0 then
        local okA, ap = pcall(function() return self._proxy:GetNpcPosition(atkUUID) end)
        if okA then atkPos = ap end
    end
    local selfPos = self._proxy:GetNpcPosition(self._uuid)
    if worldTarget and selfPos then
        local dx = worldTarget.x - selfPos.x
        local dz = worldTarget.z - selfPos.z
        local len = math.sqrt(dx * dx + dz * dz)
        -- 距离过小时不位移，避免方向抖动
        if len > 0.01 then
            self._dashDirX = dx / len
            self._dashDirZ = dz / len
            self._dashLeft = len
            -- ★ 位移（方案 A）：记下起点 / 总距离 / 时长，由 Update 逐帧 SetNpcPosition 插值推进
            --   （不用 MoveNpc：动作表 UseAnimeMove=1 时移动输入会被动作位移覆盖，导致位移不生效）
            self._dashFromX = selfPos.x
            self._dashFromZ = selfPos.z
            self._dashTotalDist = len
            self._dashElapsed = 0
            self._dashDuration = len / self._dashSpeed
            self._dashLogStarted = false
            self._dashLogDone = false
            self._dashFallbackTried = false
            self._dashStopDone = false
            LOGW(string.format("[8500030][闪避] 位移准备 起点=(%.2f,%.2f) 目标=(%.2f,%.2f) 距离=%.2f 时长=%.2f",
                selfPos.x, selfPos.z, worldTarget.x, worldTarget.z, len, self._dashDuration))
            -- ★ 闪现：拿到「左右 3 米」的点后【一次性瞬移】过去
            --   注意：SetNpcPosition 官方限制的是「频繁调用」（会发同步消息），单次闪现是正当用法；
            --   因此这里只调一次，不做逐帧插值。
            local targetX = worldTarget.x
            local targetZ = worldTarget.z
            local okTp = pcall(function()
                self._proxy:SetNpcPosition(self._uuid, Vector3(targetX, selfPos.y, targetZ), false)
            end)
            if okTp then
                local afterPos = self._proxy:GetNpcPosition(self._uuid)
                local ax, az = -9999, -9999
                if afterPos then
                    ax, az = afterPos.x, afterPos.z
                end
                LOGW(string.format("[8500030][闪避] 闪现调用完成 目标=(%.2f,%.2f) 起点=(%.2f,%.2f) 实际=(%.2f,%.2f) 生效=%s",
                    targetX, targetZ, selfPos.x, selfPos.z, ax, az,
                    tostring(math.abs(ax - targetX) < 0.5 and math.abs(az - targetZ) < 0.5)))
                -- 落地校正：防止瞬移后悬空
                pcall(function()
                    self._proxy:TeleportResetNpcOnGround(self._uuid)
                end)
                -- 停掉可能仍在进行的命令移动（若有）
                pcall(function()
                    self._proxy:NpcStopMove(self._uuid)
                end)
                -- ★ 保险：无论如何再下发一次【疾跑】命令移动（Sprint=2 最快）
                --   瞬移被引擎忽略时会由疾跑兜住 ⇒ 3 米基本一瞬到位（视觉≈闪现）
                local okSprint = pcall(function()
                    self._proxy:NpcMoveTo(self._uuid, Vector3(targetX, selfPos.y, targetZ), ENpcMoveType.Sprint)
                end)
                LOGW("[8500030][闪避] 已下发疾跑兜底 Sprint=" .. tostring(okSprint))
            else
                -- 兜底：闪现不可用时退回命令移动
                LOGW("[8500030][闪避] 闪现调用抛错（SetNpcPosition 不可用）")
                -- ★ 闪现抛错时用【疾跑】兜底（Sprint=2 最快）
                pcall(function()
                    self._proxy:NpcMoveTo(self._uuid, Vector3(targetX, selfPos.y, targetZ), ENpcMoveType.Sprint)
                end)
            end
        end
    end
    -- ③ 计时器：C -= 1（不再改 buff 真实时长）
    -- ★ 位移后：朝向改为【朝向攻击方】（优先最近攻击者，取不到则索敌目标）
    local faceTo = self._lastAttackerUUID
    if faceTo == nil or faceTo == 0 then
        local okS, st = pcall(function() return self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy) end)
        if okS then faceTo = st end
    end
    if faceTo ~= nil and faceTo ~= 0 then
        local okP, tp = pcall(function() return self._proxy:GetNpcPosition(faceTo) end)
        if okP and tp then
            pcall(function() self._proxy:LookAtPositionImmediately(self._uuid, tp) end)
        else
            pcall(function() self._proxy:SetNpcFaceToNpc(self._uuid, faceTo) end)
        end
        LOGW("[8500030][闪避] 位移后转向攻击方 " .. tostring(faceTo))
    end
    self._realTime = self._realTime - self._cutPerHit
    self._cutTotal = self._cutTotal + self._cutPerHit
    self._totalReduceTime = self._cutTotal
    LOGW(string.format("[8500030][闪避] 受击计时：B=%.2f C=%.2f 已扣=%.2f", self._timeLeft, self._realTime, self._cutTotal))
    -- ★ 闪避计数 + 扣时统计 + 打印（闪避不可打断，所以这里只看"闪了多少次/扣了多少/还剩多少/位移状态"）
    self._dodgeCount = self._dodgeCount + 1
    self._totalReduceTime = self._totalReduceTime + self._hitReduceTime
    self:LogDodgeState("闪避成功")
end
-- ★ 调试打印（开关见文件顶部 DEBUG_LOG）：统一前缀便于日志过滤
function XBuffScript8500030:DBG(...)
    if not DEBUG_LOG then
        return
    end
    LOGW("[8500030][闪避]", ...)
end
-- ★ 打印闪避状态：成功次数 / 累计扣时 / 推算剩余 / 剩余位移
-- 注意：闪避**不可被打断**，所以这里没有「是否被打出状态」这一项，
--       取而代之的是「闪避成功次数」与「剩余位移」（侧移进行中/已走完）。
function XBuffScript8500030:LogDodgeState(tag)
    if not DEBUG_LOG then
        return
    end
    LOGW(
        "[8500030][闪避]",
        tostring(tag),
        "成功次数=", self._dodgeCount,
        "累计触发=", string.format("%.2f", self._totalReduceTime),
        "推算剩余=", string.format("%.2f", self._baseDuration - self._totalReduceTime),
        "剩余位移=", string.format("%.2f", self._dashLeft)
    )
end
---@param dt number @ delta time
function XBuffScript8500030:Update(dt)
    Base.Update(self, dt)
    -- ★ 首帧：记录进入时刻
    if self._startTime < 0 then
        self._startTime = self._proxy:GetFightTime()
    end
    -- ★ 开始 0.5 秒后：添加受击特效大 8500032（护盾），并开启受击反馈
    if not self._armed and self._startTime > 0 and (self._proxy:GetFightTime() - self._startTime) >= 0.5 then
        self._armed = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500032, 1)
        LOGW("[8500030][闪避] 开始 0.5 秒 → 施加 8500032，并开启受击反馈")
    end
    -- ★★ 计时器：B 每帧递减；B > C ⇒ 直接施加 8500011（此后不再管）
    -- ★★ 心跳：每 30 帧(~0.5s)打印一次存活帧数与关键状态
    self._tickCount = (self._tickCount or 0) + 1
    if self._tickCount % 30 == 0 then
        LOGW(string.format("[8500030][闪避] 存活心跳 帧数=%d B=%.2f C=%.2f 已扣=%.2f t=%.2f", self._tickCount, self._timeLeft, self._realTime, self._cutTotal, self._proxy:GetFightTime()))
    end
    self._timeLeft = self._timeLeft - dt
    if self._timeLeft < 0 then
        self._timeLeft = 0
    end
    -- ★★ 正确公式：t = (8 - _timeLeft) >= 剩余受击计数(_realTime) ⇒ 进结束流程
    if not self._sent8500011 and ((self._presetTime - self._timeLeft) >= self._realTime) then
        self._sent8500011 = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500011, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500046, 1)   -- ★ 提示光（闪避=蓝色光 8500046）
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500623, 1)   -- ★★ 交互球：闪避=蓝球 → 第2颗 高亮(3)（提示光 8500046 时）
        self._noHitFx = true   -- ★★ 红光开始 ⇒ 关闭受击表现逻辑
        self._proxy:ApplyMagic(self._uuid, self._uuid, 8500014, 1)   -- ★ 计时器结束：一并发放 8500014
        LOGW(string.format("[8500030][闪避] B(%.2f) > C(%.2f) ⇒ 施加 8500011（技能结束）", self._timeLeft, self._realTime))
    end
    -- ★ 记录进入闪避的时间（调试打印用，只需一次）
    if self._bornTime < 0 then
        self._bornTime = self._proxy:GetFightTime()
        -- ★ 进入闪避：立刻侧移一次（脚本可能很快被移除，必须此刻执行）
        self:DoEnterDash()
        self:DBG(
            "进入闪避",
            "t=", string.format("%.3f", self._bornTime),
            "基础时长=", self._baseDuration,
            "首次朝向=", self._goLeft and "左" or "右"
        )
    end
    -- ★ 已放弃定时器触发：改回【每次受击触发】（事件路径 OnNpcDodge）
    -- 匀速侧移（方案 A）：每帧线性插值，用 SetNpcPosition 直接推进位置
    --   —— 不用 MoveNpc：动作表 UseAnimeMove=1 时移动输入会被动作位移覆盖，导致位移不生效；
    --      若 SetNpcPosition 不可用则自动退回 MoveNpc。
    -- 闪避不可被打断，所以这里不做动作判定；结束只由时长或 8500035 / 8500037 收场决定。
    if self._dashLeft > 0 then
        self._dashElapsed = self._dashElapsed + dt
        if not self._dashLogStarted then
            self._dashLogStarted = true
            LOGW(string.format("[8500030][闪避] 位移开始 from=(%.2f,%.2f) dir=(%.2f,%.2f) 总距离=%.2f 时长=%.2f",
                self._dashFromX, self._dashFromZ, self._dashDirX, self._dashDirZ, self._dashTotalDist, self._dashDuration))
        end
        local t = 1
        if self._dashDuration > 0 then
            t = self._dashElapsed / self._dashDuration
        end
        if t > 1 then
            t = 1
        end
        local curX = self._dashFromX + self._dashDirX * self._dashTotalDist * t
        local curZ = self._dashFromZ + self._dashDirZ * self._dashTotalDist * t
        local curPos = self._proxy:GetNpcPosition(self._uuid)
        local curY = 0
        if curPos then
            curY = curPos.y
        end
        -- ★ 位移已改由 OnNpcDodge 里的 NpcMoveTo 一次性下发；这里不再逐帧设置坐标
        --   （SetNpcPosition 会发同步消息、官方禁止频繁调用，逐帧调用会被打回导致位移不生效）
        local okSet = true
        if false then
            self._proxy:SetNpcPosition(self._uuid, Vector3(curX, curY, curZ), false)
        end
        if not okSet then
            -- 兜底1：MoveNpc（每帧移动输入，可能被动作 UseAnimeMove 覆盖）
            local step = self._dashSpeed * dt
            if step > self._dashLeft then
                step = self._dashLeft
            end
            pcall(function()
                self._proxy:MoveNpc(self._uuid, Vector3(self._dashDirX * step, 0, self._dashDirZ * step))
            end)
            -- 兜底2（只做一次）：改用 MoveToPosition 直接下发目标点
            if not self._dashFallbackTried then
                self._dashFallbackTried = true
                LOGW("[8500030][闪避] SetNpcPosition 失败 → 改用 MoveToPosition 兜底")
                pcall(function()
                    self._proxy:MoveToPosition(self._uuid,
                        Vector3(self._dashFromX + self._dashDirX * self._dashTotalDist, curY,
                                self._dashFromZ + self._dashDirZ * self._dashTotalDist))
                end)
            end
        end
        self._dashLeft = self._dashTotalDist * (1 - t)
        if self._dashLeft < 0 then
            self._dashLeft = 0
        end
        if self._dashLeft <= 0 and not self._dashLogDone then
            self._dashLogDone = true
            LOGW(string.format("[8500030][闪避] 位移完成 from=(%.2f,%.2f) 距离=%.2f", self._dashFromX, self._dashFromZ, self._dashTotalDist))
        end
        -- ★ 命令移动（NpcMoveTo）不会自己停：到点后显式停一次，避免"没受击也在位移"
        if self._dashLeft <= 0 and not self._dashStopDone then
            self._dashStopDone = true
            local okStop = pcall(function()
                self._proxy:NpcStopMove(self._uuid)
            end)
            if okStop then
                LOGW("[8500030][闪避] 已调用 NpcStopMove（停止命令移动）")
            else
                LOGW("[8500030][闪避] NpcStopMove 调用失败（接口未暴露）")
            end
        end
    end
end
function XBuffScript8500030:Terminate()
    -- ★ 8500011 已改由 Update 计时器施加（此处不再结算；不清理任何 buff）
    -- ★ 打印：闪避结束（本机制刻意不可打断，结束只可能来自：时长耗尽 / 状态树收场 8500035·8500037 / 死亡）
    self:LogDodgeState("结束(Terminate)")
    -- 注销闪避事件监听，避免脚本结束后残留
    self._proxy:UnregisterEvent(EWorldEvent.NpcDodge)
    self._proxy:UnregisterEvent(EWorldEvent.OnNpcBeHitBegin)
    -- Npc 已不存在时不再清理 Buff，避免空引用
    if self._proxy:CheckNpc(self._uuid) then
        for _, buffId in ipairs(self._removeBuffIds) do
            self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
        end
    end
    Base.Terminate(self)
end
return XBuffScript8500030
