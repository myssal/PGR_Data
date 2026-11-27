--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------

--[[
7100529 一闪词缀：三文件交接总览

一、文件职责
本文件同时保存主Buff逻辑、按角色编号登记的控制器，以及底部独立作用域中的共用技能类。
Skill_7000119.lua只注册首闪入口，返回技能7000119、动作7000119、资格7100527。
Skill_7000120.lua只注册连闪入口，返回技能7000120、动作7000120、资格7100528。
两个入口继承本文件导出的FlashSkillBase；共用技能类的实例仍是Skill，不是Buff。
不要恢复已经移出的两个独立XCommanderFlash529模块；上传入口仍只有这三份Lua。

二、完整流程与查找入口
1. ScriptInit登记本控指挥官，订阅动作、伤害、削韧、死亡和资格事件；IsEnabled统一检查主Buff、
   本控角色和控制器登记。7100524现为快速强化射击资格，不再与一闪互斥。
   require本模块不等于游戏角色已经获得主Buff或登记了控制器。
2. 原生斩杀由ChangeDamageBeforeCalc记录来源，OnNpcDieEvent确认真实死亡，ConfirmExecution去重。
   红球破韧授予7100203属于角色原逻辑；由此释放的7000088/7000089加7100114是原生快速一闪，
   不是词缀首闪或连闪。精确匹配技能、动作批次和目标并确认本人击杀后，接首次7100527。
3. ConfirmExecution安排等待，ProcessGrants到点才添加资格：原生斩杀给527，词缀119/120斩杀给528。
   等待默认1秒，从真实死亡确认起算；527的3秒和528的1秒在表里，实际加上Buff才开始计时。
4. SelectFlashTarget筛选水平10米内存活敌人：已破韧优先，其次弱点剩余绝对值、距离、实体编号。
   没有有效目标不显示一闪按钮；不使用生命百分比或弱点百分比排序。
5. 正式105输入进入技能输出：底部共用技能类IsReady检查资格、搜索部位、正式条件及打断门禁；
   Exec重新检查并冻结PrepareSkill请求，再输出正式动作。失败不消费资格，不绕过正式输入门禁。
6. OnNpcCastActionAfterEvent收到真实动作开始后才消费527/528，建立本轮技能、动作批次和固定目标。
   119消费527，120消费528；动作开始通知、动作退出和整套技能结束不能混为一谈。
7. 正式配置负责动画、位移、无敌、子弹和普通伤害7100113；本文件不手动补一次普通伤害。
   HandleDamage/HandleBreak只接本轮固定目标：命中前已破韧，或本击使弱点归零，才进入斩杀候选。
8. ProcessFlashExecution在更新阶段复核当前破韧、锁血和动作有效性，再请求该目标NpcDie。
   正常伤害已使破韧目标死亡时不重复秒杀；最终仍以真实死亡确认续接，未满足条件不发528。
9. 成功词缀一闪等待到点后，FinishSuccessfulFlash只对同一旧动作调用公共Abort收尾，再开放528。
   之后每轮120成功仍给528，不能回到527。普通攻击血量击杀、错目标或他人击杀不冒认斩杀。
10. ResetFlow、CancelControl、Terminate负责取消等待、回收资格/UI/输入和解除登记；目标复活清掉旧证据。

三、临时适配与维护边界
CreateFlashUi至ReleaseFlashUi复用原处决按钮美术：527青色、528黄色，只提交正式105按下/抬起。
资格、释放及等待期间独占普通处决入口，结束恢复；仅有527/528不代表正式条件一定允许点击。
InstallNativeExecutionBridge和InstallNativeSkillBridge在运行内存中包装原回调，未改Char_7000.lua文件；
全部控制器退出后Restore恢复。正式UI/优先级/转场完善后，应整体迁移这些临时桥和动作收尾。
常调参数集中在顶部：OPEN_DELAY_BY_SKILL、SEARCH_DISTANCE、FLASH_DAMAGE、NATIVE_EXECUTION_DAMAGE。
动作日志使用中文并限频；看到来源确认还不等于真实斩杀成功，按动作、命中、死亡、资格四段核对。
详细交接文档：CommanderBuffAnalysis/7100529/7100529_三Lua职责与流程交接说明_20261029.md。
]]
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------

---@class XBuffScript7100529
---@field _terminated boolean
---@field _controlCancelled boolean
---@field _flowSerial number
---@field _runs table
---@field _deaths table
---@field _executed table
---@field _deathCandidates table
---@field _externalSuccesses table
---@field _waitReasons table
---@field _prepared table|false
---@field _activeFlash table|false
---@field _pendingGrant table|false
---@field _normalStart table|false
---@field _currentRun table|false
---@field _normalExecutionRun table|false
---@field _grantTransition table|false
---@field _publishedUiState number|false
---@field _hadControl boolean
---@field _nextUiRetry number|false
---@field _flashUi table|false
---@field _executingRun table|false
local XBuffScript7100529 = XDlcScriptManager.RegBuffScript(7100529, "XBuffScript7100529", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------

local Debug = XLog.Debug
local Error = XLog.Error
local tostring = tostring
local next = next
local NpcExecuteEnemySuccess = EWorldEvent.NpcExecuteEnemySuccess
local NpcCastActionBefore = EWorldEvent.NpcCastActionBefore
local NpcCastActionAfter = EWorldEvent.NpcCastActionAfter
local NpcExitAction = EWorldEvent.NpcExitAction
local NpcDamage = EWorldEvent.NpcDamage
local NpcBreak = EWorldEvent.NpcBreak
local NpcBrokenAfter = EWorldEvent.NpcBrokenAfter
local NpcDie = EWorldEvent.NpcDie
local NpcRevive = EWorldEvent.NpcRevive
local NpcAddBuff = EWorldEvent.NpcAddBuff
local rawset = rawset
local assert = assert
local GetClassVirtualTable = GetClassVirtualTable
local pairs = pairs
local ipairs = ipairs
local rawget = rawget
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local type = type
local floor = math.floor
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local typeof = typeof
---@type table
local Renderer
---@type function
local UObjIsNil
local IsClient = XMain.IsClient
local pcall = pcall
---@type table
local XUiHaru2FightPTPanel
local insert = table.insert
---@type table
local GameObject
---@type table
local RectTransform
---@type function
local Instantiate
local concat = table.concat
---@type table
local XUiWidget
---@type table
local CanvasGroup
---@type table
local Graphic
---@type function
local preWillRenderCanvases
---@type function
local Destroy
local Haru2BreakPursuitStartSkill = CS.StatusSyncFight.ENpcOperationKey.Haru2BreakPursuitStartSkill
---@type table
local Color
local Down = CS.StatusSyncFight.EOperationType.Down
local Up = CS.StatusSyncFight.EOperationType.Up
local CheckTargetType = CS.StatusSyncFight.XNpcUtility.CheckTargetType
local Enemy = CS.StatusSyncFight.ENpcTargetType.Enemy
local NormalMonster = ENpcKind.NormalMonster
local EliteMonster = ENpcKind.EliteMonster
local BossMonster = ENpcKind.BossMonster
local None = EHaru2PBState.None
local End = EHaru2PBState.End
local LockLife = ENpcFlag.LockLife
local NpcAllScript = ELuaEventTarget.NpcAllScript
local NpcRemoveBuff = EWorldEvent.NpcRemoveBuff
local NpcPart = CS.StatusSyncFight.EUnifiedTargetType.NpcPart

-- UI 类型仅在客户端解析，服务端加载脚本时不触碰客户端程序集。
if IsClient then
    UObjIsNil = XTool.UObjIsNil
    Renderer = CS.UnityEngine.Renderer
    XUiHaru2FightPTPanel = CS.StatusSyncFight.XUiHaru2FightPTPanel
    GameObject = CS.UnityEngine.GameObject
    RectTransform = CS.UnityEngine.RectTransform
    Instantiate = CS.UnityEngine.Object.Instantiate
    XUiWidget = CS.XUiWidget
    CanvasGroup = CS.UnityEngine.CanvasGroup
    Graphic = CS.UnityEngine.UI.Graphic
    preWillRenderCanvases = CS.UnityEngine.Canvas.preWillRenderCanvases
    Destroy = CS.UnityEngine.Object.Destroy
    Color = CS.UnityEngine.Color
end

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

-- 【三级接入】527/528资格通过同号AddBuff Magic传主Buff实际等级1至3。
-- 本词缀不按等级改动作、伤害、位移、无敌或UI；这些仍由正式技能配置负责。
-- 等待仍为1秒，527/528持续仍为表内3秒/1秒；不新增共享模块、不改两个Skill入口。
local MAX_BUFF_LEVEL = 3
local EMPTY_LIST = {}
local SKILL_BRIDGE_METHODS = { "IsReady", "Exec" }
local EXECUTION_BRIDGE_METHODS = { "OnNpcDamageEvent", "OnNpcBrokenAfter" }
local BUTTON_VISUAL_NAMES = { "Normal", "NormalSemiTransparent" }
local SCRIPT_REVISION = "20261029_红球快速一闪接527"
-- 【正式流程】7100524现为快速强化射击的3秒标记，由7100523管理；不禁用或重置本词缀。
-- 主Buff实例不轮询按键、不切技能组、不裸放动作、不移动角色、不额外增加无敌引用。
-- 按键105、技能组优先级、条件、移动、动画、无敌和普通伤害均由正式配置负责。
-- 专用技能通过共享登记表调用资格检查及目标冻结；动作成功开始后才消费资格。
-- 【保留的词缀逻辑】真实斩杀监听、可调等待、阶段资格、索敌排序及单目标斩杀结果。
-- 【后续迁移位置】索敌排序可迁移到正式搜索配置；统一成功通知可迁移到公共斩杀服务。
-- 不恢复旧7100114的巨大伤害，不屏蔽它，也不手动补7100113。
-- 主Buff配置绑定BuffScriptId=7100529；两个专用技能分别需绑定ScriptID=7000119/7000120。
-- 【临时UI适配】克隆现有PanelPR美术作为一闪入口，点击只提交正式105按下/抬起。
-- 【一闪独占】资格/释放/等待期间屏蔽原处决UI及普通Skill入口，结束后恢复原有门禁。
-- 已确认斩杀的旧一闪在顶部等待到点后通过公共Abort收尾，再开始下一次资格的有效期。
-- 后续正式UI接入后，可撤掉本文件中的UI克隆和普通Skill门禁适配，词缀结果监听保留。
-- 不关闭共用105按键、不接管输入；一闪结束且无后续资格时恢复普通处决原有判断。
-- 【本轮收尾】超时在请求和死亡确认前检查；当前动作/批次失配时只作废本轮记录。
-- 重复伤害通知不擦掉已提交的斩杀归因；目标复活、死亡接口异常不残留一闪占用。
local MAIN_BUFF = 7100529
local RAPID_SHOOT_QUALIFICATION_BUFF = 7100524
-- 射击资格只作共存日志，不由一闪消费或回收。
local INITIAL_BUFF = 7100527
-- 首次机会，表内持续3秒。
local CHAIN_BUFF = 7100528
-- 连闪机会，表内持续1秒。
-- 【临时接入参数】角色整数备注，不是Buff或Magic编号；与工程侧一闪状态读取器保持一致。
local FLASH_UI_NOTE = 71005290
local UI_NONE, UI_INITIAL, UI_CHAIN, UI_BUSY, UI_NATIVE_RUNNING = 0, 1, 2, 3, 4
local NORMAL_EXECUTION_ACTIONS = {
    [7000083] = true,
    [7000084] = true,
    [7000088] = true,
    [7000089] = true,
    [7000111] = true,
    [7000112] = true, -- 新普通刀处决远距离动作，同样受一闪优先门禁约束。
}
local FLASH_SKILLS = {
    [7000119] = { actionId = 7000119, stage = "initial", buffId = INITIAL_BUFF }, -- 技能Atk122，动画Attack99。
    [7000120] = { actionId = 7000120, stage = "chain", buffId = CHAIN_BUFF }, -- 技能Atk123，动画Attack100。
}
-- 【正式伤害引用】两套动作共用子弹/发射700011901，携带7100113。
-- 7100113为普通DamageV3，参数10000|0|22000|0；这里只监听，不修改数值或再施加。
local FLASH_DAMAGE = 7100113
local SEARCH_DISTANCE = 10
-- 水平距离，需与正式按钮距离判断一致。
local ENABLE_TEMP_UI = true
-- 【临时实现】恢复变色和优先点击；正式UI接入后可关闭。
local FINISH_FLASH_BEFORE_GRANT = true
-- 【临时实现】到点收尾成功旧一闪，避免528在旧动作里耗完。
local UI_RETRY_INTERVAL = 1
-- UI尚未创建时限频重试，不逐帧查找。
local UI_INPUT_SAMPLE_SECONDS = 0.08
-- 短按保留到正式输入采样之后再补Up，避免同帧Down/Up被吞。
local INITIAL_UI_COLOR = { 39 / 255, 215 / 255, 1 }
-- 首闪青色，沿用此前27D7FF。
local CHAIN_UI_COLOR = { 1, 210 / 255, 74 / 255 }
-- 连闪黄色，沿用此前FFD24A。
local DEFAULT_OPEN_DELAY = 1
-- 从真实死亡确认起计时，不占用资格的3秒/1秒窗口。
local OPEN_DELAY_BY_SKILL = {
    [7000083] = 1, -- 普通投技斩杀后。
    [7000084] = 1, -- 另一套普通投技斩杀后。
    [7000088] = 1, -- 原生快速处决后，不属于词缀初闪或连闪。
    [7000089] = 1, -- 原生快速处决另一动作后。
    [7000111] = 1, -- 普通刀处决近距离动作后。
    [7000112] = 1, -- 普通刀处决远距离动作后。
    [7000119] = 1, -- 首次一闪斩杀后。
    [7000120] = 1, -- 连闪斩杀后。
}
local EXECUTION_TIMEOUT = 5
-- 准备/死亡确认等待上限；锁血待斩杀按本次动作开始时刻检查。
local RECORD_KEEP_SECONDS = 60
local ENABLE_DEBUG_LOG = true
local SUCCESS_WORLD_EVENT = NpcExecuteEnemySuccess
local SUCCESS_LUA_EVENT = 32005
local NORMAL_EXECUTION_DAMAGE = {
    [7100114] = "原生一闪斩杀",
    [7100115] = "投技斩杀",
    [7100116] = "红球斩杀",
    [7100117] = "红球斩杀",
    [7100118] = "红球斩杀",
    [7100119] = "普攻斩杀",
    [7100120] = "普通刀处决",
    [7100128] = "UT斩杀",
    -- 新效果表已定义这两种处决伤害；仍需真实伤害、破韧证据和本人击杀，不凭效果存在授奖。
    [7100136] = "精准射击处决",
    [7100137] = "精准射击一闪射击处决",
}
-- 普通刀处决近距离投技会先恢复弱点状态，仅已核实的配对使用动作开始前破韧快照。
-- 7000112当前尚缺独立帧事件导出，不能猜测它的伤害配对或因动作开始就直接发资格。
local START_SNAPSHOT_DAMAGE = { [7000111] = 7100120 }
-- 【原生处决兼容】最新111由通用Skill执行，不要求起手破韧；7100120才是它的最终处决伤害。
-- 红球破韧授予7100203，正式条件允许88/89；两者分别由700008801/700008901结算7100114。
-- 原生快速一闪结算时目标可能已退出破韧，按已核实的技能/动作/批次/固定目标识别，不重复要求破韧。
-- 此表只认可这些精确配对，仍须本人造成真实死亡才发首次527；不扩大到普通攻击或词缀119/120。
-- 不新增引擎字段，也不把目前事件未提供的“投技已确认”当作已知事实。
local NATIVE_EXECUTION_DAMAGE = {
    [7000088] = 7100114, -- 原生快速一闪1，不是消费527的词缀首闪119。
    [7000089] = 7100114, -- 原生快速一闪2，不是消费528的词缀连闪120。
    [7000111] = 7100120,
}
local EVENTS = {
    NpcCastActionBefore,
    NpcCastActionAfter,
    NpcExitAction,
    NpcDamage,
    NpcBreak,
    NpcBrokenAfter,
    NpcDie,
    NpcRevive,
    NpcAddBuff,
    SUCCESS_WORLD_EVENT,
}

--------------------------------------------------------------------临时变量--------------------------------------------------------------------

-- 同一战斗的 Buff 与 Skill 共用 require 缓存，按角色 UUID 保存主 Buff 实例。
-- 强引用由主 Buff 的移除/终止主动解除；旧实例注销不能删除后来登记的新实例。
-- 【三文件合并】登记表保存在本战斗的脚本管理器中，热重载时沿用已有实例。
-- 此处只保留同一LuaEnv的运行状态；离开关卡仍按Terminate逐个注销，不跨关卡续用旧角色。
local _runtime = XDlcScriptManager._Flash529Runtime
if not _runtime then
    _runtime = { registry = {}, controllers = {}, bridge = { originals = {}, wrappers = {} } }
    XDlcScriptManager._Flash529Runtime = _runtime
end
local _registry = _runtime.registry
local _controllers = _runtime.controllers
local _nativeExecutionBridge = _runtime.bridge
if IsDebug then
    Debug("[正式一闪529加载] 主Buff=7100529，修订=" .. SCRIPT_REVISION .. "，登记表=" .. tostring(_registry) .. "，已有控制器=" .. tostring(next(_controllers) ~= nil))
end
---@type function
local ReplaceClassMethod
---@type function
local RunKey
---@type function
local SetNativeUiEffectsHidden
local _buttonPath = {}

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XBuffScript7100529:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self:ReleaseFlashUi("主Buff初始化或重新获得控制权")
    self._terminated = false
    self._controlCancelled = false
    self._flowSerial = (self._flowSerial or 0) + 1
    self._runs = self._runs or {}
    for key in pairs(self._runs) do
        self._runs[key] = nil
    end
    self._deaths = self._deaths or {}
    for key in pairs(self._deaths) do
        self._deaths[key] = nil
    end
    self._executed = self._executed or {}
    for key in pairs(self._executed) do
        self._executed[key] = nil
    end
    self._deathCandidates = self._deathCandidates or {}
    for key in pairs(self._deathCandidates) do
        self._deathCandidates[key] = nil
    end
    self._externalSuccesses = self._externalSuccesses or {}
    for key in pairs(self._externalSuccesses) do
        self._externalSuccesses[key] = nil
    end
    self._waitReasons = self._waitReasons or {}
    for key in pairs(self._waitReasons) do
        self._waitReasons[key] = nil
    end
    self._prepared, self._activeFlash, self._pendingGrant, self._normalStart, self._currentRun = false, false, false, false, false
    self._normalExecutionRun, self._grantTransition, self._publishedUiState = false, false, false
    self:RegisterLuaEvent(SUCCESS_LUA_EVENT)
    _registry.Register(self._uuid, self)
    self._hadControl = self:IsLocalCommander()
    if self._hadControl then
        self:InstallNativeExecutionBridge()
        self:InstallNativeSkillBridge()
    end
    self:RefreshFlashUiState("主Buff初始化")
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "正式脚本初始化，修订="
                .. SCRIPT_REVISION
                .. "，主Buff="
                .. MAIN_BUFF
                .. "，技能=7000119/7000120，伤害="
                .. FLASH_DAMAGE
                .. "，等待默认="
                .. DEFAULT_OPEN_DELAY
                .. "秒，按键/位移/普通伤害由正式配置执行"
                .. "，获得控制="
                .. tostring(isGainControl)
                .. "，Buff实例="
                .. tostring(self._buffUUID)
                .. "，登记表="
                .. tostring(_registry))
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------

---@param actionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript7100529:OnNpcCastActionBeforeEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    self._normalStart = false
    if not self:IsEnabled() or isAbort then
        return
    end
    if FLASH_SKILLS[actionId] then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "正式一闪动作开始前，动作=" .. actionId .. "，目标=" .. tostring(targetId) .. "，已冻结请求=" .. tostring(not not self._prepared))
        end
    elseif START_SNAPSHOT_DAMAGE[actionId] and self:IsLiveEnemy(targetId) and self._proxy:GetNpcInBrokenState(targetId) then
        self._normalStart = { actionId = actionId, targetUUID = targetId, castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) + 1, target = self._proxy.Level:GetActor(targetId), magicId = START_SNAPSHOT_DAMAGE[actionId] }
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "冻结普通斩杀启动破韧证据，动作=" .. actionId .. "，目标=" .. targetId)
        end
    elseif NORMAL_EXECUTION_ACTIONS[actionId] then
        local live = self:IsLiveEnemy(targetId)
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "普通处决动作开始前未建立快照，动作="
                    .. actionId
                    .. "，目标="
                    .. tostring(targetId)
                    .. "，有效敌人="
                    .. tostring(live)
                    .. "，当前破韧="
                    .. tostring(live and self._proxy:GetNpcInBrokenState(targetId))
                    .. "，已核实快照伤害="
                    .. tostring(START_SNAPSHOT_DAMAGE[actionId] or 0))
        end
    end
end

---@param actionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript7100529:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or isAbort or not self:IsEnabled() then
        return
    end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if not castId or castId <= 0 then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "动作开始缺少有效批次，动作=" .. actionId)
        end
        return
    end
    if self:GetRun(actionId, castId) then
        return
    end -- 同一动作开始通知重复，不重建或重复消费。
    local _, skillId, skillCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    local run = {
        actionId = actionId,
        castId = castId,
        skillId = skillId,
        skillCastId = skillCastId,
        targetUUID = targetId,
        target = self._proxy.Level:GetActor(targetId),
        originStage = "normal",
        flowSerial = self._flowSerial,
        createdAt = self:Now(),
        hits = {},
    }
    self._runs[RunKey(actionId, castId)] = run
    self._currentRun = run
    local start = self._normalStart
    self._normalStart = false
    if start and start.actionId == actionId and start.castId == castId and start.targetUUID == targetId and start.target == run.target then
        run.executionStart = start
    end
    local config = FLASH_SKILLS[skillId]
    if not config and FLASH_SKILLS[actionId] then
        run.invalidFlash = true -- 新动作绝不能退回普通斩杀路径。
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "拒绝非正式Skill来源的一闪同号动作，所属技能="
                    .. tostring(skillId)
                    .. "，动作="
                    .. actionId
                    .. "，批次="
                    .. castId
                    .. "，目标="
                    .. tostring(targetId)
                    .. "；最新角色崩防也引用119/120，不能当成词缀一闪或首次斩杀")
        end
    elseif config then
        local request = self._prepared
        if not request or request.skillId ~= skillId or request.actionId ~= actionId or request.targetUUID ~= targetId or request.target ~= run.target or request.flowSerial ~= self._flowSerial or not self._proxy:CheckBuffByKind(self._uuid, request.buffId) then
            run.invalidFlash = true
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "拒绝未冻结或资格失效的新一闪批次，技能=" .. tostring(skillId) .. "，动作=" .. actionId .. "，批次=" .. castId .. "，目标=" .. tostring(targetId))
            end
            if request then
                self:CancelPreparedSkill(request.skillId, "动作开始信息不匹配")
            end
            return
        end
        run.isFlash, run.originStage, run.buffId, run.flowSerial = true, request.originStage, request.buffId, request.flowSerial
        run.consumed = true
        self._prepared, self._activeFlash = false, run
        self:RefreshFlashUiState("正式动作开始，先独占再消费资格")
        -- 先建立正式批次再移除资格，避免同步Buff事件重入时重复消费。
        self._proxy:RemoveBuff(self._uuid, INITIAL_BUFF)
        self._proxy:RemoveBuff(self._uuid, CHAIN_BUFF)
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "正式一闪动作开始并消费资格，技能="
                    .. skillId
                    .. "，动作="
                    .. actionId
                    .. "，批次="
                    .. castId
                    .. "，目标="
                    .. targetId
                    .. "，阶段="
                    .. run.originStage
                    .. "，消费Buff="
                    .. run.buffId)
        end
        self:ExitExecutionFlow("正式一闪成功接续，原处决按公共End退出")
    elseif not run.invalidFlash and NORMAL_EXECUTION_ACTIONS[actionId] then
        self._normalExecutionRun = run
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "普通处决动作开始，技能="
                    .. tostring(skillId)
                    .. "，动作="
                    .. actionId
                    .. "，批次="
                    .. castId
                    .. "，目标="
                    .. tostring(targetId)
                    .. "，启动破韧证据="
                    .. tostring(run.executionStart ~= nil))
        end
        self:RefreshFlashUiState("普通斩杀已起手，收起重复处决入口")
    end
end

---@param actionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript7100529:OnNpcExitActionEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid then
        return
    end
    local run = self:GetRun(actionId, self._proxy:GetNpcSkillActionCastId(self._uuid, actionId))
    if not run then
        return
    end
    run.exited, run.aborted = true, isAbort
    if self._currentRun == run then
        self._currentRun = false
    end
    if not run.isFlash then
        if self._normalExecutionRun == run then
            self._normalExecutionRun = false
        end
        if NORMAL_EXECUTION_ACTIONS[actionId] then
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色="
                        .. tostring(self._uuid)
                        .. "，"
                        .. "普通处决动作退出，技能="
                        .. tostring(run.skillId)
                        .. "，动作="
                        .. actionId
                        .. "，批次="
                        .. run.castId
                        .. "，目标="
                        .. tostring(run.targetUUID)
                        .. "，中断="
                        .. tostring(isAbort)
                        .. "，确认斩杀="
                        .. tostring(run.succeeded == true))
            end
        end
        self:RefreshFlashUiState("普通动作退出，按资格或等待决定入口")
        return
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "正式一闪动作退出，技能="
                .. tostring(run.skillId)
                .. "，动作="
                .. actionId
                .. "，批次="
                .. run.castId
                .. "，目标="
                .. tostring(run.targetUUID)
                .. "，中断="
                .. tostring(isAbort)
                .. "，真实命中="
                .. tostring(run.hitConfirmed == true)
                .. "，确认斩杀="
                .. tostring(run.succeeded == true))
    end
    if isAbort and not run.succeeded and self._executingRun ~= run then
        run.cancelled = true
        self._deathCandidates[run.targetUUID] = nil
    end
    if self._activeFlash == run and (run.succeeded or run.cancelled or not run.executionRequested) then
        self._activeFlash = false
    end
    -- 只回收本轮未成功流程；旧动作退出不能清掉下一轮已授的连闪机会。
    if not run.succeeded then
        self:ExitExecutionFlow("一闪退出，结束未成功的处决流程")
    end
    self:RefreshFlashUiState("一闪动作退出，保留有效的后续等待")
end

-- 这里只读伤害前证据，不写伤害参数。事件对象由引擎复用，不保留args引用。
---@param args ChangeDamageBeforeCalcEventArgs
function XBuffScript7100529:ChangeDamageBeforeCalc(args)
    Base.ChangeDamageBeforeCalc(self, args)
    if not args or args.Launcher ~= self._uuid or not self:IsEnabled() then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run and NORMAL_EXECUTION_DAMAGE[args.Id] and (args.SkillActionId or 0) == 0 then
        run = self._currentRun -- 已核实的角色ApplyMagic不带动作批次，限明确斩杀Magic使用。
    end
    if not run or run.invalidFlash or run.cancelled or not self:IsLiveEnemy(args.Target) then
        return
    end
    if run.isFlash then
        if args.Id ~= FLASH_DAMAGE or args.Target ~= run.targetUUID or run.exited or run.flowSerial ~= self._flowSerial or run.target ~= self._proxy.Level:GetActor(args.Target) then
            return
        end
        local hit = { magicId = args.Id, targetUUID = args.Target, beforeBroken = self._proxy:GetNpcInBrokenState(args.Target), time = self:Now(), contextId = args.ContextId, sourceActionId = args.SkillActionId, sourceCastId = args.SkillActionCastId }
        run.hits[#run.hits + 1] = hit
        run.latestHit = hit
    elseif NORMAL_EXECUTION_DAMAGE[args.Id] then
        local start = run.executionStart
        local legalStart = start and start.magicId == args.Id and start.targetUUID == args.Target and start.target == self._proxy.Level:GetActor(args.Target) and not run.aborted
        local nativeSource = NATIVE_EXECUTION_DAMAGE[run.actionId] == args.Id
            and run.skillId == run.actionId
            and args.SkillActionId == run.actionId
            and args.SkillActionCastId == run.castId
            and run.targetUUID == args.Target
            and run.target == self._proxy.Level:GetActor(args.Target)
            and run.flowSerial == self._flowSerial
            and not run.aborted
        if self._proxy:GetNpcInBrokenState(args.Target) or legalStart or nativeSource then
            if nativeSource and (run.actionId == 7000088 or run.actionId == 7000089) and not run.quickSourceLogged then
                run.quickSourceLogged = true
                if IsDebug and ENABLE_DEBUG_LOG then
                    Warning("7100529：角色="
                            .. tostring(self._uuid)
                            .. "，"
                            .. "原生快速一闪来源已确认，技能="
                            .. run.skillId
                            .. "，动作="
                            .. run.actionId
                            .. "，批次="
                            .. run.castId
                            .. "，目标="
                            .. args.Target
                            .. "，伤害Magic="
                            .. args.Id
                            .. "，等待真实死亡后按普通斩杀授予7100527，不直接授予7100528")
                end
            end
            self._deathCandidates[args.Target] = { run = run, magicId = args.Id, executeType = NORMAL_EXECUTION_DAMAGE[args.Id], sourceActionId = args.SkillActionId, sourceCastId = args.SkillActionCastId, time = self:Now() }
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色="
                        .. tostring(self._uuid)
                        .. "，"
                        .. "记录普通斩杀伤害，技能="
                        .. tostring(run.skillId)
                        .. "，动作="
                        .. run.actionId
                        .. "，批次="
                        .. run.castId
                        .. "，目标="
                        .. args.Target
                        .. "，伤害Magic="
                        .. args.Id
                        .. "，使用启动破韧快照="
                        .. tostring(legalStart ~= nil and legalStart ~= false)
                        .. "，匹配正式原生处决来源="
                        .. tostring(nativeSource))
            end
        else
            self._deathCandidates[args.Target] = nil
            if IsDebug and ENABLE_DEBUG_LOG then
                local logKey = "普通处决证据"
                local logReason = "目标="
                    .. args.Target
                    .. "，技能="
                    .. tostring(run.skillId)
                    .. "，动作="
                    .. run.actionId
                    .. "，批次="
                    .. run.castId
                    .. "，伤害Magic="
                    .. args.Id
                    .. "，缺少破韧或已核实原生处决来源，不能按普通血量击杀授予一闪"
                self._waitReasons = self._waitReasons or {}
                if self._waitReasons[logKey] ~= logReason then
                    self._waitReasons[logKey] = logReason
                    if logReason then
                        Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                    end
                end
            end
        end
    else
        self._deathCandidates[args.Target] = nil
    end
end

---@param launcherId number
---@param targetId number
---@param magicId number
function XBuffScript7100529:OnNpcBrokenAfter(launcherId, targetId, magicId)
    Base.OnNpcBrokenAfter(self, launcherId, targetId, magicId)
    if launcherId ~= self._uuid or magicId ~= FLASH_DAMAGE then
        return
    end
    local run = self._activeFlash
    if run and run.targetUUID == targetId and run.latestHit and run.latestHit.breakConfirmed and run.latestHit.brokeTarget then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "本击进入弱点破坏，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，目标=" .. targetId)
        end
    end
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
---@param killerUUID number
---@param magicId number
---@param deathType number
---@param deathId number
---@param reviveType number
---@param reviveId number
function XBuffScript7100529:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    -- 已核实引擎先DoDeath再发NpcDie；直接调用回调不能把仍存活目标当成死亡。
    if not self._proxy:CheckNpc(npcUUID) or not self._proxy:IsNpcDead(npcUUID) then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "死亡" .. tostring(npcUUID)
            local logReason = "收到死亡通知但实体未确认死亡，忽略"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return
    end
    local previous = self._deaths[npcUUID]
    if not previous then
        self._deaths[npcUUID] = { killerUUID = killerUUID, magicId = magicId, time = self:Now() }
    end
    if npcUUID == self._uuid then
        self:ResetFlow("指挥官死亡")
        return
    end
    local candidate = self._deathCandidates[npcUUID]
    if not isPlayer and killerUUID == self._uuid then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "敌人真实死亡，目标=" .. npcUUID .. "，死亡Magic=" .. tostring(magicId) .. "，合法斩杀记录=" .. tostring(candidate ~= nil))
        end
        if candidate and candidate.magicId == magicId then
            self:ConfirmExecution(npcUUID, candidate.run, candidate.executeType)
        end
    end
    self._deathCandidates[npcUUID], self._externalSuccesses[npcUUID] = nil, nil
end

---@param npcUUID number
---@param npcPlaceId number
---@param npcKind number
---@param isPlayer boolean
function XBuffScript7100529:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self._deaths[npcUUID], self._executed[npcUUID] = nil, nil
    self._deathCandidates[npcUUID], self._externalSuccesses[npcUUID] = nil, nil
    if npcUUID == self._uuid then
        self:ResetFlow("指挥官复活，旧机会不继承")
    end
    for _, run in pairs(self._runs) do
        if run.targetUUID == npcUUID or (run.executionStart and run.executionStart.targetUUID == npcUUID) then
            if run.isFlash then
                self:CancelFlashRun(run, "本次目标复活，旧命中与死亡确认作废")
            else
                run.cancelled = true
            end
            run.executionStart = nil
        end
    end
end

---@param casterUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript7100529:OnNpcAddBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == INITIAL_BUFF or buffId == CHAIN_BUFF then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "资格Buff添加事件，Buff=" .. buffId .. "，实例=" .. tostring(buffUUID))
        end
        self:RefreshFlashUiState("阶段资格添加事件")
    elseif buffId == RAPID_SHOOT_QUALIFICATION_BUFF then
        local run = self._activeFlash or self._currentRun
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "获得快速强化射击资格，Buff="
                    .. buffId
                    .. "，实例="
                    .. tostring(buffUUID)
                    .. "，保留一闪流程，技能="
                    .. tostring(run and run.skillId or 0)
                    .. "，动作="
                    .. tostring(run and run.actionId or 0)
                    .. "，目标="
                    .. tostring(run and run.targetId or 0))
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

---@param eventType number
---@param args table
function XBuffScript7100529:HandleEvent(eventType, args)
    if self._terminated then
        return
    end
    if eventType == NpcDamage then
        self:HandleDamage(args)
    elseif eventType == NpcBreak then
        self:HandleBreak(args)
    elseif eventType == SUCCESS_WORLD_EVENT then
        self:OnExecuteEnemySuccess(args)
    else
        Base.HandleEvent(self, eventType, args)
    end
end

---@param eventType number
---@param args table
function XBuffScript7100529:HandleLuaEvent(eventType, args)
    Base.HandleLuaEvent(self, eventType, args)
    if not self._terminated and eventType == SUCCESS_LUA_EVENT then
        self:OnExecuteEnemySuccess(args)
    end
end

---@param dt number
function XBuffScript7100529:Update(dt)
    Base.Update(self, dt)
    -- 从此前非持久登记版首次热更时，已有实例不会重跑ScriptInit；只恢复无人登记的本控实例。
    -- 不覆盖后来登记的新实例，不复活取消控制或已终止的实例，也不重置已经确认的本轮结果。
    if not self._controlCancelled and not self._terminated and self:IsLocalCommander() and self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF) and not _registry.Get(self._uuid) then
        _registry.Register(self._uuid, self)
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "更新时恢复已有主Buff登记，Buff实例=" .. tostring(self._buffUUID) .. "，登记表=" .. tostring(_registry) .. "，沿用现有阶段，不重新初始化动作")
        end
    end
    local enabled = self:IsEnabled()
    if not enabled then
        if self._hadControl then
            self:ResetFlow("主Buff/手操/控制权门禁失效")
        end
        self._hadControl = false
        self:RefreshFlashUiState("主Buff或本控已失效")
        self:ReleaseFlashUi("主Buff或本控已失效")
        return
    end
    self:InstallNativeExecutionBridge()
    self:InstallNativeSkillBridge()
    self._hadControl = true
    if self._prepared and self:Now() - self._prepared.preparedAt >= EXECUTION_TIMEOUT then
        self:CancelPreparedSkill(self._prepared.skillId, "动作开始确认超时")
    end
    local active = self._activeFlash
    if active and active.cancelled then
        self:CancelFlashRun(active, "回收已经作废的活动批次")
    elseif active and not self:CheckFlashTimeout(active) then
        self:CheckFlashAction(active)
    end
    self:ProcessFlashExecution()
    self:ProcessGrants()
    self:RefreshFlashUiState("更新资格、动作及等待状态")
    -- UI 异常后回收输入和显示状态，继续执行本帧记录清理。
    local uiOk, uiError = pcall(self.UpdateFlashUi, self)
    if not uiOk then
        self:ReleaseFlashUi("一闪UI更新异常")
        Error("[7100529] 一闪UI更新失败：" .. tostring(uiError))
    end
    local now = self:Now()
    for key, run in pairs(self._runs) do
        if run ~= self._activeFlash and run ~= self._currentRun and now - run.createdAt > RECORD_KEEP_SECONDS then
            self._runs[key] = nil
        end
    end
    for targetId, candidate in pairs(self._deathCandidates) do
        if now - candidate.time > RECORD_KEEP_SECONDS then
            self._deathCandidates[targetId] = nil
        end
    end
end

function XBuffScript7100529:CancelControl()
    self._controlCancelled = true
    self:ReleaseFlashUi("取消本控回调")
    self:ResetFlow("取消本控回调")
    self._hadControl = false
    _registry.Unregister(self._uuid, self)
    Base.CancelControl(self)
end

function XBuffScript7100529:Terminate()
    self:ReleaseFlashUi("主Buff移除")
    self._terminated = true
    self:ResetFlow("主Buff移除")
    _registry.Unregister(self._uuid, self)
    for _, eventId in ipairs(EVENTS) do
        self._proxy:UnregisterEvent(eventId)
    end
    self._proxy:UnregisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)
    Base.Terminate(self)
    self._deaths = self._deaths or {}
    for key in pairs(self._deaths) do
        self._deaths[key] = nil
    end
    self._executed = self._executed or {}
    for key in pairs(self._executed) do
        self._executed[key] = nil
    end
    self._waitReasons = self._waitReasons or {}
    for key in pairs(self._waitReasons) do
        self._waitReasons[key] = nil
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------

function XBuffScript7100529:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    for _, eventId in ipairs(EVENTS) do
        self._proxy:RegisterEvent(eventId)
    end
    self._proxy:RegisterEventByTarget(NpcChangeDamageBeforeCalc, self._uuid)
end

---@param uuid number
---@param controller table
---@return boolean
function _registry.Register(uuid, controller)
    if not uuid or uuid == 0 or not controller then
        return false
    end
    if _controllers[uuid] == controller then
        return true
    end
    local replaced = _controllers[uuid] ~= nil
    _controllers[uuid] = controller
    if IsDebug then
        Debug("[正式一闪529登记] 角色=" .. tostring(uuid) .. "，主Buff=7100529，登记表=" .. tostring(_registry) .. "，Buff实例=" .. tostring(controller._buffUUID) .. "，登记控制器，替换旧实例=" .. tostring(replaced))
    end
    return true
end

---@param uuid number
---@return XBuffScript7100529|nil
function _registry.Get(uuid)
    return _controllers[uuid]
end

---@param uuid number
---@param controller table
---@param reason string
---@return boolean
function _registry.Unregister(uuid, controller, reason)
    if not controller or _controllers[uuid] ~= controller then
        return false
    end
    _controllers[uuid] = nil
    if IsDebug then
        Debug("[正式一闪529登记] 角色=" .. tostring(uuid) .. "，主Buff=7100529，解除控制器登记，原因=" .. tostring(reason) .. "，登记表=" .. tostring(_registry))
    end
    if next(_controllers) == nil and _nativeExecutionBridge.Restore then
        _nativeExecutionBridge.Restore()
    end
    return true
end

-- 【临时角色适配，后续可迁移回正式角色门禁】
-- 不修改Char_7000.lua文件，只包装真实角色类的两个自动处决回调。
-- 当前核实：7100111/7100112在这两个回调中只处理压制斩/空中红球投技。
-- 状态1/2/3时在原回调的Abort之前拦截；状态0/4及其它Magic完整调用原逻辑。
-- 引擎XFightBase.HandleEvent在每次事件动态查找方法，因此已创建的角色同样生效。
-- 最后一个控制器注销时，仅恢复仍属于本包装的方法，不覆盖其他脚本的后续改动。
---@param class table
---@param name string
---@param method function
function ReplaceClassMethod(class, name, method)
    -- XClass在调试模式会对普通赋值报重复定义；运行时适配使用已公开的虚表接口。
    rawset(assert(GetClassVirtualTable(class), "7100529：缺少角色或技能虚表"), name, method)
end

function _nativeExecutionBridge.Restore()
    local char = _nativeExecutionBridge.char
    for name, Wrapper in pairs(_nativeExecutionBridge.wrappers) do
        if char and char[name] == Wrapper then
            local own = _nativeExecutionBridge.originalOwn and _nativeExecutionBridge.originalOwn[name]
            if own then
                ReplaceClassMethod(char, name, own.value)
            else
                ReplaceClassMethod(char, name, _nativeExecutionBridge.originals[name])
            end
        end
    end
    local skill = _nativeExecutionBridge.skill
    for name, Wrapper in pairs(_nativeExecutionBridge.skillWrappers or EMPTY_LIST) do
        if skill and skill[name] == Wrapper then
            local own = _nativeExecutionBridge.skillOriginalOwn and _nativeExecutionBridge.skillOriginalOwn[name]
            if own then
                ReplaceClassMethod(skill, name, own.value)
            else
                ReplaceClassMethod(skill, name, _nativeExecutionBridge.skillOriginals[name])
            end
        end
    end
    _nativeExecutionBridge.char = nil
    _nativeExecutionBridge.skill = nil
    _nativeExecutionBridge.originals = _nativeExecutionBridge.originals or {}
    for key in pairs(_nativeExecutionBridge.originals) do
        _nativeExecutionBridge.originals[key] = nil
    end
    _nativeExecutionBridge.wrappers = _nativeExecutionBridge.wrappers or {}
    for key in pairs(_nativeExecutionBridge.wrappers) do
        _nativeExecutionBridge.wrappers[key] = nil
    end
    _nativeExecutionBridge.originalOwn = _nativeExecutionBridge.originalOwn or {}
    for key in pairs(_nativeExecutionBridge.originalOwn) do
        _nativeExecutionBridge.originalOwn[key] = nil
    end
    _nativeExecutionBridge.skillOriginals = _nativeExecutionBridge.skillOriginals or {}
    for key in pairs(_nativeExecutionBridge.skillOriginals) do
        _nativeExecutionBridge.skillOriginals[key] = nil
    end
    _nativeExecutionBridge.skillWrappers = _nativeExecutionBridge.skillWrappers or {}
    for key in pairs(_nativeExecutionBridge.skillWrappers) do
        _nativeExecutionBridge.skillWrappers[key] = nil
    end
    _nativeExecutionBridge.skillOriginalOwn = _nativeExecutionBridge.skillOriginalOwn or {}
    for key in pairs(_nativeExecutionBridge.skillOriginalOwn) do
        _nativeExecutionBridge.skillOriginalOwn[key] = nil
    end
    if IsDebug then
        Debug("[正式一闪529适配] 主Buff=7100529，所有控制器已注销，恢复原角色自动处决和普通Skill入口")
    end
end

function XBuffScript7100529:InstallNativeSkillBridge()
    local skill = require("Skill/Common/XSkillBase")
    _nativeExecutionBridge.skill = skill
    _nativeExecutionBridge.skillOriginals = _nativeExecutionBridge.skillOriginals or {}
    _nativeExecutionBridge.skillWrappers = _nativeExecutionBridge.skillWrappers or {}
    _nativeExecutionBridge.skillOriginalOwn = _nativeExecutionBridge.skillOriginalOwn or {}
    local changed = false
    for _, name in ipairs(SKILL_BRIDGE_METHODS) do
        -- 角色或基类热重载会清虚表；不能只凭“安装过”跳过复核。
        if skill[name] ~= _nativeExecutionBridge.skillWrappers[name] then
            local original = assert(skill[name], "7100529：缺少正式Skill入口=" .. name)
            _nativeExecutionBridge.skillOriginalOwn[name] = { value = rawget(GetClassVirtualTable(skill), name) }
            local function Wrapper(instance, ...)
                local controller = _registry.Get(instance._uuid)
                if controller and NORMAL_EXECUTION_ACTIONS[instance.SkillId] and controller:IsNativeExecutionBlocked() then
                    if IsDebug and ENABLE_DEBUG_LOG then
                        local logKey = "普通Skill入口:" .. name .. ":" .. tostring(instance.SkillId)
                        local logReason = "一闪独占，拒绝普通处决，技能=" .. tostring(instance.SkillId) .. "，状态=" .. controller:GetFlashUiState() .. "，保留正式105输入"
                        controller._waitReasons = controller._waitReasons or {}
                        if controller._waitReasons[logKey] ~= logReason then
                            controller._waitReasons[logKey] = logReason
                            if logReason then
                                Warning("7100529：角色=" .. tostring(controller._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                            end
                        end
                    end
                    return false
                end
                return original(instance, ...)
            end
            _nativeExecutionBridge.skillOriginals[name], _nativeExecutionBridge.skillWrappers[name] = original, Wrapper
            ReplaceClassMethod(skill, name, Wrapper)
            changed = true
        end
    end
    if changed then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "安装或恢复临时普通Skill门禁，入口=IsReady/Exec，普通斩杀=83/84/88/89/111/112，一闪=119/120优先")
        end
    end
end

function XBuffScript7100529:InstallNativeExecutionBridge()
    -- 仅在Buff实例初始化时读取角色；模块加载时不反向require角色，避免Skill先加载时循环引用。
    local char = require("Character/Char_7000")
    local callbacks = EXECUTION_BRIDGE_METHODS
    for _, name in ipairs(callbacks) do
        assert(type(char[name]) == "function", "7100529：最新角色缺少自动处决回调=" .. name)
    end
    _nativeExecutionBridge.char = char
    _nativeExecutionBridge.originalOwn = _nativeExecutionBridge.originalOwn or {}
    local changed = false
    for _, name in ipairs(callbacks) do
        if char[name] ~= _nativeExecutionBridge.wrappers[name] then
            local original = char[name]
            _nativeExecutionBridge.originalOwn[name] = { value = rawget(GetClassVirtualTable(char), name) }
            local function Wrapper(role, launcherId, targetId, magicId, ...)
                local controller = _registry.Get(role._uuid)
                if controller and (magicId == 7100111 or magicId == 7100112) then
                    if controller:IsNativeExecutionBlocked() then
                        if IsDebug and ENABLE_DEBUG_LOG then
                            local logKey = "角色自动处决:" .. name .. ":" .. tostring(magicId)
                            local logReason = "入口="
                                .. name
                                .. "，目标="
                                .. tostring(targetId)
                                .. "，动作="
                                .. tostring(magicId == 7100111 and 7000083 or 7000084)
                                .. "，伤害Magic="
                                .. tostring(magicId)
                                .. "，一闪状态="
                                .. tostring(controller:GetFlashUiState())
                                .. "，在原角色Abort前拦截"
                            controller._waitReasons = controller._waitReasons or {}
                            if controller._waitReasons[logKey] ~= logReason then
                                controller._waitReasons[logKey] = logReason
                                if logReason then
                                    Warning("7100529：角色=" .. tostring(controller._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                                end
                            end
                        end
                        return
                    end
                    if IsDebug and ENABLE_DEBUG_LOG then
                        local key = "角色自动处决:" .. name .. ":" .. tostring(magicId)
                        if controller._waitReasons and controller._waitReasons[key] then
                            Warning("7100529：角色="
                                    .. tostring(controller._uuid)
                                    .. "，"
                                    .. "解除等待，项目="
                                    .. key
                                    .. "，目标="
                                    .. tostring(targetId)
                                    .. "，动作="
                                    .. tostring(magicId == 7100111 and 7000083 or 7000084)
                                    .. "，伤害Magic="
                                    .. tostring(magicId)
                                    .. "，一闪独占结束，恢复原角色自动处决")
                        end
                        controller._waitReasons = controller._waitReasons or {}
                        controller._waitReasons[key] = nil
                    end
                end
                return original(role, launcherId, targetId, magicId, ...)
            end
            _nativeExecutionBridge.originals[name], _nativeExecutionBridge.wrappers[name] = original, Wrapper
            ReplaceClassMethod(char, name, Wrapper)
            changed = true
        end
    end
    if changed then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "安装或恢复临时角色回调适配，角色脚本=7000，拦截Magic=7100111/7100112，动作=7000083/7000084，不修改角色文件")
        end
    end
end

---@param actionId number
---@param castId number
---@return string
function RunKey(actionId, castId)
    return tostring(actionId) .. ":" .. tostring(castId)
end

---@return number|nil
function XBuffScript7100529:GetEffectLevel()
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level ~= floor(level) or level < 1 or level > MAX_BUFF_LEVEL then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "资格等级"
            local logReason = "主Buff等级不是1至3的整数，实际=" .. tostring(level)
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        self._waitReasons = self._waitReasons or {}
        self._waitReasons["资格等级"] = nil
    end
    return level
end

---@return number
function XBuffScript7100529:Now()
    return self._proxy:GetNpcTime(self._uuid)
end

---@return boolean
function XBuffScript7100529:IsLocalCommander()
    if self._terminated or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) or self._proxy:GetLocalPlayerNpcId() ~= self._uuid then
        return false
    end
    local npc = self._proxy.Level:GetActor(self._uuid)
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return npc ~= nil and npc.IsLocalControl and template ~= nil and (template.Id == 7000 or template.BaseNpcId == 7000)
end

---@return boolean
function XBuffScript7100529:IsEnabled()
    return self:IsLocalCommander() and self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF) and _registry.Get(self._uuid) == self
end

-- 资格消费不等于流程结束；释放中、真实斩杀后的等待必须跨越527/528都不存在的空窗。
---@return number
function XBuffScript7100529:GetFlashUiState()
    if not self:IsEnabled() then
        return UI_NONE
    end
    if self._prepared or self._pendingGrant or self._grantTransition then
        return UI_BUSY
    end
    local active = self._activeFlash
    if active and not active.succeeded and not active.cancelled then
        return UI_BUSY
    end
    if self._proxy:CheckBuffByKind(self._uuid, CHAIN_BUFF) then
        return UI_CHAIN
    end
    if self._proxy:CheckBuffByKind(self._uuid, INITIAL_BUFF) then
        return UI_INITIAL
    end
    local normal = self._normalExecutionRun
    if normal and not normal.exited and not normal.cancelled and not normal.succeeded then
        local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasAction and actionId == normal.actionId and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == normal.castId then
            return UI_NATIVE_RUNNING
        end
    end
    return UI_NONE
end

---@param reason string
function XBuffScript7100529:RefreshFlashUiState(reason)
    -- 旧实例收尾不能清掉后来登记的控制器状态；角色销毁后不调用缺少空保护的备注接口。
    if _registry.Get(self._uuid) ~= self or not self._proxy:CheckNpc(self._uuid) then
        return
    end
    local state = self:GetFlashUiState()
    if self._publishedUiState == state then
        return
    end
    self._proxy:SetNpcNoteInt(self._uuid, FLASH_UI_NOTE, state)
    local old = self._publishedUiState
    self._publishedUiState = state
    local run = self._activeFlash or self._normalExecutionRun
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "一闪UI独占状态变化，旧状态="
                .. tostring(old)
                .. "，新状态="
                .. state
                .. "，状态说明=0普通/1首闪/2连闪/3处理等待/4普通斩杀进行中，备注="
                .. FLASH_UI_NOTE
                .. "，资格527="
                .. tostring(self._proxy:CheckBuffByKind(self._uuid, INITIAL_BUFF))
                .. "，资格528="
                .. tostring(self._proxy:CheckBuffByKind(self._uuid, CHAIN_BUFF))
                .. "，技能="
                .. tostring(run and run.skillId or 0)
                .. "，动作="
                .. tostring(run and run.actionId or 0)
                .. "，目标="
                .. tostring(run and run.targetUUID or 0)
                .. "，原因="
                .. tostring(reason))
    end
end

-- 【临时UI实现，迁移时整段替换】仅操作词缀自己的美术副本，不覆盖公共面板源码。
-- 资格阶段从正式Skill.IsReady取可点击状态；所有点击仍进入原InputManager和Skill输出轨。
---@param ui table
---@param hidden boolean
function SetNativeUiEffectsHidden(ui, hidden)
    -- 原处决启动环含粒子渲染器，不受CanvasGroup透明度控制；只屏蔽绘制，不改播放时序。
    if hidden and not ui.originalRenderers then
        ui.RendererStorage = ui.RendererStorage or {}
        ui.originalRenderers = ui.RendererStorage
        ui.RendererCount = 0
        local renderers = ui.original:GetComponentsInChildren(typeof(Renderer), true)
        for i = 0, renderers.Length - 1 do
            local renderer = renderers[i]
            if not UObjIsNil(renderer) then
                local index = ui.RendererCount + 1
                local entry = ui.originalRenderers[index]
                if not entry then
                    entry = {}
                    ui.originalRenderers[index] = entry
                end
                entry.renderer, entry.forceRenderingOff = renderer, renderer.forceRenderingOff
                ui.RendererCount = index
            end
        end
    end
    -- 旧热更实例仍可使用原列表，新的存储仅遍历本轮有效快照。
    local rendererCount = ui.originalRenderers and (ui.RendererCount or #ui.originalRenderers) or 0
    for index = 1, rendererCount do
        local entry = ui.originalRenderers[index]
        if not UObjIsNil(entry.renderer) then
            if hidden then
                entry.renderer.forceRenderingOff = true
            else
                entry.renderer.forceRenderingOff = entry.forceRenderingOff
            end
        end
    end
    if not hidden and ui.originalRenderers then
        for _, entry in ipairs(ui.originalRenderers) do
            entry.renderer = nil
        end
        ui.originalRenderers = nil
        ui.RendererCount = 0
    end
end

function XBuffScript7100529:CreateFlashUi()
    -- 热更沿用Buff实例，但旧副本已经染坏键位提示；必须回收重建，不能只替换渲染函数。
    if self._flashUi and self._flashUi.revision ~= SCRIPT_REVISION then
        self:ReleaseFlashUi("UI修订变化，重建美术副本，保留现有527/528资格")
        self._nextUiRetry = false
    end
    if self._flashUi or not ENABLE_TEMP_UI or not IsClient then
        return
    end
    local now = self:Now()
    if self._nextUiRetry and now < self._nextUiRetry then
        return
    end
    self._nextUiRetry = now + UI_RETRY_INTERVAL
    local ui, root
    local ok, reason = pcall(function()
        local fight = self._proxy.Level.Fight
        if not fight or not fight.UiManager then
            return
        end
        local panel = fight.UiManager:GetUi(typeof(XUiHaru2FightPTPanel))
        local nodes = panel and panel.UiNodes
        if not nodes then
            return
        end
        local node, original, originalButton
        for i = 0, nodes.Count - 1 do
            local candidate = nodes[i]
            if not UObjIsNil(candidate.UiObject) then
                local component = candidate.UiObject:GetObject("PanelPR", false)
                local btn = candidate.UiObject:GetObject("BtnPR", false)
                if not UObjIsNil(component) and not UObjIsNil(btn) then
                    node, original, originalButton = candidate, component, btn
                    break
                end
            end
        end
        if UObjIsNil(original) or UObjIsNil(node.GameObject) then
            return
        end
        -- 不假定BtnPR是PanelPR直接子节点，按同一资源绑定中的真实相对层级定位。
        for index = #_buttonPath, 1, -1 do
            _buttonPath[index] = nil
        end
        local cursor = originalButton.transform
        while not UObjIsNil(cursor) and cursor ~= original.transform do
            insert(_buttonPath, 1, cursor.name)
            cursor = cursor.parent
        end
        assert(cursor == original.transform and #_buttonPath > 0, "BtnPR不在绑定PanelPR内，不能复用错误的UI层级")
        -- 在创建Unity对象之前冻结路径，后续实例创建不会覆盖本次路径。
        local buttonPath = concat(_buttonPath, "/")
        local originalRoot = node.GameObject.transform
        root = GameObject("CommanderFlash529_" .. tostring(self._uuid), typeof(RectTransform))
        local rect = root.transform
        rect:SetParent(originalRoot.parent, false)
        rect.anchorMin, rect.anchorMax, rect.pivot = originalRoot.anchorMin, originalRoot.anchorMax, originalRoot.pivot
        rect.offsetMin, rect.offsetMax = originalRoot.offsetMin, originalRoot.offsetMax
        rect.localScale, rect.localRotation = originalRoot.localScale, originalRoot.localRotation
        local clone = Instantiate(original.gameObject)
        clone.name = "PanelFlash529"
        clone.transform:SetParent(rect, false)
        clone:SetActive(false)
        local buttonTransform = clone.transform:Find(buttonPath)
        assert(not UObjIsNil(buttonTransform), "复用资源缺少PanelPR/BtnPR")
        local button = buttonTransform:GetComponent(typeof(XUiWidget))
        assert(not UObjIsNil(button), "复用BtnPR缺少XUiWidget")
        -- 副本不保留原按钮回调，避免普通处决与一闪各提交一次输入。
        button:RemoveAllListeners()
        local group = clone:GetComponent(typeof(CanvasGroup))
        -- Unity缺失组件也可能返回非nil代理；必须按工程统一判空再读取alpha。
        if UObjIsNil(group) then
            group = clone:AddComponent(typeof(CanvasGroup))
        end
        local originalGroup = original:GetComponent(typeof(CanvasGroup))
        if UObjIsNil(originalGroup) then
            originalGroup = original.gameObject:AddComponent(typeof(CanvasGroup))
        end
        assert(not UObjIsNil(group) and not UObjIsNil(originalGroup), "一闪或原处决CanvasGroup创建失败")
        ui = {
            root = root,
            clone = clone,
            node = node,
            original = original,
            button = button,
            originalButton = originalButton,
            revision = SCRIPT_REVISION,
            group = group,
            originalGroup = originalGroup,
            fight = fight,
            colors = {},
            originalAlpha = originalGroup.alpha,
            originalInteractable = originalGroup.interactable,
            originalBlocksRaycasts = originalGroup.blocksRaycasts,
        }
        -- 恢复已验收版范围：只染主体正常/半透样式，不碰键位提示、遮罩或启动特效。
        for _, name in ipairs(BUTTON_VISUAL_NAMES) do
            local visual = button.transform:Find(name)
            if not UObjIsNil(visual) then
                local graphics = visual:GetComponentsInChildren(typeof(Graphic), true)
                for i = 0, graphics.Length - 1 do
                    local graphic = graphics[i]
                    if not UObjIsNil(graphic) then
                        ui.colors[#ui.colors + 1] = { graphic = graphic }
                    end
                end
            end
        end
        if #ui.colors == 0 then
            local graphic = button:GetComponent(typeof(Graphic))
            if not UObjIsNil(graphic) then
                ui.colors[1] = { graphic = graphic }
            end
        end
        ui.down = function()
            self:OnFlashUiDown()
        end
        ui.up = function()
            self:OnFlashUiUp()
        end
        button:AddPointerDownListener(ui.down)
        button:AddPointerUpListener(ui.up)
        button:AddPointerExitListener(ui.up)
        self._flashUi = ui
        -- 公共UI可能在Buff更新后刷新；渲染前只同步显隐和颜色，不推进技能或计时。
        ui.render = function()
            local rendered, renderError = pcall(self.RenderFlashUi, self)
            if not rendered then
                Error("[7100529] 一闪UI渲染失败：" .. tostring(renderError))
            end
        end
        preWillRenderCanvases("+", ui.render)
        ui.renderRegistered = true
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "恢复临时一闪UI，修订=" .. SCRIPT_REVISION .. "，按键=105，资源=PanelPR/BtnPR，首闪119=青色，连闪120=黄色，图形数量=" .. #ui.colors)
        end
    end)
    if not ok then
        self._flashUi = ui
        self:ReleaseFlashUi("UI创建失败：" .. tostring(reason))
        if not UObjIsNil(root) and not ui then
            Destroy(root)
        end
        Error("7100529 UI 创建失败，角色=" .. tostring(self._uuid) .. "，原因=" .. tostring(reason))
    elseif self._flashUi then
        if IsDebug and ENABLE_DEBUG_LOG then
            self._waitReasons = self._waitReasons or {}
            self._waitReasons["一闪UI绑定"] = nil
        end
    else
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "一闪UI绑定"
            local logReason = "正式PT面板或PanelPR尚未加载，等待下次检查"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
    end
end

-- 只读正式输入门禁；IsReady(nil)本身不能证明105或对应技能组可接收点击。
---@return boolean, string|nil
function XBuffScript7100529:CheckFlashUiInput()
    local ui = self._flashUi
    local fight = ui and ui.fight
    local input = fight and fight.InputManager
    if not input or not fight.ShouldUpdateLevel or not input.InputEnabled then
        return false, "战斗暂停或输入未启用"
    end
    local keyId = Haru2BreakPursuitStartSkill
    if not input:CheckOperationEnabled(keyId) then
        return false, "正式105操作键被屏蔽"
    end
    local owner = self._proxy.Level:GetActor(self._uuid)
    local handler = owner and owner.InputHandleComponent
    local key = handler and handler:GetOperationKey(keyId)
    if not key or not key.IsEnableState then
        return false, "105操作键或当前技能组未就绪"
    end
    local groupId = self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.Haru2BreakPursuitStartSkill)
    if groupId == 0 or not self._proxy:CheckSkillGroupEnable(self._uuid, groupId) then
        return false, "105当前技能组未激活，技能组=" .. tostring(groupId)
    end
    return true
end

function XBuffScript7100529:UpdateFlashUi()
    if not self:IsEnabled() then
        self:ReleaseFlashUi("主词缀或手操门禁结束")
        return
    end
    self:CreateFlashUi()
    local ui = self._flashUi
    if not ui then
        return
    end
    if ui.pressed and (ui.upPending or self:GetFlashUiState() ~= ui.pressState) and self:Now() - ui.downAt >= UI_INPUT_SAMPLE_SECONDS then
        self:ReleaseFlashUiInput("短按已完成正式采样，或资格已消费")
    end
    local state = self:GetFlashUiState()
    local skillId = state == UI_CHAIN and 7000120 or state == UI_INITIAL and 7000119 or nil
    ui.visible, ui.ready, ui.reason = false, false, nil
    if skillId then
        local selected = self:SelectFlashTarget()
        ui.visible = selected ~= nil
        if selected then
            local owner = self._proxy.Level:GetActor(self._uuid)
            local skills = owner and owner.SkillComponentNew
            local exists, skill = false, nil
            if skills then
                exists, skill = skills:TryGetSkill(skillId)
            end
            if exists and skill then
                local inputReady, inputReason = self:CheckFlashUiInput()
                ui.ready = inputReady and skill:IsReady(nil)
                ui.reason = not inputReady and inputReason or nil
            else
                ui.reason = "正式Skill实例不存在，技能=" .. skillId
            end
        else
            ui.reason = "10米内没有有效敌人"
        end
    end
    if ui.lastState ~= state or ui.lastVisible ~= ui.visible or ui.lastReady ~= ui.ready or ui.lastReason ~= ui.reason then
        ui.lastState, ui.lastVisible, ui.lastReady, ui.lastReason = state, ui.visible, ui.ready, ui.reason
        ui.lastStatus = tostring(state) .. ":" .. tostring(ui.visible) .. ":" .. tostring(ui.ready) .. ":" .. tostring(ui.reason)
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "一闪按钮显示/可点击变化，状态="
                    .. state
                    .. "，技能="
                    .. tostring(skillId)
                    .. "，显示="
                    .. tostring(ui.visible)
                    .. "，可点击="
                    .. tostring(ui.ready)
                    .. "，原因="
                    .. tostring(ui.reason or (ui.ready and "正式Skill预检通过" or "正式Skill预检未通过")))
        end
    end
    self:RenderFlashUi()
end

function XBuffScript7100529:RenderFlashUi()
    local ui = self._flashUi
    if not ui then
        return
    end
    if UObjIsNil(ui.root) or UObjIsNil(ui.clone) or UObjIsNil(ui.button) or UObjIsNil(ui.group) or UObjIsNil(ui.originalGroup) then
        self:ReleaseFlashUi("原面板或副本组件已销毁，保留资格并等待重新绑定")
        return
    end
    local state = self:GetFlashUiState()
    local exclusive = state ~= UI_NONE
    SetNativeUiEffectsHidden(ui, exclusive)
    if not exclusive then
        if ui.hiddenOriginal then
            ui.originalGroup.alpha = ui.originalAlpha
            ui.originalGroup.interactable = ui.originalInteractable
            ui.originalGroup.blocksRaycasts = ui.originalBlocksRaycasts
            ui.hiddenOriginal = false
            ui.node.Proxy:RefreshPrStartReadyByLockTarget()
        end
    else
        ui.hiddenOriginal = true
        ui.originalGroup.alpha, ui.originalGroup.interactable, ui.originalGroup.blocksRaycasts = 0, false, false
    end
    local visible = exclusive and (state == UI_INITIAL or state == UI_CHAIN) and ui.visible
    ui.clone:SetActive(visible == true)
    if not visible then
        return
    end
    ui.root.transform:SetAsLastSibling()
    ui.button.gameObject:SetActive(true)
    ui.group.alpha, ui.group.interactable, ui.group.blocksRaycasts = ui.ready and 1 or 0.5, ui.ready == true, true
    -- 副本可能克隆到原处决的禁用样式，子按钮CanvasGroup也必须按一闪就绪状态复原。
    local buttonGroup = ui.button:GetComponent(typeof(CanvasGroup))
    if not UObjIsNil(buttonGroup) then
        buttonGroup.alpha, buttonGroup.interactable, buttonGroup.blocksRaycasts = 1, ui.ready == true, true
    end
    local normal = ui.button.transform:Find("Normal")
    local semi = ui.button.transform:Find("NormalSemiTransparent")
    if not UObjIsNil(normal) then
        normal.gameObject:SetActive(true)
    end
    if not UObjIsNil(semi) then
        semi.gameObject:SetActive(false)
    end
    local rgb = state == UI_CHAIN and CHAIN_UI_COLOR or INITIAL_UI_COLOR
    for _, entry in ipairs(ui.colors) do
        if not UObjIsNil(entry.graphic) then
            -- 保留当前美术/动画透明度，不把克隆瞬间的半透明状态永久写回。
            entry.graphic.color = Color(rgb[1], rgb[2], rgb[3], entry.graphic.color.a)
        end
    end
    local mask = ui.button.transform:Find("PanelDisableMask")
    if not UObjIsNil(mask) then
        mask.gameObject:SetActive(not ui.ready)
    end
    -- 仅在显示状态变化时采样，不逐帧刷屏；记录主图和原/副本坐标，定位残环与裁切。
    if IsDebug and (ui.lastVisualState ~= state or ui.lastVisualReady ~= ui.ready or ui.lastVisualStatus ~= ui.lastStatus) then
        ui.lastVisualState, ui.lastVisualReady, ui.lastVisualStatus = state, ui.ready, ui.lastStatus
        local ok, reason = pcall(function()
            local icon = ui.button.transform:Find("Normal/Icon")
            local graphic = not UObjIsNil(icon) and icon:GetComponent(typeof(Graphic)) or nil
            local iconStatus = "主图节点或组件缺失"
            if not UObjIsNil(graphic) then
                iconStatus = "激活=" .. tostring(icon.gameObject.activeInHierarchy) .. "，启用=" .. tostring(graphic.enabled) .. "，透明度=" .. tostring(graphic.color.a)
            end
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色="
                        .. tostring(self._uuid)
                        .. "，"
                        .. "一闪UI画面采样，状态="
                        .. state
                        .. "，技能="
                        .. (state == UI_CHAIN and 7000120 or 7000119)
                        .. "，主图="
                        .. iconStatus
                        .. "，原按钮位置="
                        .. tostring(ui.originalButton.transform.position)
                        .. "，一闪按钮位置="
                        .. tostring(ui.button.transform.position)
                        .. "，原面板缩放="
                        .. tostring(ui.node.GameObject.transform.localScale)
                        .. "，副本根缩放="
                        .. tostring(ui.root.transform.localScale)
                        .. "，已屏蔽原处决粒子数量="
                        .. tostring(ui.originalRenderers and (ui.RendererCount or #ui.originalRenderers) or 0))
            end
        end)
        if not ok then
            Error("7100529 UI 画面采样失败，角色=" .. tostring(self._uuid) .. "，原因=" .. tostring(reason))
        end
    end
end

function XBuffScript7100529:OnFlashUiDown()
    local ui = self._flashUi
    if not ui or ui.pressed then
        return
    end
    self:UpdateFlashUi()
    if self._flashUi ~= ui then
        return
    end
    if not ui.visible or not ui.ready or not self:IsEnabled() then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "一闪按钮点击"
            local logReason = "正式Skill未就绪或资格已结束"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return
    end
    ui.pressed, ui.upPending, ui.downAt, ui.pressState = true, false, self:Now(), self:GetFlashUiState()
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "一闪按钮按下，状态="
                .. ui.pressState
                .. "，技能="
                .. (ui.pressState == UI_CHAIN and 7000120 or 7000119)
                .. "，按键=105，提交正式UI指针Down，目标="
                .. tostring(self:SelectFlashTarget()))
    end
    local ok, err = pcall(function()
        -- XLua检查的是C#枚举类型，不能传XDlcFightEnum里的同值Lua数字。
        ui.fight.InputManager:OperateFromUiPointer(Haru2BreakPursuitStartSkill, Down, false)
    end)
    if not ok then
        Error("7100529 UI 按下提交失败，角色=" .. tostring(self._uuid) .. "，原因=" .. tostring(err))
        self:ReleaseFlashUiInput("Down提交失败，回收可能存在的按下状态")
    end
end

function XBuffScript7100529:OnFlashUiUp()
    local ui = self._flashUi
    if not ui or not ui.pressed then
        return
    end
    ui.upPending = true
    if self:Now() - ui.downAt >= UI_INPUT_SAMPLE_SECONDS then
        self:ReleaseFlashUiInput("一闪按钮松开或移出")
    end
end

---@param reason string
function XBuffScript7100529:ReleaseFlashUiInput(reason)
    local ui = self._flashUi
    if not ui or not ui.pressed then
        return
    end
    ui.pressed, ui.upPending = false, false
    local ok, err = pcall(function()
        ui.fight.InputManager:OperateFromUiPointer(Haru2BreakPursuitStartSkill, Up, false)
    end)
    if not ok then
        Error("7100529 UI 抬起提交失败，角色=" .. tostring(self._uuid) .. "，原因=" .. tostring(err))
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "一闪按钮抬起，按键=105，提交正式UI指针Up，结果=" .. tostring(ok) .. "，原因=" .. tostring(reason) .. "，异常=" .. tostring(err))
    end
end

---@param reason string
function XBuffScript7100529:ReleaseFlashUi(reason)
    local ui = self._flashUi
    if not ui then
        return
    end
    self:ReleaseFlashUiInput(reason)
    self._flashUi = false
    -- 离开关卡时Unity对象可能已销毁；每项独立回收，不能因一项失败阻断控制器注销。
    local function Cleanup(name, callback)
        local ok, err = pcall(callback)
        if not ok then
            Error("7100529 UI 回收失败，角色=" .. tostring(self._uuid) .. "，步骤=" .. name .. "，原因=" .. tostring(err))
        end
    end
    if ui.renderRegistered then
        Cleanup("渲染订阅", function()
            preWillRenderCanvases("-", ui.render)
        end)
    end
    Cleanup("按钮监听", function()
        if not UObjIsNil(ui.button) then
            ui.button:RemoveAllListeners()
        end
    end)
    Cleanup("原处决粒子绘制", function()
        SetNativeUiEffectsHidden(ui, false)
    end)
    if ui.hiddenOriginal then
        Cleanup("原按钮权限", function()
            if UObjIsNil(ui.originalGroup) then
                return
            end
            ui.originalGroup.alpha, ui.originalGroup.interactable = ui.originalAlpha, ui.originalInteractable
            ui.originalGroup.blocksRaycasts = ui.originalBlocksRaycasts
        end)
    end
    Cleanup("美术副本", function()
        if UObjIsNil(ui.root) then
            return
        end
        ui.root:SetActive(false)
        Destroy(ui.root)
    end)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "回收临时一闪UI及配对输入，恢复原处决UI权限，原因=" .. tostring(reason))
    end
end

-- 角色自动投技在AbortAction之前读取此门禁；普通已起手的投技链仍可正常完成。
---@return boolean
function XBuffScript7100529:IsNativeExecutionBlocked()
    local state = self:GetFlashUiState()
    return state == UI_INITIAL or state == UI_CHAIN or state == UI_BUSY
end

---@param uuid number
---@return boolean
function XBuffScript7100529:IsLiveEnemy(uuid)
    if not uuid or uuid == 0 or uuid == self._uuid or not self._proxy:CheckNpc(uuid) or self._proxy:IsNpcDead(uuid) or self._proxy:GetNpcAttribValueOptimise(uuid, 0) <= 0 then
        return false
    end
    local owner, target = self._proxy.Level:GetActor(self._uuid), self._proxy.Level:GetActor(uuid)
    if not CheckTargetType(owner, target, Enemy) then
        return false
    end
    local template = self._proxy:GetNpcTemplate(uuid)
    return template ~= nil and (template.Kind == NormalMonster or template.Kind == EliteMonster or template.Kind == BossMonster)
end

---@return number|nil
function XBuffScript7100529:SelectFlashTarget()
    local selectedUuid = 0
    local selectedDistance = 0
    local selectedGauge = 0
    local selectedBroken = false
    -- GetNpcList返回本次独立列表；保持属性查询顺序，用同一优先规则直接选出首项。
    for _, uuid in ipairs(self._proxy:GetNpcList()) do
        if self:IsLiveEnemy(uuid) then
            local distance = self._proxy:GetNpcDistance(self._uuid, uuid, true)
            if distance <= SEARCH_DISTANCE then
                local gauge = self._proxy:GetNpcBreakGauge(uuid)
                local broken = self._proxy:GetNpcInBrokenState(uuid)
                local isBetter = selectedUuid == 0
                if not isBetter then
                    if broken ~= selectedBroken then
                        isBetter = broken
                    elseif gauge ~= selectedGauge then
                        isBetter = gauge < selectedGauge
                    elseif distance ~= selectedDistance then
                        isBetter = distance < selectedDistance
                    else
                        isBetter = uuid < selectedUuid
                    end
                end
                if isBetter then
                    selectedUuid = uuid
                    selectedDistance = distance
                    selectedGauge = gauge
                    selectedBroken = broken
                end
            end
        end
    end
    if selectedUuid ~= 0 then
        return selectedUuid
    end
end

-- 纯检查：正式Skill预检查、执行前校验共用；不在这里授资格、消费或启动动作。
---@param skillId number
---@return boolean, number|nil, string|nil
function XBuffScript7100529:CheckSkillReady(skillId)
    local config = FLASH_SKILLS[skillId]
    local reason = ""
    if not config then
        reason = "不是正式一闪技能"
    elseif not self:IsEnabled() then
        reason = "缺主Buff、非手操或与旧524共挂"
    elseif self._pendingGrant then
        reason = "斩杀后等待尚未完成"
    elseif self._prepared then
        reason = "已有待确认的技能释放"
    elseif self._activeFlash and not self._activeFlash.succeeded then
        reason = "上一轮一闪尚未确认结果"
    elseif not self._proxy:CheckBuffByKind(self._uuid, config.buffId) then
        reason = "缺少阶段资格" .. config.buffId
    elseif config.stage == "initial" and self._proxy:CheckBuffByKind(self._uuid, CHAIN_BUFF) then
        reason = "连闪资格存在，首次阶段不得抢占"
    end
    local targetId = reason == "" and self:SelectFlashTarget() or nil
    if reason == "" and not targetId then
        reason = "10米内没有有效敌人"
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        local logKey = "技能" .. tostring(skillId)
        local logReason = reason ~= "" and reason or nil
        self._waitReasons = self._waitReasons or {}
        if self._waitReasons[logKey] ~= logReason then
            self._waitReasons[logKey] = logReason
            if logReason then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
            end
        end
    end
    return reason == "", targetId, reason ~= "" and reason or nil
end

---@param skillId number
---@param targetId number
---@return boolean
function XBuffScript7100529:PrepareSkill(skillId, targetId)
    local ready, selected, reason = self:CheckSkillReady(skillId)
    if not ready or targetId ~= selected then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "正式释放准备失败，技能=" .. tostring(skillId) .. "，目标=" .. tostring(targetId) .. "，原因=" .. tostring(reason or "索敌结果变化"))
        end
        return false
    end
    local config = FLASH_SKILLS[skillId]
    self._flowSerial = self._flowSerial + 1
    self._prepared = { skillId = skillId, actionId = config.actionId, originStage = config.stage, buffId = config.buffId, targetUUID = targetId, target = self._proxy.Level:GetActor(targetId), flowSerial = self._flowSerial, preparedAt = self:Now() }
    self:RefreshFlashUiState("正式一闪请求已冻结")
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "冻结正式技能请求，技能="
                .. skillId
                .. "，动作="
                .. config.actionId
                .. "，阶段="
                .. config.stage
                .. "，目标="
                .. targetId
                .. "，资格="
                .. config.buffId
                .. "，流程="
                .. self._flowSerial)
    end
    return true
end

---@param skillId number
---@param reason string
function XBuffScript7100529:CancelPreparedSkill(skillId, reason)
    if not self._prepared or self._prepared.skillId ~= skillId then
        return
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "取消正式技能准备，技能=" .. skillId .. "，目标=" .. self._prepared.targetUUID .. "，资格保留=" .. self._prepared.buffId .. "，原因=" .. tostring(reason))
    end
    self._prepared = false
    self:RefreshFlashUiState("取消准备，保留阶段资格")
end

---@param actionId number
---@param castId number
---@return table|nil
function XBuffScript7100529:GetRun(actionId, castId)
    if not actionId or actionId <= 0 or not castId or castId <= 0 then
        return nil
    end
    return self._runs[RunKey(actionId, castId)]
end

-- 公共处决退出，不手动清投技锁血、不切空技能组；正式动作打断权限仍由引擎判断。
---@param reason string
function XBuffScript7100529:ExitExecutionFlow(reason)
    local state = self._proxy:Haru2GetPBAtkState()
    if state == None or state == End then
        return
    end
    local result = self._proxy:Haru2SetPBAtkStateOptimise(End)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "公共处决退出，原因=" .. reason .. "，旧状态=" .. tostring(state) .. "，结果=" .. tostring(result))
    end
end

-- 正式命中包含批次，不能用Magic同号或动作当前目标猜测命中。
---@param args table
function XBuffScript7100529:HandleDamage(args)
    if not args then
        return
    end
    local candidate = self._deathCandidates[args.TargetId]
    if candidate and (args.LauncherId ~= self._uuid or args.MagicId ~= candidate.magicId or args.SkillActionId ~= candidate.sourceActionId or args.SkillActionCastId ~= candidate.sourceCastId) then
        self._deathCandidates[args.TargetId] = nil
    end
    if args.LauncherId ~= self._uuid or not self:IsEnabled() then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run or not run.isFlash or run.cancelled or run.exited or run.flowSerial ~= self._flowSerial or args.MagicId ~= FLASH_DAMAGE or args.TargetId ~= run.targetUUID then
        return
    end
    local hit = run.latestHit
    if not hit or hit.confirmed then
        return
    end
    hit.confirmed, run.hitConfirmed = true, true
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "正式子弹真实命中，技能="
                .. tostring(run.skillId)
                .. "，动作="
                .. run.actionId
                .. "，批次="
                .. run.castId
                .. "，目标="
                .. args.TargetId
                .. "，伤害Magic="
                .. args.MagicId
                .. "，命中前破韧="
                .. tostring(hit.beforeBroken))
    end
    if hit.beforeBroken then
        run.readyToExecute = true
        -- 正式DamageV3会在NpcDamage之后立刻处理生命死亡。
        -- 已破韧目标若被这一击正常数值打死，本身已满足斩杀条件，只确认死亡，不再重复NpcDie。
        -- 未破韧目标的普通生命击杀仍不续链；不能把死亡后才到达的削韧事件倒算成斩杀。
        if self._proxy:GetNpcAttribValueOptimise(args.TargetId, 0) <= 0 then
            run.executionRequested, run.executionRequestedAt, run.naturalExecution = true, self:Now(), true
            self._deathCandidates[args.TargetId] = { run = run, magicId = FLASH_DAMAGE, executeType = "一闪斩杀", sourceActionId = run.actionId, sourceCastId = run.castId, time = self:Now() }
            -- 其他回调可能让真实死亡先于完整Damage到达；仅在完整命中补齐后确认，不凭Before提前授奖。
            local death = self._deaths[args.TargetId]
            if death and death.killerUUID == self._uuid and death.magicId == FLASH_DAMAGE then
                self:ConfirmExecution(args.TargetId, run, "一闪斩杀")
            end
        end
    end
    -- DamageV3先结算血量再削韧；不在本回调提前秒杀，Update时核对完整结果。
end

-- NpcBreak含动作及释放批次，比仅带Magic的NpcBrokenAfter更可靠。
---@param args table
function XBuffScript7100529:HandleBreak(args)
    if not args or args.LauncherId ~= self._uuid or not self:IsEnabled() then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run or not run.isFlash or run.cancelled or run.exited or run.flowSerial ~= self._flowSerial or args.MagicId ~= FLASH_DAMAGE or args.TargetId ~= run.targetUUID then
        return
    end
    local hit = run.latestHit
    if not hit then
        return
    end
    local gauge = self._proxy:GetNpcBreakGauge(args.TargetId)
    hit.breakConfirmed = true
    if gauge <= 0 then
        hit.brokeTarget = true
        run.readyToExecute = true
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "正式削韧结果，动作="
                .. run.actionId
                .. "，批次="
                .. run.castId
                .. "，目标="
                .. args.TargetId
                .. "，弱点剩余="
                .. tostring(gauge)
                .. "，本击弱点归零="
                .. tostring(hit.brokeTarget == true))
    end
end

-- 只作废本轮记录，不打断当前动作、不回收下一轮资格或其他系统状态。
---@param run table
---@param reason string
function XBuffScript7100529:CancelFlashRun(run, reason)
    if not run then
        return
    end
    local wasCancelled = run.cancelled
    run.cancelled = true
    if self._activeFlash == run then
        self._activeFlash = false
    end
    if self._currentRun == run then
        self._currentRun = false
    end
    local candidate = self._deathCandidates[run.targetUUID]
    if candidate and candidate.run == run then
        self._deathCandidates[run.targetUUID] = nil
    end
    if self._pendingGrant and self._pendingGrant.run == run then
        self._pendingGrant = false
    end
    self:RefreshFlashUiState("本轮一闪作废或结束")
    if wasCancelled then
        return
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "结束无效一闪批次，技能="
                .. tostring(run.skillId)
                .. "，动作="
                .. run.actionId
                .. "，批次="
                .. run.castId
                .. "，目标="
                .. tostring(run.targetUUID)
                .. "，原因="
                .. reason)
    end
end

-- 超时同时在更新和死亡确认入口检查，不能靠“先跑到下一次更新”才能阻止迟到事件。
---@param run table
---@return boolean
function XBuffScript7100529:CheckFlashTimeout(run)
    if not run or not run.isFlash or run.succeeded or run.cancelled then
        return false
    end
    if (run.executionRequested or run.readyToExecute) and self:Now() - (run.executionRequestedAt or run.createdAt) >= EXECUTION_TIMEOUT then
        self:CancelFlashRun(run, "斩杀或锁血等待达到" .. EXECUTION_TIMEOUT .. "秒，不再斩杀或授予连闪")
        return true
    end
    return false
end

-- 退出事件之外，再核对真实当前动作及其批次；这不是推测整套技能结束。
---@param run table
function XBuffScript7100529:CheckFlashAction(run)
    if not run or run.succeeded or run.cancelled then
        return
    end
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction and actionId == run.actionId and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == run.castId then
        return
    end
    if run.executionRequested and (run.exited or not hasAction) then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "动作死亡等待" .. RunKey(run.actionId, run.castId)
            local logReason = "动作已退出，保留已提交的真实死亡确认等待"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return
    end
    self:CancelFlashRun(run, hasAction and "当前动作或释放批次已替换，旧命中不再结算" or "当前动作已消失，回收未完成的一闪记录")
end

function XBuffScript7100529:ProcessFlashExecution()
    local run = self._activeFlash
    if not run or run.succeeded or run.cancelled or run.executionRequested or not run.readyToExecute then
        return
    end
    if self:CheckFlashTimeout(run) then
        return
    end
    self:CheckFlashAction(run)
    if run.cancelled then
        return
    end
    local targetId = run.targetUUID
    if not self:IsEnabled() or run.flowSerial ~= self._flowSerial or not run.consumed or not (run.hitConfirmed or (run.latestHit and run.latestHit.breakConfirmed)) or run.target ~= self._proxy.Level:GetActor(targetId) then
        return
    end
    if not self:IsLiveEnemy(targetId) then
        return
    end -- 普通生命击杀不冒充一闪斩杀。
    if not self._proxy:GetNpcInBrokenState(targetId) then
        return
    end
    if self._proxy:CheckNpcFlagOptimise(targetId, LockLife) then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "斩杀" .. RunKey(run.actionId, run.castId)
            local logReason = "目标仍被正式锁血保护，等待解除"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return
    end
    if run.aborted or run.cancelled then
        return
    end
    run.executionRequested, run.executionRequestedAt = true, self:Now()
    self._deathCandidates[targetId] = { run = run, magicId = FLASH_DAMAGE, executeType = "一闪斩杀", sourceActionId = run.actionId, sourceCastId = run.castId, time = self:Now() }
    self._executingRun = run
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "请求单目标一闪斩杀，技能=" .. tostring(run.skillId) .. "，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，目标=" .. targetId .. "，死亡Magic=" .. FLASH_DAMAGE)
    end
    local ok, reason = pcall(self._proxy.NpcDie, self._proxy, targetId, FLASH_DAMAGE, self._uuid)
    self._executingRun = false
    if not ok then
        self:CancelFlashRun(run, "单目标斩杀调用失败：" .. tostring(reason))
    end
end

---@param targetId number
---@param run table
---@param executeType string
function XBuffScript7100529:ConfirmExecution(targetId, run, executeType)
    local death = self._deaths[targetId]
    if not run or not death or death.killerUUID ~= self._uuid or self._executed[targetId] or not self:IsEnabled() or run.invalidFlash or run.cancelled then
        return
    end
    if self:CheckFlashTimeout(run) then
        return
    end
    if run.isFlash and (not run.consumed or not run.executionRequested or targetId ~= run.targetUUID) then
        return
    end
    self._executed[targetId] = true -- 必须先去重，再发送成功通知，防止同步桥回流。
    local firstSuccess = not run.succeeded
    if firstSuccess then
        run.succeeded, run.successAt = true, death.time
        if run.flowSerial == self._flowSerial and not run.grantScheduled then
            local sourceId = (run.skillId or 0) > 0 and run.skillId or run.actionId
            local delay = OPEN_DELAY_BY_SKILL[sourceId] or DEFAULT_OPEN_DELAY
            -- 使用者可在顶部按来源技能调时机；无效/零等待回退1秒。
            if type(delay) ~= "number" or delay <= 0 then
                delay = DEFAULT_OPEN_DELAY
            end
            run.grantScheduled = true
            self._pendingGrant = { run = run, buffId = run.isFlash and CHAIN_BUFF or INITIAL_BUFF, readyAt = death.time + delay, flowSerial = self._flowSerial }
            self:RefreshFlashUiState("真实斩杀成功，等待下一资格开放")
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色="
                        .. tostring(self._uuid)
                        .. "，"
                        .. "真实斩杀确认并安排机会，类型="
                        .. tostring(executeType)
                        .. "，目标="
                        .. targetId
                        .. "，来源技能="
                        .. tostring(run.skillId)
                        .. "，动作="
                        .. run.actionId
                        .. "，批次="
                        .. run.castId
                        .. "，来源阶段="
                        .. run.originStage
                        .. "，等待="
                        .. delay
                        .. "秒，资格="
                        .. self._pendingGrant.buffId)
            end
        end
    end
    self._proxy:DispatchLuaEvent(NpcAllScript, SUCCESS_LUA_EVENT, {
        LauncherUUID = self._uuid,
        TargetUUID = targetId,
        SkillActionId = run.actionId,
        SkillActionCastId = run.castId,
        SkillId = run.skillId,
        SkillCastId = run.skillCastId,
        OriginStage = run.originStage,
        DeathMagicId = death.magicId,
        ExecuteType = executeType,
        DeathConfirmed = true,
        FromBuff7100529 = true,
    })
end

-- 公共世界事件和Lua桥是两条通道；通知不能替代合法破韧证据及真实死亡确认。
---@param args table
function XBuffScript7100529:OnExecuteEnemySuccess(args)
    if not args or args.LauncherUUID ~= self._uuid or not self:IsEnabled() or args.FromBuff7100529 then
        return
    end
    local targetId = args.TargetUUID
    if not targetId or self._executed[targetId] or not args.DeathMagicId then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run or run.invalidFlash or run.cancelled then
        return
    end
    local candidate = self._deathCandidates[targetId]
    if not candidate or candidate.run ~= run or candidate.magicId ~= args.DeathMagicId then
        return
    end
    self._externalSuccesses[targetId] = { run = run, magicId = args.DeathMagicId, executeType = args.ExecuteType or candidate.executeType, time = self:Now() }
    local death = self._deaths[targetId]
    if death and death.magicId == args.DeathMagicId then
        self:ConfirmExecution(targetId, run, candidate.executeType)
    end
end

-- 【临时动作收尾，正式转场接好后可移除】只处理已成功的同一技能/动作/批次。
-- AbortAction走引擎退出事件及正式帧事件回收，不手动改无敌、锁血、位置或输出轨。
---@param pending table
---@return boolean
function XBuffScript7100529:FinishSuccessfulFlash(pending)
    local run = pending.run
    if not FINISH_FLASH_BEFORE_GRANT or not run.isFlash or run.exited then
        return true
    end
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if not hasAction or actionId ~= run.actionId or self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) ~= run.castId then
        return true
    end
    local active, skillId, skillCastId, lifecycleAction, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not active or skillId ~= run.skillId or skillCastId ~= run.skillCastId or lifecycleAction ~= run.actionId or actionCastId ~= run.castId then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "连闪收尾"
            local logReason = "当前所属技能或批次已变化，不中断其他动作，等待正式退出"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return false
    end
    if pending ~= self._pendingGrant or pending.flowSerial ~= self._flowSerial or not self:IsEnabled() or not run.succeeded or run.cancelled then
        return false
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        local logKey = "连闪收尾"
        local logReason = "成功一闪等待已到点，调用公共Abort收尾，技能=" .. run.skillId .. "，动作=" .. run.actionId .. "，技能批次=" .. run.skillCastId .. "，动作批次=" .. run.castId .. "，目标=" .. run.targetUUID
        self._waitReasons = self._waitReasons or {}
        if self._waitReasons[logKey] ~= logReason then
            self._waitReasons[logKey] = logReason
            if logReason then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
            end
        end
    end
    self._proxy:AbortAction(self._uuid, true)
    hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction and actionId == run.actionId and self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) == run.castId then
        if IsDebug and ENABLE_DEBUG_LOG then
            local logKey = "连闪收尾"
            local logReason = "公共Abort尚未退出旧动作，暂不开始528的1秒计时"
            self._waitReasons = self._waitReasons or {}
            if self._waitReasons[logKey] ~= logReason then
                self._waitReasons[logKey] = logReason
                if logReason then
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，等待或拒绝，项目=" .. logKey .. "，原因=" .. logReason)
                end
            end
        end
        return false
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "成功一闪已按公共流程收尾，技能="
                .. run.skillId
                .. "，动作="
                .. run.actionId
                .. "，批次="
                .. run.castId
                .. "，后续资格="
                .. pending.buffId
                .. "从实际开放开始计时")
    end
    return true
end

function XBuffScript7100529:ProcessGrants()
    local pending = self._pendingGrant
    if not pending or not self:IsEnabled() then
        return
    end
    local run = pending.run
    if pending.flowSerial ~= self._flowSerial or run.cancelled or not run.succeeded then
        self._pendingGrant = false
        self:RefreshFlashUiState("后续资格等待已失效")
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "取消失效的资格等待，动作=" .. run.actionId .. "，批次=" .. run.castId)
        end
        return
    end
    if self:Now() < pending.readyAt then
        return
    end
    local level = self:GetEffectLevel()
    if not level then
        self._pendingGrant = false
        self:RefreshFlashUiState("等级无效，取消资格授予并恢复普通入口")
        return
    end
    if not self:FinishSuccessfulFlash(pending) then
        return
    end
    -- 公共Abort会同步触发其他脚本；不能给已移除主词缀或已取消的来源续资格。
    if pending ~= self._pendingGrant or not self:IsEnabled() or pending.flowSerial ~= self._flowSerial or run.cancelled then
        return
    end
    -- 清除等待到资格实际添加之间保持独占，避免同步事件看到空闲而回到普通处决。
    local transition = {}
    self._grantTransition = transition
    self:RefreshFlashUiState("资格授予事务开始")
    self._pendingGrant, run.granted = false, true
    self._proxy:RemoveBuff(self._uuid, INITIAL_BUFF)
    self._proxy:RemoveBuff(self._uuid, CHAIN_BUFF)
    -- 移除资格会同步派发其他脚本回调；授予前再检查主词缀及来源，避免回调已取消流程仍补发。
    if not self:IsEnabled() or pending.flowSerial ~= self._flowSerial or run.cancelled then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "资格授予取消，资格=" .. pending.buffId .. "，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，原因=资格移除回调后主Buff或来源批次已失效")
        end
        if self._grantTransition == transition then
            self._grantTransition = false
        end
        self:RefreshFlashUiState("资格授予已取消")
        return
    end
    -- 资格添加保留保护调用，异常后仍清理本次授予独占并刷新入口状态。
    local granted, grantError = pcall(self._proxy.ApplyMagic, self._proxy, self._uuid, self._uuid, pending.buffId, level, 0, 0)
    if self._grantTransition == transition then
        self._grantTransition = false
    end
    self:RefreshFlashUiState("资格实际添加完成，开放对应一闪")
    if not granted then
        Error("7100529：角色=" .. tostring(self._uuid) .. "，资格添加失败，Buff=" .. pending.buffId .. "，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，原因=" .. tostring(grantError) .. "，已回收本次授予独占")
        return
    end

    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "一闪机会开放，获得Buff="
                .. pending.buffId
                .. "，来源阶段="
                .. run.originStage
                .. "，主Buff等级="
                .. level
                .. "，来源技能="
                .. tostring(run.skillId)
                .. "，动作="
                .. run.actionId
                .. "，批次="
                .. run.castId
                .. "，当前时刻="
                .. self:Now()
                .. "，表内资格生效="
                .. tostring(self._proxy:CheckBuffByKind(self._uuid, pending.buffId)))
    end
end

---@param reason string
function XBuffScript7100529:ResetFlow(reason)
    self:ReleaseFlashUiInput(reason)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "清理正式一闪流程，原因=" .. reason .. "，流程=" .. tostring(self._flowSerial))
    end
    self._flowSerial = self._flowSerial + 1
    self._prepared, self._pendingGrant, self._activeFlash, self._currentRun, self._normalStart = false, false, false, false, false
    self._normalExecutionRun, self._grantTransition = false, false
    self._runs = self._runs or {}
    for key in pairs(self._runs) do
        self._runs[key] = nil
    end
    self._deathCandidates = self._deathCandidates or {}
    for key in pairs(self._deathCandidates) do
        self._deathCandidates[key] = nil
    end
    self._externalSuccesses = self._externalSuccesses or {}
    for key in pairs(self._externalSuccesses) do
        self._externalSuccesses[key] = nil
    end
    if _registry.Get(self._uuid) == self and self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, INITIAL_BUFF)
        self._proxy:RemoveBuff(self._uuid, CHAIN_BUFF)
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "回收本流程资格Buff=" .. INITIAL_BUFF .. "/" .. CHAIN_BUFF)
        end
    end
    self:RefreshFlashUiState(reason)
end

-- 【文件合并】登记表与正式技能基类共用本模块缓存；不把Skill实例变成Buff实例。
-- 两个编号入口仍由Skill加载器注册；此独立作用域保留技能自己的Base、事件和状态。
XBuffScript7100529.FlashRegistry = _registry

XBuffScript7100529.FlashNativeExecutionBridge = _nativeExecutionBridge
do
    --------------------------------------------------------------------require文件--------------------------------------------------------------------

    local Base = require("Skill/Common/XSkillBase")

    --------------------------------------------------------------------注册实例--------------------------------------------------------------------

    -- 共用实现不占用正式脚本注册编号，只有两个入口脚本进行 RegSkillScript。
    ---@class XCommanderFlash529Skill
    ---@field _configValid boolean
    ---@field _flashSkillId number
    ---@field _flashActionId number
    ---@field _stageBuffId number
    ---@field _lastWaitReason string
    ---@field _lastWaitTime number
    ---@field _readyController XBuffScript7100529|false
    ---@field _readyTargetUUID number|false
    ---@field _preparedRequest table|false
    ---@field _execRunning boolean
    local XCommanderFlash529Skill = XClass(Base, "XCommanderFlash529Skill")

    --------------------------------------------------------------------常量定义--------------------------------------------------------------------

    local MAIN_BUFF = 7100529
    local DEBUG_INTERVAL = 1
    local EVENTS = {
        NpcCastActionAfter,
        NpcExitAction,
        NpcAddBuff,
        NpcRemoveBuff,
    }

    --------------------------------------------------------------------事件回调--------------------------------------------------------------------

    ---@param actionId number
    ---@param launcherId number
    ---@param targetId number
    ---@param targetSceneObjId number
    ---@param isAbort boolean
    function XCommanderFlash529Skill:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
        if launcherId ~= self._uuid or actionId ~= self._flashActionId then
            return
        end
        local request = self._preparedRequest
        local _, skillId, skillCastId, _, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(targetId or 0)
                    .. "，搜索目标="
                    .. tostring((request and request.searchTargetId) or 0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(self._stageBuffId)
                    .. "，"
                    .. "收到动作开始ActionAfter，所属技能="
                    .. tostring(skillId)
                    .. "，技能批次="
                    .. tostring(skillCastId)
                    .. "，动作批次="
                    .. tostring(castId)
                    .. "，事件打断标记="
                    .. tostring(isAbort)
                    .. "，阶段消费由主Buff执行")
        end
    end

    ---@param actionId number
    ---@param launcherId number
    ---@param targetId number
    ---@param targetSceneObjId number
    ---@param isAbort boolean
    function XCommanderFlash529Skill:OnNpcExitActionEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
        if launcherId ~= self._uuid or actionId ~= self._flashActionId then
            return
        end
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(targetId or 0)
                    .. "，搜索目标="
                    .. tostring(0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(self._stageBuffId)
                    .. "，"
                    .. (isAbort and "动作中断退出，原因=引擎退出事件IsAbort" or "动作正常结束退出"))
        end
    end

    ---@param casterUUID number
    ---@param npcUUID number
    ---@param buffId number
    ---@param buffKinds table
    ---@param buffUUID number
    function XCommanderFlash529Skill:OnNpcAddBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
        if npcUUID ~= self._uuid or (buffId ~= MAIN_BUFF and buffId ~= self._stageBuffId) then
            return
        end
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(0)
                    .. "，搜索目标="
                    .. tostring(0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(buffId or self._stageBuffId)
                    .. "，"
                    .. "收到Buff获得事件，施加者="
                    .. tostring(casterUUID)
                    .. "，Buff实例="
                    .. tostring(buffUUID))
        end
    end

    ---@param casterUUID number
    ---@param npcUUID number
    ---@param buffId number
    ---@param buffKinds table
    ---@param buffUUID number
    function XCommanderFlash529Skill:OnNpcRemoveBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
        if npcUUID ~= self._uuid or (buffId ~= MAIN_BUFF and buffId ~= self._stageBuffId) then
            return
        end
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(0)
                    .. "，搜索目标="
                    .. tostring(0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(buffId or self._stageBuffId)
                    .. "，"
                    .. "收到Buff移除事件，消费/到期/撤销原因由主Buff判定，施加者="
                    .. tostring(casterUUID)
                    .. "，Buff实例="
                    .. tostring(buffUUID))
        end
    end

    --------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

    function XCommanderFlash529Skill:Init()
        Base.Init(self)
        self._flashSkillId, self._flashActionId, self._stageBuffId = self:GetFlashConfig()
        self._configValid = self.SkillId == self._flashSkillId and #self.Template.ActionList1 == 1 and self.Template.ActionList1[1] == self._flashActionId and #self.Template.ActionList2 == 0 and #self.Template.ActionList3 == 0
        self._readyController, self._readyTargetUUID = false, false
        self._preparedRequest, self._execRunning = false, false
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(0)
                    .. "，搜索目标="
                    .. tostring(0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(self._stageBuffId)
                    .. "，"
                    .. "初始化正式技能，单动作配置有效="
                    .. tostring(self._configValid))
        end
    end

    function XCommanderFlash529Skill:Terminate()
        local request = self._preparedRequest
        if request then
            self:CancelRequest(request.controller, "Skill脚本终止", request.targetUUID, request.searchTargetId)
        end
        self._readyController, self._readyTargetUUID = false, false
        for _, eventId in ipairs(EVENTS) do
            self._proxy:UnregisterEvent(eventId)
        end
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(0)
                    .. "，搜索目标="
                    .. tostring(0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(self._stageBuffId)
                    .. "，"
                    .. "正式Skill脚本终止，解除本脚本事件监听")
        end
        Base.Terminate(self)
    end

    --------------------------------------------------------------------ILuaFightSkillScript--------------------------------------------------------------------

    ---@return boolean
    function XCommanderFlash529Skill:IsReady()
        self._readyController, self._readyTargetUUID = false, false
        local ready, controller, targetUUID, searchTargetId, reason = self:CheckFlashReady()
        if ready and not self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId) then
            ready, reason = false, "正式Skill输出轨打断检查未通过"
        end
        -- 使用真实基类检查输入、动作条件、动作打断关系和死亡/受击/禁放/空中状态。
        if ready and not self:CheckCastCondition(self._flashActionId, 0, searchTargetId) then
            ready, reason = false, "基类动作条件、动作打断或角色状态检查未通过"
        end
        if IsDebug then
            local logReason = reason or "预检查通过"
            local logTime = self._proxy:GetFightTime()
            if self._lastWaitReason ~= logReason or not self._lastWaitTime or logTime < self._lastWaitTime or logTime - self._lastWaitTime >= DEBUG_INTERVAL then
                self._lastWaitReason, self._lastWaitTime = logReason, logTime
                Debug("[正式一闪529技能] 角色="
                        .. tostring(self._uuid)
                        .. "，目标="
                        .. tostring(targetUUID or 0)
                        .. "，搜索目标="
                        .. tostring(searchTargetId or 0)
                        .. "，技能="
                        .. tostring(self.SkillId)
                        .. "，动作="
                        .. tostring(self._flashActionId)
                        .. "，主Buff="
                        .. MAIN_BUFF
                        .. "，阶段Buff="
                        .. tostring(self._stageBuffId)
                        .. "，资格/释放检查="
                        .. tostring(logReason))
            end
        end
        if not ready then
            return false
        end
        self._readyController, self._readyTargetUUID = controller, targetUUID
        return true
    end

    ---@return boolean
    function XCommanderFlash529Skill:Exec()
        if self._execRunning then
            if IsDebug then
                local logReason = "拒绝同一Skill执行重入"
                local logTime = self._proxy:GetFightTime()
                if self._lastWaitReason ~= logReason or not self._lastWaitTime or logTime < self._lastWaitTime or logTime - self._lastWaitTime >= DEBUG_INTERVAL then
                    self._lastWaitReason, self._lastWaitTime = logReason, logTime
                    Debug("[正式一闪529技能] 角色="
                            .. tostring(self._uuid)
                            .. "，目标="
                            .. tostring(0)
                            .. "，搜索目标="
                            .. tostring(0)
                            .. "，技能="
                            .. tostring(self.SkillId)
                            .. "，动作="
                            .. tostring(self._flashActionId)
                            .. "，主Buff="
                            .. MAIN_BUFF
                            .. "，阶段Buff="
                            .. tostring(self._stageBuffId)
                            .. "，资格/释放检查="
                            .. tostring(logReason))
                end
            end
            return false
        end
        -- AOutput.Exec 已先插入本次输出片段；不能再调用 IsReady 或技能输出轨 CanAbort。
        self._execRunning = true
        local callOk, result = pcall(self.CastStartAction, self)
        self._execRunning = false
        self._readyController, self._readyTargetUUID = false, false
        if not callOk then
            local request = self._preparedRequest
            return self:CancelRequest(request and request.controller, "正式Skill启动异常：" .. tostring(result), request and request.targetUUID, request and request.searchTargetId)
        end
        return result
    end

    function XCommanderFlash529Skill:OnInputDisable()
        self._readyController, self._readyTargetUUID = false, false
        Base.OnInputDisable(self)
        if IsDebug then
            local logReason = "正式输入禁用，清除预检缓存"
            local logTime = self._proxy:GetFightTime()
            if self._lastWaitReason ~= logReason or not self._lastWaitTime or logTime < self._lastWaitTime or logTime - self._lastWaitTime >= DEBUG_INTERVAL then
                self._lastWaitReason, self._lastWaitTime = logReason, logTime
                Debug("[正式一闪529技能] 角色="
                        .. tostring(self._uuid)
                        .. "，目标="
                        .. tostring(0)
                        .. "，搜索目标="
                        .. tostring(0)
                        .. "，技能="
                        .. tostring(self.SkillId)
                        .. "，动作="
                        .. tostring(self._flashActionId)
                        .. "，主Buff="
                        .. MAIN_BUFF
                        .. "，阶段Buff="
                        .. tostring(self._stageBuffId)
                        .. "，资格/释放检查="
                        .. tostring(logReason))
            end
        end
    end

    --------------------------------------------------------------------自定义函数--------------------------------------------------------------------

    function XCommanderFlash529Skill:InitEventCallBackRegister()
        Base.InitEventCallBackRegister(self)
        for _, eventId in ipairs(EVENTS) do
            self._proxy:RegisterEvent(eventId)
        end
    end

    -- 主 Buff 的 targetId 实为 NPC UUID；基类条件与正式指定目标输出需要搜索部位 UID。
    -- 只读已登记部位，保留同一敌人的锁定部位；不用部位0拼号，也不重新索敌或改锁定。
    ---@param targetUUID number
    ---@return number|nil
    function XCommanderFlash529Skill:GetSelectedSearchTarget(targetUUID)
        local level = self._proxy.Level
        local manager = level and level.Fight and level.Fight.SearchTargetManager
        local targets = manager and manager.BeSearchTargetList
        if not targets then
            return nil
        end
        local lockId, lockNpcUUID = self._proxy:GetLockTarget()
        local selectedId = 0
        for i = 0, targets.Count - 1 do
            local target = targets[i]
            if target.BelongingUUID == targetUUID and target.TargetType == NpcPart and target.IsValid and target.UID ~= 0 then
                if lockNpcUUID == targetUUID and target.UID == lockId then
                    return target.UID
                end
                if selectedId == 0 or target.UID < selectedId then
                    selectedId = target.UID
                end
            end
        end
        return selectedId ~= 0 and selectedId or nil
    end

    -- 预检查和执行前共用的纯资格检查；PrepareSkill 后不再调用，避免拒绝自己的冻结请求。
    ---@return boolean, XBuffScript7100529|nil, number|nil, number|nil, string|nil
    function XCommanderFlash529Skill:CheckFlashReady()
        if not self._configValid then
            return false, nil, nil, nil, "Skill与单动作配置不匹配"
        end
        if not self.InputActive or not self:CanRunPlayerInput() then
            return false, nil, nil, nil, "输入禁用或角色不具备手操状态"
        end
        local controller = _registry.Get(self._uuid)
        if not controller then
            return false, nil, nil, nil, "主Buff控制器未登记，主Buff存在=" .. tostring(self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF)) .. "，登记表=" .. tostring(_registry) .. "；关卡重启后需重新施加主Buff"
        end
        local ready, targetUUID, reason = controller:CheckSkillReady(self.SkillId)
        if not ready then
            return false, controller, targetUUID, nil, reason or "主Buff资格检查未通过"
        end
        if not targetUUID or targetUUID == 0 then
            return false, controller, targetUUID, nil, "主Buff未提供有效目标UUID"
        end
        local searchTargetId = self:GetSelectedSearchTarget(targetUUID)
        if not searchTargetId then
            return false, controller, targetUUID, nil, "选定敌人没有已登记的有效搜索部位"
        end
        return true, controller, targetUUID, searchTargetId
    end

    ---@param controller table
    ---@param reason string
    ---@param targetUUID number
    ---@param searchTargetId number
    ---@return boolean
    function XCommanderFlash529Skill:CancelRequest(controller, reason, targetUUID, searchTargetId)
        if controller then
            controller:CancelPreparedSkill(self.SkillId, reason)
        end
        self._preparedRequest = false
        if IsDebug then
            local logReason = "释放失败，取消冻结并保留资格：" .. reason
            local logTime = self._proxy:GetFightTime()
            if self._lastWaitReason ~= logReason or not self._lastWaitTime or logTime < self._lastWaitTime or logTime - self._lastWaitTime >= DEBUG_INTERVAL then
                self._lastWaitReason, self._lastWaitTime = logReason, logTime
                Debug("[正式一闪529技能] 角色="
                        .. tostring(self._uuid)
                        .. "，目标="
                        .. tostring(targetUUID or 0)
                        .. "，搜索目标="
                        .. tostring(searchTargetId or 0)
                        .. "，技能="
                        .. tostring(self.SkillId)
                        .. "，动作="
                        .. tostring(self._flashActionId)
                        .. "，主Buff="
                        .. MAIN_BUFF
                        .. "，阶段Buff="
                        .. tostring(self._stageBuffId)
                        .. "，资格/释放检查="
                        .. tostring(logReason))
            end
        end
        return false
    end

    ---@param context table
    ---@return boolean
    function XCommanderFlash529Skill:TryCastStartAction(context)
        -- 禁止旧 Lua 输入缓存分支在未进入正式 Skill 输出轨时单独启动动作。
        if not self._execRunning then
            if IsDebug then
                local logReason = "等待正式Skill输出Exec"
                local logTime = self._proxy:GetFightTime()
                if self._lastWaitReason ~= logReason or not self._lastWaitTime or logTime < self._lastWaitTime or logTime - self._lastWaitTime >= DEBUG_INTERVAL then
                    self._lastWaitReason, self._lastWaitTime = logReason, logTime
                    Debug("[正式一闪529技能] 角色="
                            .. tostring(self._uuid)
                            .. "，目标="
                            .. tostring(0)
                            .. "，搜索目标="
                            .. tostring(0)
                            .. "，技能="
                            .. tostring(self.SkillId)
                            .. "，动作="
                            .. tostring(self._flashActionId)
                            .. "，主Buff="
                            .. MAIN_BUFF
                            .. "，阶段Buff="
                            .. tostring(self._stageBuffId)
                            .. "，资格/释放检查="
                            .. tostring(logReason))
                end
            end
            return false
        end
        local ready, controller, targetUUID, searchTargetId, reason = self:CheckFlashReady()
        if not ready then
            return self:CancelRequest(controller, reason, targetUUID, searchTargetId)
        end
        -- 预检之后允许主 Buff 重选目标，但控制器替换必须重新通过一次正式预检。
        if self._readyController and self._readyController ~= controller then
            return self:CancelRequest(controller, "主Buff控制器已替换", targetUUID, searchTargetId)
        end
        if not self:CheckCastCondition(self._flashActionId, 0, searchTargetId) then
            return self:CancelRequest(controller, "基类动作条件、动作打断或角色状态检查未通过", targetUUID, searchTargetId)
        end
        local action = self._proxy:GetSkillActionTemplate(self._flashActionId)
        if not action then
            return self:CancelRequest(controller, "正式动作模板不存在", targetUUID, searchTargetId)
        end
        local request = { controller = controller, targetUUID = targetUUID, searchTargetId = searchTargetId }
        self._preparedRequest = request
        if not controller:PrepareSkill(self.SkillId, targetUUID) then
            return self:CancelRequest(controller, "主Buff冻结失败，资格或目标已变化", targetUUID, searchTargetId)
        end
        context.TargetUUID, context.SearchTargetId = targetUUID, searchTargetId
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(targetUUID or 0)
                    .. "，搜索目标="
                    .. tostring(searchTargetId or 0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(self._stageBuffId)
                    .. "，"
                    .. "批次已冻结，开始请求正式动作输出，资格尚未消费")
        end
        -- 此 NotCheck 是基类门禁通过后的正式 Skill 内部输出；代理自动绑定所属Skill。
        -- 不经 CastActionBySearchEnemy/默认 Exec，避免重新索敌覆盖主 Buff 选定的敌人。
        local callOk, result = pcall(self._proxy.CastSkillActionToSearchTargetNotCheck, self._proxy, self._uuid, self._flashActionId, searchTargetId, action.StartTime, action.EndTime)
        if not callOk or not result then
            return self:CancelRequest(controller, callOk and "正式动作输出返回失败" or "正式动作输出异常：" .. tostring(result), targetUUID, searchTargetId)
        end
        if self._preparedRequest == request then
            self._preparedRequest = false
        end
        if IsDebug then
            Debug("[正式一闪529技能] 角色="
                    .. tostring(self._uuid)
                    .. "，目标="
                    .. tostring(targetUUID or 0)
                    .. "，搜索目标="
                    .. tostring(searchTargetId or 0)
                    .. "，技能="
                    .. tostring(self.SkillId)
                    .. "，动作="
                    .. tostring(self._flashActionId)
                    .. "，主Buff="
                    .. MAIN_BUFF
                    .. "，阶段Buff="
                    .. tostring(self._stageBuffId)
                    .. "，"
                    .. "正式动作输出成功，资格消费以主Buff的ActionAfter事件为准")
        end
        return true
    end

    XBuffScript7100529.FlashSkillBase = XCommanderFlash529Skill
end

return XBuffScript7100529
