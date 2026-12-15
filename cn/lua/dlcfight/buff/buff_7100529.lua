--v27
--------------------------------------------------------------------require文件--------------------------------------------------------------------

--[[
7100529 一闪词缀：三文件交接总览

20261202_双刀拆分：527首刀使用119/Attack100，落在目标面前；528第二刀及后续使用120/Attack99，穿过目标。
两刀在0.43秒各发一次正式伤害，按GetFlashDamageMagic核对技能、实际命中目标和批次；本刀斩杀或正式生命伤害真实击杀均可续接528。

20261203_实际命中目标结算：起手目标只引导正式技能移动；每刀首次合法伤害前登记实际命中敌人，
本刀伤害前破韧快照、削韧、斩杀死亡与奖励统一认该敌人，登记后不再换目标。登记不等于命中或斩杀成功。
只接本人当前119/120及对应伤害、动作批次；未命中、未破韧且未击杀或结算失败沿用结束清理，不额外补伤害。

20261202_资格到期恢复原生：529技能组的AutoChangeOnDisable配为0，资格消失只改变可用性，
由本Buff通过正式SetSkillGroup归还200键后移除资格；不改引擎代码或角色脚本。
清理后两阶段截止时间记为0，残留Kind不得重新激活一闪；新资格授予会写入新的正截止时间。
结束时立即解除本轮原生拦截并恢复源按钮，仅在离散清理或明确失败时输出中文日志。

20261201_斩杀获取UT：119/120只在目标已满足破韧、真实命中及单目标处决校验后申请基础奖励。
在正式NpcDie调用前，按0.7和1依次消耗奖励池，防止死亡自动掉包先清空余额；普通命中未触发处决不申请。
此处不配置0.2秒无条件取奖帧事件。825监听实际UT到账补同额能量，不再独立请求奖励池。
奖励接口不返回到账结果；源奖励配置、禁止获取状态及极少见的NpcDie调用失败仍须核对实机日志。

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
2. 原生刀斩杀由ChangeDamageBeforeCalc记录来源，OnNpcDieEvent确认真实死亡，ConfirmExecution去重。
   枪狙杀7100136/7100137及开镜紧接111/112的同批次7100120不进入529；523两枪与97按枪来源排除。
   只过滤本次结果，不读取523实例，不清除或暂停已有527/528，也不取消其他刀斩杀已安排的资格。
   成功通知32005仅分发给Npc和Buff，保留词缀监听，避开公共Skill分发对无技能组件Npc的空引用。
   红球破韧授予7100203属于角色原逻辑；由此释放的7000088/7000089加7100114是原生快速一闪，
   88/89只作为原生斩杀来源发首次7100527；527/528期间由词缀119/120独占。
3. ConfirmExecution安排等待，ProcessGrants到点才添加资格：原生斩杀给527，词缀119/120斩杀给528。
   从真实死亡确认起计，7000111延迟0.7秒、7000088延迟0.5秒发527；其他来源默认0.25秒，528仍等待1秒。
   资格本身的3秒/1秒从实际授予起算。
4. SelectFlashTarget筛选水平12米内存活敌人：已破韧优先，其次弱点剩余绝对值、距离、实体编号。
   527/528保留正式交互键200槽位；首闪、连闪都仅在正式预检允许立即释放时显示按钮。
   可释放时副本图标循环高亮，仅施加7100602拉近效果；不设置、夺回或恢复公共镜头目标。
   每次527/528真实生效时按候选目标硬锁一次；之后玩家换锁、取消锁定或按钮显隐都不再追锁。
   玩家新按键进入119/120且正式动作输出成功后，按最终搜索部位再硬锁一次；两次设锁均走原生接口。
   起手或窗口关闭时只移除拉近效果，不恢复旧锁定；目标失效继续由原生锁定系统处理。
   已起手及等待续接期间保留源槽位与键盘/手柄绑定，但隐藏词缀和原生按钮美术。
   待死亡确认及既有等待结束后复查12米内目标，下一刀资格与释放条件都满足才再次显示。
5. 正式自定义交互键200输入进入技能输出：底部共用技能类IsReady检查资格、搜索部位、正式条件及打断门禁；
   撤销未通过实机验收的预输入缓存；仅就绪后的新按下沿用正式输入提交，Exec仍复核资格和条件。
6. OnNpcCastActionAfterEvent收到真实动作开始后锁定本轮资格、技能批次与起手目标。
   资格仍在引擎中保留正式按钮槽位；真实动作起手后立即隐藏，执行和续接等待期间不响应下一次点击。
7. 正式配置负责动画、位移、无敌、子弹和首刀普通伤害7100113、连闪专属普通伤害7100624；本文件不手动补一次普通伤害。
   ChangeDamageBeforeCalc登记本刀首次实际命中敌人；AfterDamageCalc核对同一伤害上下文、目标和动作批次，
   命中前已处于弱点破坏时补齐计算完成证据，即使生命伤害为0，也进入原有单目标斩杀流程。
   此处不提前杀怪、不覆盖NpcDamage去重；HandleDamage把本刀正式生命伤害致死登记为一闪成功候选，无需命中前破韧。
   HandleBreak保留本击新破韧判定；两条路径都须真实死亡确认，正常数值致死不重复NpcDie或额外取奖。
8. ProcessFlashExecution仅对119/120在更新阶段复核破韧、锁血和动作有效性，再请求目标NpcDie；
   本刀正式生命伤害致死也按成功续接528，不重复秒杀；未破韧且未击杀或退出时打空会收回本轮资格和按钮。
9. 成功词缀一闪等待到点后照常开放528，保留旧一刀的后摇；仅玩家新按键通过正式门禁并释放下一刀时切招。
   无目标、资格到期或玩家不按键只回收资格与按钮，不主动打断成功旧刀；旧退出按动作批次清理，不影响新刀。
   之后每轮120成功仍给528，不能回到527。普通攻击血量击杀、未命中或他人击杀不冒认斩杀。
10. ResetFlow、CancelControl、Terminate负责取消等待、回收资格/UI/输入和解除登记；目标复活清掉旧证据。

三、临时适配与维护边界
CreateFlashUi至ReleaseFlashUi只在一闪需要显示时接管正式处决已有的槽位。普通阶段不创建副本、不接管原按钮。
527和528都复用正式200处决按钮的底板、图标及动效。正式处决按钮负责出现音，词缀可用时按下走正式200并补同一点击音。
键盘/手柄保留原生按钮增强输入绑定；遮盖只隐藏原图与鼠标命中，不关闭原生可交互状态。
副本的增强输入组件只显示键位提示，鼠标仍走副本Down/Up，避免同一物理按键重复投递。
副本创建及显示时复位Normal美术，隔离原生按下/禁用外观；未就绪与忙碌期间不接收点击，也不缓存或补发输入。
只关闭副本的Selectable染色过渡，保留原生资源动效和词缀图标脉冲，不修改源按钮组件。
清理527/528前，若200仍由词缀组接管，先通过正式接口还给普通处决技能组，避免当前引擎在退组时修改遍历中的集合。
从首次斩杀确认并等待发527开始，准备、执行、续接等待和资格窗口均沿用既有原生拦截；与按钮是否显示无关。
IsNativeExecutionBlocked统一判断本轮独占，RenderFlashUi只决定美术显示；流程结束才恢复普通入口，单挂529尚未触发时只监听斩杀。
20261202恢复保底：本地资格必须有有效期限；撤回先作废阶段，再独立恢复美术/归还200/移除527和528。
引擎移除异常或Kind残留不能重建资格；新授予须有真实添加回调。待发或收尾超时、UI异常也退出独占。
TryRestoreNativeExecution只沿用原SetSkillGroup归还本词缀占用的200，失败限频重试；不强制启用原生技能、不改公共前端。
InstallNativeExecutionBridge和InstallNativeSkillBridge在运行内存中包装原回调，未改Char_7000.lua文件；
全部控制器退出后Restore恢复。正式UI/优先级/转场完善后，应整体迁移这些临时桥和动作收尾。
常调参数集中在顶部：OPEN_DELAY_BY_SKILL、SEARCH_DISTANCE和NATIVE_EXECUTION_DAMAGE；两刀伤害编号见GetFlashDamageMagic。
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
---@field _flashCameraHintTarget number 拉近提示对应的一闪候选，仅供提示清理，0表示未启用
---@field _flashCameraHintSkillId number 当前拉近提示对应的正式技能
---@field _pendingGrant table|false
---@field _normalStart table|false
---@field _knifeExecutionStart table|false 当前普通刀表现各段共用的起手破韧快照
---@field _gunAimExitTime number 原生开镜动作退出时的本人逻辑时刻，-1表示无待匹配来源
---@field _preparedGunSourceAction number 本次开镜转刀的待确认动作，0表示无来源
---@field _preparedGunSourceCastId number 待确认的动作批次
---@field _preparedGunSourceTarget number 待确认的目标UUID
---@field _preparedGunSourceTime number 待确认动作开始的逻辑时刻
---@field _qualificationHoldUntil number|false
---@field _currentRun table|false
---@field _flashBeforeDiagnostic string 首刀/连闪伤害前诊断的最近事件键，仅用于去重日志
---@field _flashDamageDiagnostic string 首刀/连闪实际伤害诊断的最近事件键，仅用于去重日志
---@field _flashBreakDiagnostic string 首刀/连闪削韧诊断的最近事件键，仅用于去重日志
---@field _flashBrokenDiagnostic string 首刀/连闪破韧后诊断的最近事件键，仅用于去重日志
---@field _normalExecutionRun table|false
---@field _grantTransition table|false
---@field _publishedUiState number|false
---@field _hadControl boolean
---@field _nextUiRetry number|false
---@field _flashUi table|false
---@field _checkingFlashButton boolean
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
local Npc = EScriptType.Npc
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
local cos = math.cos
local NpcChangeDamageBeforeCalc = EWorldEvent.NpcChangeDamageBeforeCalc
local NpcCalcDamageAfter = EWorldEvent.NpcCalcDamageAfter
local typeof = typeof
---@type table
local Renderer
---@type function
local UObjIsNil
local IsClient = XMain.IsClient
local pcall = pcall
---@type table
local XUiHaru2FightMainLineControlPanel
---@type table
local XUiButtonExt
---@type table
local ExecuteSound
---@type function
local Instantiate
---@type table
local XUiWidget
---@type table
local CanvasGroup
---@type table
local CanvasRenderer
---@type table
local Color
---@type table
local Time
---@type function
local Lerp
---@type function
local preWillRenderCanvases
---@type function
local Destroy
-- 现版处决技能组已从系统破韧键105迁移到自定义交互键200，正式输入仍由PosieBreakSkill统一处理。
local FlashOperationKey = CS.StatusSyncFight.ENpcOperationKey.InteractButton1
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
local NpcPart = CS.StatusSyncFight.EUnifiedTargetType.NpcPart

-- UI 类型仅在客户端解析，服务端加载脚本时不触碰客户端程序集。
if IsClient then
    UObjIsNil = XTool.UObjIsNil
    Renderer = CS.UnityEngine.Renderer
    XUiHaru2FightMainLineControlPanel = CS.StatusSyncFight.XUiHaru2FightMainLineControlPanel
    XUiButtonExt = CS.XUiComponent.XUiButtonExt
    ExecuteSound = CS.XUguiPlaySoundWithSource
    Instantiate = CS.UnityEngine.Object.Instantiate
    XUiWidget = CS.XUiWidget
    CanvasGroup = CS.UnityEngine.CanvasGroup
    CanvasRenderer = CS.UnityEngine.CanvasRenderer
    Color = CS.UnityEngine.Color
    Lerp = Color.Lerp
    Time = CS.UnityEngine.Time
    preWillRenderCanvases = CS.UnityEngine.Canvas.preWillRenderCanvases
    Destroy = CS.UnityEngine.Object.Destroy
end

--------------------------------------------------------------------常量定义--------------------------------------------------------------------

-- 【三级接入】527/528资格通过同号AddBuff Magic传主Buff实际等级1至3。
-- 本词缀不按等级改动作、伤害、位移、无敌或UI；这些仍由正式技能配置负责。
-- 527和528仍分别有3秒和1秒的操作窗口，开放等待可按来源技能单独调整。
local MAX_BUFF_LEVEL = 3
local EMPTY_LIST = {}
local SKILL_BRIDGE_METHODS = { "IsReady", "Exec" }
local EXECUTION_BRIDGE_METHODS = { "OnNpcDamageEvent", "OnNpcBrokenAfter" }
local SCRIPT_REVISION = "20261209_529生命伤害击杀也续接_v27"
-- 【正式流程】7100524现为快速强化射击的3秒标记，由7100523管理；不禁用或重置本词缀。
-- 主Buff沿用正式操作键，只在一闪和普通处决交接时切换已配置的技能组。
-- 自定义交互键200、技能组优先级、条件、移动、动画、无敌和普通伤害均由正式配置负责。
-- 专用技能通过共享登记表调用资格检查及目标冻结；动作成功开始后才消费资格。
-- 【保留的词缀逻辑】真实斩杀监听、可调等待、阶段资格、索敌排序及单目标斩杀结果。
-- 【后续迁移位置】索敌排序可迁移到正式搜索配置；统一成功通知可迁移到公共斩杀服务。
-- 不恢复旧7100114的巨大伤害，不屏蔽它，也不手动补7100113。
-- 主Buff配置绑定BuffScriptId=7100529；两个专用技能分别需绑定ScriptID=7000119/7000120。
-- 【临时UI适配】克隆现版自定义200按钮实例作为一闪入口，点击只提交正式自定义交互键200按下/抬起。
-- 【一闪独占】资格/释放/等待期间屏蔽原处决UI及普通Skill入口，结束后恢复原有门禁。
-- 已确认斩杀的旧一闪保留后摇；等待到点独立开放528，下一刀实际释放时由正式动作流程切招。
-- 后续正式UI接入后，可撤掉本文件中的UI克隆和普通Skill门禁适配，词缀结果监听保留。
-- 不关闭共用自定义交互键200、不接管输入；一闪结束且无后续资格时恢复普通处决原有判断。
-- 【本轮收尾】超时在请求和死亡确认前检查；当前动作/批次失配时只作废本轮记录。
-- 重复伤害通知不擦掉已提交的斩杀归因；目标复活、死亡接口异常不残留一闪占用。
local MAIN_BUFF = 7100529
local FLASH_FOV_BUFF = 7100602 -- 按键可用时施加的短镜头效果，持续时间由A100提供兜底。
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
-- 新表现仅在正式111的活动批次下属于普通刀，不改变原生特殊处决的动作分类。
local KNIFE_PRESENTATION_ACTIONS = {
    [7000150] = true,
    [7000151] = true,
    [7000152] = true,
    [7000153] = true,
    [7000154] = true,
    [7000155] = true,
    [7000156] = true,
}
local FLASH_SKILLS = {
    [7000119] = { actionId = 7000119, stage = "initial", buffId = INITIAL_BUFF }, -- 技能Atk122，动画Attack100，首刀停在目标面前。
    [7000120] = { actionId = 7000120, stage = "chain", buffId = CHAIN_BUFF }, -- 技能Atk123，动画Attack99，第二刀和后续穿梭。
}
-- 【正式伤害引用】119首刀：子弹/发射700011901，普通伤害7100113。
-- 120连闪：子弹/发射700012001，专属普通伤害7100624。两份参数均为10000|0|20000|0。
-- 根据真实技能编号匹配伤害，只监听本轮首次实际命中目标和批次，不额外施加普通伤害。
local SEARCH_DISTANCE = 12
-- 水平距离，需与正式按钮距离判断一致。
local ENABLE_TEMP_UI = true
-- 【临时实现】恢复变色和优先点击；正式UI接入后可关闭。
local UI_RETRY_INTERVAL = 0.2
-- UI尚未创建时限频重试，不逐帧查找。
local UI_INPUT_SAMPLE_SECONDS = 0.08
-- 短按保留到正式输入采样之后再补Up，避免同帧Down/Up被吞。
local CUSTOM_FLASH_GROUP_PATH = "CustomButtonGroup"
local CUSTOM_FLASH_SLOT_NAMES = { "ButtonBig", "ButtonLeft1", "ButtonRight1", "ButtonLeft2", "ButtonRight2" }
local CUSTOM_FLASH_SOURCE_NAME = "UiMainLineExecute"
local FLASH_UI_ICON_PATH = "PanelExecute/BtnPTSmall/Normal/Icon"
local FLASH_UI_PULSE_PERIOD = 0.5 -- 客户端未缩放时间，单位秒。
local FLASH_UI_PULSE_STRENGTH = 0.8 -- 最高混入80%的金色高亮，保留图标原有透明度。
local FLASH_UI_PULSE_FREQUENCY = 2 * math.pi / FLASH_UI_PULSE_PERIOD
-- 原处决预制体的出现音和点击音。副本禁用自动音效，只在正式按下后播放同一个点击Cue。
local EXECUTE_OPEN_CUE = 6522
local EXECUTE_CLICK_CUE = 501
-- 给引擎的自然倒计时留交接余量；Lua仍按527的3秒、528的1秒关闭并清理资格。
local QUALIFICATION_ENGINE_GRACE = 0.3
-- 200键正式词缀组与普通处决组，来自指挥官操作键表。
local FLASH_SKILL_GROUP = 700009
local NATIVE_EXECUTION_SKILL_GROUP = 700006
local DEFAULT_INITIAL_OPEN_DELAY = 0.25
local DEFAULT_CHAIN_OPEN_DELAY = 1
-- 从真实死亡确认起计时；需要按来源技能精调时，在这里填写正延时（秒）。
local OPEN_DELAY_BY_SKILL = {
    [7000111] = 0.7, -- 普通刀处决：从真实死亡确认起计，0.7秒后发首闪527。
    [7000088] = 0.5, -- 原生快速一闪：从真实死亡确认起计，0.5秒后发首闪527。
    [7000119] = 1, -- 首次一闪斩杀后。
    [7000120] = 1, -- 连闪斩杀后。
}
local EXECUTION_TIMEOUT = 5
-- 资格占槽的安全上限，覆盖起手确认、动作结算和续接收尾。
local QUALIFICATION_HOLD_LIMIT = EXECUTION_TIMEOUT * 3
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

--------------------------------------------------------------------生命周期--------------------------------------------------------------------

---@param isGainControl boolean
function XBuffScript7100529:ScriptInit(isGainControl)
    self._flashBeforeDiagnostic, self._flashDamageDiagnostic, self._flashBreakDiagnostic, self._flashBrokenDiagnostic = "", "", "", ""
    Base.ScriptInit(self, isGainControl)
    self:ReleaseFlashUi("主Buff初始化或重新获得控制权")
    self._flashCameraHintTarget = 0
    self._flashCameraHintSkillId = 0
    self._checkingFlashButton = false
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
    self._qualificationUntil = self._qualificationUntil or {}
    -- 0表示本实例未授予或已经撤回；引擎残留Kind不能重新形成资格。
    self._qualificationUntil[INITIAL_BUFF], self._qualificationUntil[CHAIN_BUFF] = 0, 0
    self._nativeRecoveryPending, self._nativeRecoveryAt, self._nativeRecoveryError = true, nil, false
    self._qualificationGrantSeen = false
    self._prepared, self._activeFlash, self._pendingGrant, self._normalStart, self._currentRun = false, false, false, false, false
    self._knifeExecutionStart = false
    self._gunAimExitTime = -1
    self._preparedGunSourceAction, self._preparedGunSourceCastId, self._preparedGunSourceTarget, self._preparedGunSourceTime = 0, 0, 0, -1
    self._qualificationHoldUntil = false
    self._normalExecutionRun, self._grantTransition, self._publishedUiState = false, false, false
    self._nativeProbeAt, self._nativeProbeGroup, self._nativeProbeReady = nil, nil, nil
    self._nextUiRetry = false
    self:RegisterLuaEvent(SUCCESS_LUA_EVENT)
    _registry.Register(self._uuid, self)
    self._hadControl = self:IsLocalCommander()
    self:RefreshFlashUiState("主Buff初始化")
    local commanderTemplate = self._proxy:GetNpcTemplate(self._uuid)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "正式脚本初始化，修订="
                .. SCRIPT_REVISION
                .. "，主Buff="
                .. MAIN_BUFF
                .. "，技能=7000119/7000120，伤害="
                .. "首刀7100113／连闪7100624"
                .. "，首闪等待默认="
                .. DEFAULT_INITIAL_OPEN_DELAY
                .. "秒，连闪等待默认="
                .. DEFAULT_CHAIN_OPEN_DELAY
                .. "秒，按键/位移/普通伤害由正式配置执行"
                .. "，获得控制="
                .. tostring(isGainControl)
                .. "，Buff实例="
                .. tostring(self._buffUUID)
                .. "，单位=" .. tostring(commanderTemplate and commanderTemplate.Id)
                .. "，基础单位=" .. tostring(commanderTemplate and commanderTemplate.BaseNpcId)
                .. "，角色脚本=" .. tostring(commanderTemplate and commanderTemplate.ScriptId)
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
    self._preparedGunSourceAction, self._preparedGunSourceCastId, self._preparedGunSourceTarget, self._preparedGunSourceTime = 0, 0, 0, -1
    if not self:IsEnabled() or isAbort then
        self._gunAimExitTime = -1
        self._knifeExecutionStart = false
        return
    end
    local knifeCastId = KNIFE_PRESENTATION_ACTIONS[actionId] and self:GetKnifeExecutionPresentationCastId() or 0
    local knifeStart = self._knifeExecutionStart
    if knifeStart and (knifeCastId == 0 or knifeStart.skillCastId ~= knifeCastId or knifeStart.targetUUID ~= targetId or knifeStart.target ~= self._proxy.Level:GetActor(targetId)) then
        self._knifeExecutionStart = false
    elseif knifeStart then
        self._normalStart = knifeStart
    end
    -- 7100120也用于普通刀处决；只认原生开镜动作退出后立即接续的本次111/112。
    local isGunSource = (actionId == 7000111 or actionId == 7000112) and self._gunAimExitTime == self:Now() and self._proxy:CheckBuffByKind(self._uuid, 7000004)
    self._gunAimExitTime = -1 -- 下一个本人动作消费退出证据，不能污染后续刀处决。
    if isGunSource then
        self._preparedGunSourceAction = actionId
        self._preparedGunSourceCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) + 1
        self._preparedGunSourceTarget = targetId
        self._preparedGunSourceTime = self:Now()
    end
    if FLASH_SKILLS[actionId] then
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "正式一闪动作开始前，动作=" .. actionId .. "，目标=" .. tostring(targetId) .. "，已冻结请求=" .. tostring(not not self._prepared))
        end
    elseif not isGunSource and (START_SNAPSHOT_DAMAGE[actionId] or knifeCastId > 0) and self:IsLiveEnemy(targetId) and self._proxy:GetNpcInBrokenState(targetId) then
        if not self._normalStart then
            self._normalStart = { actionId = actionId, targetUUID = targetId, castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId) + 1,
                target = self._proxy.Level:GetActor(targetId), magicId = START_SNAPSHOT_DAMAGE[actionId] or 7100120, skillCastId = knifeCastId }
        end
        if knifeCastId > 0 then
            self._knifeExecutionStart = self._normalStart
        end
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "冻结普通斩杀启动破韧证据，动作=" .. actionId .. "，目标=" .. targetId)
        end
    elseif not isGunSource and NORMAL_EXECUTION_ACTIONS[actionId] then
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
    local knifePresentation = KNIFE_PRESENTATION_ACTIONS[actionId] == true and skillId == 7000111 and skillCastId > 0 and self:GetKnifeExecutionPresentationCastId() == skillCastId
    local gunSource = actionId == 7000041 or actionId == 7000129 or actionId == 7000125 or actionId == 7000127 or actionId == 7000128 or actionId == 7000126
        or actionId == self._preparedGunSourceAction and castId == self._preparedGunSourceCastId and targetId == self._preparedGunSourceTarget and self:Now() == self._preparedGunSourceTime
    self._preparedGunSourceAction, self._preparedGunSourceCastId, self._preparedGunSourceTarget, self._preparedGunSourceTime = 0, 0, 0, -1
    local run = {
        actionId = actionId,
        castId = castId,
        skillId = skillId,
        skillCastId = skillCastId,
        targetUUID = targetId,
        target = self._proxy.Level:GetActor(targetId),
        originStage = "normal",
        flowSerial = self._flowSerial,
        gunSource = gunSource,
        knifePresentation = knifePresentation,
        invalidKnifePresentation = KNIFE_PRESENTATION_ACTIONS[actionId] == true and not knifePresentation,
        createdAt = self:Now(),
        hits = {},
    }
    self._runs[RunKey(actionId, castId)] = run
    self._currentRun = run
    if gunSource and IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：枪来源批次不授予一闪资格，角色=" .. self._uuid .. "，技能=" .. tostring(skillId) .. "，动作=" .. actionId .. "，批次=" .. castId .. "，目标=" .. tostring(targetId) .. "；已有527/528按原规则计时")
    end
    local start = self._normalStart
    self._normalStart = false
    if start and start.targetUUID == targetId and start.target == run.target
        and (start.actionId == actionId and start.castId == castId or knifePresentation and start.skillCastId == skillCastId) then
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
        if not request or request.skillId ~= skillId or request.actionId ~= actionId or request.targetUUID ~= targetId or request.target ~= run.target or request.flowSerial ~= self._flowSerial or not self:IsQualificationActive(request.buffId) then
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
        run.startTargetUUID, run.hasHitTarget = targetId, false -- 起手目标仅留作追踪；结算目标由首次合法命中登记。
        self._prepared, self._activeFlash = false, run
        -- 保留资格和源槽位供正式输入续接，但真实动作起手后立即隐藏词缀按钮。
        self:RefreshFlashUiState("正式一闪起手，隐藏按钮并保持流程独占")
        if self._flashUi then
            self._flashUi.ready, self._flashUi.visible = false, false
            local rendered, renderError = pcall(self.RenderFlashUi, self)
            if not rendered then
                Error("7100529：角色=" .. tostring(self._uuid) .. "，技能=" .. tostring(skillId)
                    .. "，目标=" .. tostring(targetId) .. "，动作起手隐藏按钮失败：" .. tostring(renderError))
            end
        end
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，"
                    .. "正式一闪动作开始并锁定资格，技能="
                    .. skillId
                    .. "，动作="
                    .. actionId
                    .. "，批次="
                    .. castId
                    .. "，目标="
                    .. targetId
                    .. "，阶段="
                    .. run.originStage
                    .. "，保留Buff="
                    .. run.buffId)
        end
        self:ExitExecutionFlow("正式一闪成功接续，原处决按公共End退出")
    elseif not run.invalidFlash and not run.gunSource and (NORMAL_EXECUTION_ACTIONS[actionId] or knifePresentation) then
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
    if self:IsEnabled() and (actionId == 7000039 or actionId == 7000040 or actionId == 7000041 or actionId == 7000050 or actionId == 7000053 or actionId == 7000056 or actionId == 7000059)
        and self._proxy:CheckBuffByKind(self._uuid, 7000004) then
        self._gunAimExitTime = self:Now()
    end
    local run = self:GetRun(actionId, self._proxy:GetNpcSkillActionCastId(self._uuid, actionId))
    if not run then
        return
    end
    local knifeContinues = run.knifePresentation and self:GetKnifeExecutionPresentationCastId() == run.skillCastId
    if run.knifePresentation and not knifeContinues then
        self._knifeExecutionStart = false
    end
    run.exited, run.aborted = true, isAbort
    if self._currentRun == run then
        self._currentRun = false
    end
    if not run.isFlash then
        if self._normalExecutionRun == run then
            self._normalExecutionRun = false
        end
        if NORMAL_EXECUTION_ACTIONS[actionId] or run.knifePresentation then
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
        if not knifeContinues then
            self:RefreshFlashUiState("普通动作退出，按资格或等待决定入口")
        end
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
    -- 仅当前批次可以收尾。成功后的续接等待由ProcessGrants处理。
    if self._activeFlash ~= run then
        return
    end
    if run.succeeded then
        self._activeFlash = false
        self:RefreshFlashUiState("一闪成功退出，保留有效的后续等待")
    elseif run.cancelled or not run.executionRequested or (isAbort and self._executingRun ~= run) then
        local reason = run.hitConfirmed and "一闪退出，未确认本轮斩杀" or "一闪退出，未命中本轮目标"
        self:CancelFlashRun(run, reason)
    end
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
    -- 【命中诊断开始】只记录本次一闪实际收到的伤害前事件，不改变来源筛选或伤害参数。
    if IsDebug and ENABLE_DEBUG_LOG and self._activeFlash then
        local diagnosticRun = self._activeFlash
        local expectedMagic = self:GetFlashDamageMagic(diagnosticRun.skillId)
        local reason = "通过伤害前来源筛选"
        if not run then
            reason = "伤害动作或批次未找到本地记录"
        elseif run.invalidFlash or not run.isFlash then
            reason = "伤害来源不是正式词缀一闪"
        elseif run.cancelled then
            reason = "伤害来源批次已取消"
        elseif not self:IsLiveEnemy(args.Target) then
            reason = "实际命中目标不是存活敌人"
        elseif run ~= diagnosticRun then
            reason = "伤害来源不是当前一闪批次"
        elseif args.Id ~= expectedMagic then
            reason = "实际伤害ID与本刀伤害ID不一致"
        elseif run.hasHitTarget and args.Target ~= run.targetUUID then
            reason = "本刀已登记实际命中目标，拒绝另一目标"
        elseif run.exited then
            reason = "伤害到达时动作已经退出"
        elseif run.flowSerial ~= self._flowSerial then
            reason = "伤害来源流程已经失效"
        elseif run.hasHitTarget and run.target ~= self._proxy.Level:GetActor(args.Target) then
            reason = "实际目标实体与冻结实体不一致"
        elseif run.latestHit then
            reason = "本刀伤害前快照已登记，重复事件不覆盖"
        elseif not run.hasHitTarget and args.Target ~= run.targetUUID then
            reason = "首次合法命中旁怪，按实际命中目标登记"
        end
        local diagnosticKey = tostring(diagnosticRun.flowSerial) .. ":" .. tostring(args.Id) .. ":" .. tostring(args.Target)
            .. ":" .. tostring(args.SkillActionId) .. ":" .. tostring(args.SkillActionCastId) .. ":" .. reason
        if self._flashBeforeDiagnostic ~= diagnosticKey then
            self._flashBeforeDiagnostic = diagnosticKey
            Warning("7100529【伤害前诊断】：角色=" .. tostring(self._uuid) .. "，技能=" .. tostring(diagnosticRun.skillId)
                .. "，预期伤害=" .. tostring(expectedMagic) .. "，实际伤害=" .. tostring(args.Id)
                .. "，起手目标=" .. tostring(diagnosticRun.startTargetUUID or diagnosticRun.targetUUID)
                .. "，结算目标=" .. tostring(diagnosticRun.targetUUID) .. "，实际目标=" .. tostring(args.Target)
                .. "，预期动作=" .. tostring(diagnosticRun.actionId) .. "，实际动作=" .. tostring(args.SkillActionId)
                .. "，预期批次=" .. tostring(diagnosticRun.castId) .. "，实际批次=" .. tostring(args.SkillActionCastId)
                .. "，本轮流程=" .. tostring(diagnosticRun.flowSerial) .. "，当前流程=" .. tostring(self._flowSerial) .. "，结论=" .. reason)
        end
    end
    -- 【命中诊断结束】
    if self.IsGunExecutionSource(run, args.Id) then
        if run and not run.gunSourceDamageLogged and IsDebug and ENABLE_DEBUG_LOG then
            run.gunSourceDamageLogged = true
            Warning("7100529：拒绝枪来源伤害候选，角色=" .. self._uuid .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，目标=" .. args.Target .. "，Magic=" .. args.Id)
        end
        return
    end
    if not run or run.invalidFlash or run.invalidKnifePresentation or run.cancelled or not self:IsLiveEnemy(args.Target) then
        return
    end
    if run.isFlash then
        if args.Id ~= self:GetFlashDamageMagic(run.skillId) or run ~= self._activeFlash or not run.consumed
            or run.exited or run.aborted or run.succeeded or run.flowSerial ~= self._flowSerial then
            return
        end
        -- 每刀只登记首次合法碰撞产生的伤害前快照；后续事件不得换目标或覆盖该击证据。
        if run.hasHitTarget or run.latestHit then
            return
        end
        local hitTarget = self._proxy.Level:GetActor(args.Target)
        if not hitTarget then
            return
        end
        run.targetUUID, run.target, run.hasHitTarget = args.Target, hitTarget, true
        local hit = { magicId = args.Id, targetUUID = args.Target, beforeBroken = self._proxy:GetNpcInBrokenState(args.Target), time = self:Now(), contextId = args.ContextId, sourceActionId = args.SkillActionId, sourceCastId = args.SkillActionCastId }
        run.hits[#run.hits + 1] = hit
        run.latestHit = hit
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：登记本刀实际命中目标，角色=" .. tostring(self._uuid) .. "，技能=" .. tostring(run.skillId)
                .. "，动作=" .. tostring(run.actionId) .. "，批次=" .. tostring(run.castId)
                .. "，起手目标=" .. tostring(run.startTargetUUID) .. "，结算目标=" .. tostring(run.targetUUID)
                .. "，伤害Magic=" .. tostring(args.Id) .. "，命中前破韧=" .. tostring(hit.beforeBroken)
                .. "；等待真实伤害、破韧和死亡结果")
        end
    elseif NORMAL_EXECUTION_DAMAGE[args.Id] then
        local start = run.executionStart
        local legalStart = start and start.magicId == args.Id and start.targetUUID == args.Target and start.target == self._proxy.Level:GetActor(args.Target) and not run.aborted
        local nativeSource = (NATIVE_EXECUTION_DAMAGE[run.actionId] == args.Id and run.skillId == run.actionId
            or run.knifePresentation and run.skillId == 7000111 and run.skillCastId > 0 and args.Id == 7100120)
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

-- 命中前已破韧时，正式计算后事件补齐零生命伤害缺失NpcDamage的分支。
-- 只记录同一击的计算完成证据；发起端回调之后目标仍可修改伤害，实际斩杀留给Update复核。
---@param args AfterDamageCalcEventArgs
function XBuffScript7100529:AfterDamageCalc(args)
    Base.AfterDamageCalc(self, args)
    if not args or args.Launcher ~= self._uuid or not self:IsEnabled() then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run or not run.isFlash or run ~= self._activeFlash or not run.consumed
        or run.cancelled or run.exited or run.aborted or run.succeeded or run.flowSerial ~= self._flowSerial
        or not run.hasHitTarget or args.Id ~= self:GetFlashDamageMagic(run.skillId) or args.Target ~= run.targetUUID then
        return
    end
    local hit = run.latestHit
    if not hit or hit.calcConfirmed or not hit.beforeBroken
        or hit.contextId ~= args.ContextId or hit.magicId ~= args.Id or hit.targetUUID ~= args.Target
        or hit.sourceActionId ~= args.SkillActionId or hit.sourceCastId ~= args.SkillActionCastId
        or run.target ~= self._proxy.Level:GetActor(args.Target) then
        return
    end
    -- 不写hit.confirmed：后续NpcDamage仍须登记正常数值致死与真实死亡归属。
    hit.calcConfirmed = true
    run.hitConfirmed, run.readyToExecute = true, true
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：命中已弱点破坏目标，计算完成后进入斩杀候选，角色=" .. tostring(self._uuid)
            .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. tostring(run.actionId) .. "，批次=" .. tostring(run.castId)
            .. "，目标=" .. tostring(args.Target) .. "，伤害Magic=" .. tostring(args.Id) .. "，伤害上下文=" .. tostring(args.ContextId)
            .. "，发起端计算物理伤害=" .. tostring(args.PhysicalDamage) .. "，元素伤害=" .. tostring(args.ElementDamage)
            .. "；等待本击生命结算结束，锁血时继续等待，不重复正常数值致死")
    end
end

---@param launcherId number
---@param targetId number
---@param magicId number
function XBuffScript7100529:OnNpcBrokenAfter(launcherId, targetId, magicId)
    Base.OnNpcBrokenAfter(self, launcherId, targetId, magicId)
    local run = self._activeFlash
    -- 【破韧后诊断开始】观察实际进入弱点破坏的来源；不把破韧通知直接当成合法斩杀。
    if IsDebug and ENABLE_DEBUG_LOG and launcherId == self._uuid and run then
        local reason = "破韧来源与本轮目标一致"
        if magicId ~= self:GetFlashDamageMagic(run.skillId) then
            reason = "破韧伤害ID与本刀伤害ID不一致"
        elseif targetId ~= run.targetUUID then
            reason = "进入弱点破坏的是其他目标"
        elseif not run.latestHit then
            reason = "目标已破韧，但本轮没有伤害前命中记录"
        elseif not run.latestHit.breakConfirmed or not run.latestHit.brokeTarget then
            reason = "目标已破韧，但本轮削韧证据未确认"
        end
        local diagnosticKey = tostring(run.flowSerial) .. ":" .. tostring(magicId) .. ":" .. tostring(targetId) .. ":" .. reason
        if self._flashBrokenDiagnostic ~= diagnosticKey then
            self._flashBrokenDiagnostic = diagnosticKey
            Warning("7100529【破韧后诊断】：角色=" .. tostring(self._uuid) .. "，技能=" .. tostring(run.skillId)
                .. "，预期伤害=" .. tostring(self:GetFlashDamageMagic(run.skillId)) .. "，实际伤害=" .. tostring(magicId)
                .. "，起手目标=" .. tostring(run.startTargetUUID or run.targetUUID)
                .. "，结算目标=" .. tostring(run.targetUUID) .. "，实际破韧目标=" .. tostring(targetId)
                .. "，本轮动作=" .. tostring(run.actionId) .. "，本轮批次=" .. tostring(run.castId)
                .. "，真实命中=" .. tostring(run.hitConfirmed == true) .. "，可请求斩杀=" .. tostring(run.readyToExecute == true) .. "，结论=" .. reason)
        end
    end
    -- 【破韧后诊断结束】
    if launcherId ~= self._uuid or not run or magicId ~= self:GetFlashDamageMagic(run.skillId) then
        return
    end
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
    if self._flashCameraHintTarget == npcUUID then
        self:ReleaseFlashCameraHint("一闪提示目标死亡")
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
        if candidate and candidate.magicId == magicId and not self.IsGunExecutionSource(candidate.run, magicId) then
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
        local grant = self._grantTransition or self._pendingGrant
        if grant and grant.buffId == buffId and grant.flowSerial == self._flowSerial and not grant.run.cancelled then
            self._qualificationGrantSeen = true
            self:RefreshQualificationLifetime(buffId, buffId == CHAIN_BUFF and 1 or 3)
        else
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，忽略无当前待发批次的资格添加，Buff="
                    .. tostring(buffId) .. "，实例=" .. tostring(buffUUID) .. "；不重新锁住原生入口")
            end
            return
        end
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
    self._hadControl = true
    local knifeStart = self._knifeExecutionStart
    if knifeStart and self:GetKnifeExecutionPresentationCastId() ~= knifeStart.skillCastId then
        self._knifeExecutionStart = false
    end
    self:ExpireQualifications()
    self:TryRestoreNativeExecution("退出一闪后的原生入口恢复")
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
    self:UpdateNativeExecutionBridge()
    self:RefreshFlashUiState("更新资格、动作及等待状态")
    -- UI 异常后回收输入和显示状态，继续执行本帧记录清理。
    local uiOk, uiError = pcall(self.UpdateFlashUi, self)
    if not uiOk then
        self._checkingFlashButton = false
        self:ClearFlashQualifications("一闪UI更新异常，结束独占并恢复原生入口")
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
    self._proxy:UnregisterEventByTarget(NpcCalcDamageAfter, self._uuid)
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
    self._proxy:RegisterEventByTarget(NpcCalcDamageAfter, self._uuid)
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
-- 仅在527/528有效时拦截；资格结束后恢复原回调。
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
        Debug("[正式一闪529适配] 主Buff=7100529，当前无有效一闪资格，恢复原角色自动处决和普通Skill入口")
    end
end

function XBuffScript7100529:UpdateNativeExecutionBridge()
    if self:IsNativeExecutionBlocked() then
        self:InstallNativeExecutionBridge()
        self:InstallNativeSkillBridge()
    elseif _nativeExecutionBridge.char or _nativeExecutionBridge.skill then
        for _, controller in pairs(_controllers) do
            if controller:IsNativeExecutionBlocked() then
                return
            end
        end
        _nativeExecutionBridge.Restore()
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
                        local logReason = "一闪独占，拒绝普通处决，技能=" .. tostring(instance.SkillId) .. "，状态=" .. controller:GetFlashUiState() .. "，保留正式自定义交互键200输入"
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

-- 只判断结果来源，不访问523或它的资格；同一枪批次的迟到死亡也不能转成刀处决。
---@param run table|false|nil
---@param magicId number|nil
---@return boolean
function XBuffScript7100529.IsGunExecutionSource(run, magicId)
    return magicId == 7100136 or magicId == 7100137 or run ~= nil and run ~= false and run.gunSource == true
end

---@return integer
function XBuffScript7100529:GetKnifeExecutionPresentationCastId()
    local character = self._proxy:GetActorScriptObject(Npc, self._uuid, 7000)
    return character and character:GetKnifeExecutionPresentationCastId() or 0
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
    return npc ~= nil and npc.IsLocalControl and template ~= nil
        and (template.Id == 7000 or template.Id == 7101 or template.BaseNpcId == 7000 or template.BaseNpcId == 7101)
end

---@return boolean
function XBuffScript7100529:IsEnabled()
    return self:IsLocalCommander() and self._proxy:CheckBuffByKind(self._uuid, MAIN_BUFF) and _registry.Get(self._uuid) == self
end

-- 流程状态决定独占；首闪与连闪按钮还必须通过正式释放预检才显示。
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
    if self:IsQualificationActive(CHAIN_BUFF) then
        return UI_CHAIN
    end
    if self:IsQualificationActive(INITIAL_BUFF) then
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
    local state = self:IsNativeExecutionBlocked() and self:GetFlashUiState() or UI_NONE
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
                .. "，本地527="
                .. tostring(self:IsQualificationActive(INITIAL_BUFF))
                .. "，资格528="
                .. tostring(self._proxy:CheckBuffByKind(self._uuid, CHAIN_BUFF))
                .. "，本地528="
                .. tostring(self:IsQualificationActive(CHAIN_BUFF))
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
    if UObjIsNil(ui.sourceRoot) or UObjIsNil(ui.sourceGroup) then
        return
    end
    -- 当前自定义按钮常带粒子和动画，CanvasGroup只控制主体，渲染器需要单独保存状态。
    if hidden and not ui.sourceHidden then
        ui.sourceRenderers = ui.sourceRenderers or {}
        ui.sourceRendererCount = 0
        local renderers = ui.sourceRoot:GetComponentsInChildren(typeof(Renderer), true)
        for i = 0, renderers.Length - 1 do
            local renderer = renderers[i]
            if not UObjIsNil(renderer) then
                local index = ui.sourceRendererCount + 1
                local entry = ui.sourceRenderers[index]
                if not entry then
                    entry = {}
                    ui.sourceRenderers[index] = entry
                end
                entry.renderer, entry.forceRenderingOff = renderer, renderer.forceRenderingOff
                ui.sourceRendererCount = index
            end
        end
        ui.sourceAlpha, ui.sourceBlocksRaycasts =
            ui.sourceGroup.alpha, ui.sourceGroup.blocksRaycasts
        -- 原生增强输入向原按钮发送指针事件；不能因美术遮盖关闭其键盘/手柄交互。
        -- 鼠标命中交给上层副本，源按钮仍由正式技能组门禁控制是否允许输入。
        ui.sourceGroup.alpha, ui.sourceGroup.blocksRaycasts = 0, false
        ui.sourceHidden = true
    end
    local rendererCount = ui.sourceRenderers and (ui.sourceRendererCount or #ui.sourceRenderers) or 0
    for index = 1, rendererCount do
        local entry = ui.sourceRenderers[index]
        if not UObjIsNil(entry.renderer) then
            if hidden then
                entry.renderer.forceRenderingOff = true
            else
                entry.renderer.forceRenderingOff = entry.forceRenderingOff
            end
        end
    end
    if not hidden and ui.sourceHidden then
        -- 只恢复仍保持本次隐藏值的源按钮，C#后来更新的显隐状态不能被旧快照覆盖。
        if ui.sourceGroup.alpha == 0 and not ui.sourceGroup.blocksRaycasts then
            -- 兼容旧UI副本遗留的false；新版本从未改动interactable，不恢复它盖掉正式新状态。
            if ui.revision ~= SCRIPT_REVISION and ui.sourceInteractable ~= nil and not ui.sourceGroup.interactable then
                ui.sourceGroup.interactable = ui.sourceInteractable
            end
            ui.sourceGroup.alpha, ui.sourceGroup.blocksRaycasts =
                ui.sourceAlpha, ui.sourceBlocksRaycasts
        end
        ui.sourceHidden = false
    end
    if not hidden and ui.sourceRenderers then
        for _, entry in ipairs(ui.sourceRenderers) do
            entry.renderer = nil
        end
        ui.sourceRenderers = nil
        ui.sourceRendererCount = 0
    end
end

---@param fight table
---@return table|nil, userdata|nil
function XBuffScript7100529:FindCustomFlashButtonSource(fight)
    local panel = fight and fight.UiManager and fight.UiManager:GetUi(typeof(XUiHaru2FightMainLineControlPanel))
    local nodes = panel and panel.UiNodes
    if not nodes then
        return nil, nil
    end
    local cachedNode, cachedRoot
    for nodeIndex = 0, nodes.Count - 1 do
        local node = nodes[nodeIndex]
        local nodeRoot = node and node.GameObject
        -- 引擎只激活当前操控角色的节点；后台角色的池对象不能拿来挂输入。
        if not UObjIsNil(nodeRoot) and nodeRoot.activeInHierarchy then
            local buttonGroup = nodeRoot.transform:Find(CUSTOM_FLASH_GROUP_PATH)
            if not UObjIsNil(buttonGroup) then
                for _, slotName in ipairs(CUSTOM_FLASH_SLOT_NAMES) do
                    local slot = buttonGroup:Find(slotName)
                    if not UObjIsNil(slot) then
                        for childIndex = 0, slot.childCount - 1 do
                            local child = slot:GetChild(childIndex)
                            if not UObjIsNil(child) and (child.name == CUSTOM_FLASH_SOURCE_NAME or child.name == CUSTOM_FLASH_SOURCE_NAME .. "(Clone)") then
                                if child.gameObject.activeInHierarchy then
                                    return node, child.gameObject
                                end
                                if not cachedRoot then
                                    cachedNode, cachedRoot = node, child.gameObject
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    -- 池中的实例只作美术来源，处于正式占槽状态才能显示副本。
    return cachedNode, cachedRoot
end

-- 副本复制的是源按钮当前子节点显隐，组件内部状态未必同步；只复位自己的美术。
-- SetButtonState可能因TempState相同而跳过，因此同时校正Normal/Press/Select/Disable节点。
---@param ui table
---@param reason string
function XBuffScript7100529:ResetFlashButtonVisual(ui, reason)
    local button = ui.VisualButton
    if UObjIsNil(button) then
        return
    end
    local normal, press, selected, disabled = button.NormalObj, button.PressObj, button.SelectObj, button.DisableObj
    local normalVisible = not UObjIsNil(normal) and normal.activeSelf
    local pressVisible = not UObjIsNil(press) and press.activeSelf
    local selectedVisible = not UObjIsNil(selected) and selected.activeSelf
    local disabledVisible = not UObjIsNil(disabled) and disabled.activeSelf
    local previousState = button.ButtonState
    if ui.VisualInitialized and previousState == CS.UiButtonState.Normal
        and (UObjIsNil(normal) or normalVisible) and not pressVisible and not selectedVisible and not disabledVisible
    then
        return
    end
    button:SetButtonState(CS.UiButtonState.Normal)
    if not UObjIsNil(normal) and not normal.activeSelf then
        normal:SetActive(true)
    end
    if not UObjIsNil(press) and press.activeSelf then
        press:SetActive(false)
    end
    if not UObjIsNil(selected) and selected.activeSelf then
        selected:SetActive(false)
    end
    if not UObjIsNil(disabled) and disabled.activeSelf then
        disabled:SetActive(false)
    end
    ui.VisualInitialized = true
    -- 每个副本仅首次记录；指针或动画再次改变显隐时只校正美术，不逐帧刷日志。
    if not ui.VisualResetLogged and IsDebug and ENABLE_DEBUG_LOG then
        ui.VisualResetLogged = true
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，副本美术Normal复位，原状态=" .. tostring(previousState)
            .. "，原Normal=" .. tostring(normalVisible) .. "，原Press=" .. tostring(pressVisible)
            .. "，原Select=" .. tostring(selectedVisible) .. "，原Disable=" .. tostring(disabledVisible)
            .. "，原因=" .. reason .. "；仅副本美术，正式点击门禁保留")
    end
end

function XBuffScript7100529:CreateFlashUi()
    -- 热更沿用Buff实例，资源或槽位变化时重建自己的覆盖副本。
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
    local ui, root, staging
    local ok, reason = pcall(function()
        local fight = self._proxy.Level.Fight
        if not fight or not fight.UiManager then
            return
        end
        local node, sourceRoot = self:FindCustomFlashButtonSource(fight)
        if UObjIsNil(sourceRoot) then
            return
        end

        local sourceTransform = sourceRoot.transform
        local sourceParent = sourceTransform.parent
        -- 在未激活的临时父节点下复制，避免克隆已激活的源按钮时，出现音先于静音设置触发。
        staging = CS.UnityEngine.GameObject("CommanderFlash529_准备")
        staging:SetActive(false)
        root = Instantiate(sourceRoot, staging.transform, false)
        root:SetActive(false)
        local sounds = root:GetComponentsInChildren(typeof(ExecuteSound), true)
        for i = 0, sounds.Length - 1 do
            local sound = sounds[i]
            if not UObjIsNil(sound) and (sound.CueId == EXECUTE_OPEN_CUE or sound.CueId == EXECUTE_CLICK_CUE) then
                sound.enabled = false
            end
        end
        -- 物理按键只经源按钮绑定投递；副本保留键位提示，避免复制的增强输入再次发送Down。
        local inputBindings = root:GetComponentsInChildren(typeof(CS.EnhancedInput.XEnhancedInputUiBinding), true)
        for i = 0, inputBindings.Length - 1 do
            if not UObjIsNil(inputBindings[i]) then
                inputBindings[i].ShowOnly = true
            end
        end
        root.name = "CommanderFlash529_" .. tostring(self._uuid)
        local rect = root.transform
        rect:SetParent(sourceParent, false)
        rect.anchorMin, rect.anchorMax, rect.pivot = sourceTransform.anchorMin, sourceTransform.anchorMax, sourceTransform.pivot
        rect.anchoredPosition, rect.sizeDelta = sourceTransform.anchoredPosition, sourceTransform.sizeDelta
        rect.localScale, rect.localRotation = sourceTransform.localScale, sourceTransform.localRotation

        local button = root:GetComponentInChildren(typeof(XUiWidget), true)
        if UObjIsNil(button) then
            button = root:AddComponent(typeof(XUiWidget))
        end
        assert(not UObjIsNil(button), "现版斩杀按钮缺少XUiWidget")
        button:RemoveAllListeners()
        local engineButton = root:GetComponentInChildren(typeof(XUiButtonExt), true)
        if not UObjIsNil(engineButton) then
            -- 只关闭副本的Selectable染暗，CanvasGroup仍按正式预检决定是否允许点击。
            engineButton.transition = CS.UnityEngine.UI.Selectable.Transition.None
            local graphic = engineButton.targetGraphic
            if not UObjIsNil(graphic) then
                local colors = engineButton.colors
                graphic.canvasRenderer:SetColor(colors.normalColor * colors.colorMultiplier)
            end
            pcall(function()
                engineButton.onClick:RemoveAllListeners()
            end)
        end

        local group = root:GetComponent(typeof(CanvasGroup))
        if UObjIsNil(group) then
            group = root:AddComponent(typeof(CanvasGroup))
        end
        local sourceGroup = sourceRoot:GetComponent(typeof(CanvasGroup))
        if UObjIsNil(sourceGroup) then
            sourceGroup = sourceRoot:AddComponent(typeof(CanvasGroup))
        end
        assert(not UObjIsNil(group) and not UObjIsNil(sourceGroup), "现版斩杀按钮CanvasGroup创建失败")

        -- 只缓存覆盖副本的图标渲染器，脉冲不参与布局、输入或原生按钮渲染。
        local pulseIcon = rect:Find(FLASH_UI_ICON_PATH)
        ui = {
            VisualButton = engineButton,
            PulseRenderer = not UObjIsNil(pulseIcon) and pulseIcon:GetComponent(typeof(CanvasRenderer)) or nil,
            root = root,
            clone = root,
            node = node,
            sourceRoot = sourceRoot,
            sourceGroup = sourceGroup,
            button = button,
            revision = SCRIPT_REVISION,
            group = group,
            fight = fight,
            sourceHidden = false,
            sourceRenderers = {},
            sourceRendererCount = 0,
        }
        self:ResetFlashButtonVisual(ui, "首次复制，显示前复位")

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
        ui.render = function()
            local rendered, renderError = pcall(self.RenderFlashUi, self)
            if not rendered then
                Error("[7100529] 一闪UI渲染失败：" .. tostring(renderError))
            end
        end
        preWillRenderCanvases("+", ui.render)
        ui.renderRegistered = true
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色="
                    .. tostring(self._uuid)
                    .. "，恢复现版自定义200按钮覆盖，修订="
                    .. SCRIPT_REVISION
                    .. "，源="
                    .. tostring(sourceRoot.name)
                    .. "，槽位="
                    .. tostring(sourceParent.name)
                    .. "，首闪与连闪使用原生200按钮美术")
        end
    end)
    if not UObjIsNil(staging) then
        if not UObjIsNil(root) and root.transform.parent == staging.transform then
            root = nil
        end
        Destroy(staging)
    end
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
            local logReason = "现版CustomButtonId=2的UiMainLineExecute实例尚未生成，等待下次检查"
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

-- 先验证正式输入和词缀组。回退普通组期间仍可预检，确定一闪可放后才切回词缀组。
---@return boolean, string|nil, number|nil
function XBuffScript7100529:CheckFlashUiInput()
    local ui = self._flashUi
    local fight = ui and ui.fight
    local input = fight and fight.InputManager
    if not input or not fight.ShouldUpdateLevel or not input.InputEnabled then
        return false, "战斗暂停或输入未启用"
    end
    local keyId = FlashOperationKey
    if not input:CheckOperationEnabled(keyId) then
        return false, "正式自定义交互键200被屏蔽"
    end
    local owner = self._proxy.Level:GetActor(self._uuid)
    local handler = owner and owner.InputHandleComponent
    local key = handler and handler:GetOperationKey(keyId)
    if not key then
        return false, "正式自定义交互键200未就绪"
    end
    local groupId = self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.InteractButton1)
    if groupId ~= FLASH_SKILL_GROUP and groupId ~= NATIVE_EXECUTION_SKILL_GROUP then
        return false, "自定义交互键200由其他技能组使用"
    end
    if groupId == NATIVE_EXECUTION_SKILL_GROUP and key.IsDown then
        return false, "普通处决按键尚未松开"
    end
    if not self._proxy:CheckSkillGroupEnable(self._uuid, FLASH_SKILL_GROUP) then
        return false, "一闪技能组700009未就绪"
    end
    return true, nil, groupId
end

-- 只归还本词缀仍占用的200；失败后按既有重试间隔重试，不覆盖其他技能组。
---@param reason string
function XBuffScript7100529:TryRestoreNativeExecution(reason)
    if not self._nativeRecoveryPending or self:IsNativeExecutionBlocked() then
        return
    end
    if not self._proxy:CheckNpc(self._uuid) then
        self._nativeRecoveryPending = false
        return
    end
    local now = self:Now()
    if self._nativeRecoveryAt and now < self._nativeRecoveryAt then
        return
    end
    self._nativeRecoveryAt = now + UI_RETRY_INTERVAL
    local ok, err = pcall(self.ReturnNativeExecutionInput, self, reason)
    local groupOk, groupId = pcall(self._proxy.GetSkillGroupByOperationKeyOptimise,
        self._proxy, self._uuid, ENpcOperationKey.InteractButton1)
    if ok and groupOk and groupId ~= FLASH_SKILL_GROUP then
        self._nativeRecoveryPending, self._nativeRecoveryAt, self._nativeRecoveryError = false, nil, false
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，原生入口归还已确认，按键=200，当前技能组="
                .. tostring(groupId) .. "，原因=" .. tostring(reason))
        end
    else
        local errorReason = tostring(not ok and err or not groupOk and groupId or "200仍由700009占用")
        if self._nativeRecoveryError ~= errorReason then
            self._nativeRecoveryError = errorReason
            Error("7100529：角色=" .. tostring(self._uuid) .. "，原生入口归还暂未完成：" .. errorReason
                .. "；一闪已退出，原生美术已恢复，限频重试")
        end
    end
end

---@param reason string
---@param skillId number|nil
function XBuffScript7100529:ReturnNativeExecutionInput(reason, skillId)
    if not IsClient or self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.InteractButton1) ~= FLASH_SKILL_GROUP then
        return
    end
    self:ReleaseFlashUiInput(reason)
    self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.InteractButton1, NATIVE_EXECUTION_SKILL_GROUP)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，归还处决键200，原技能组=700009，目标技能组=700006，阶段技能=" .. tostring(skillId or 0) .. "，原因=" .. reason)
    end
end

function XBuffScript7100529:TraceNativeExecutionAvailability()
    if not IsDebug or not ENABLE_DEBUG_LOG then
        return
    end
    local now = self:Now()
    if self._nativeProbeAt and now < self._nativeProbeAt then
        return
    end
    self._nativeProbeAt = now + UI_RETRY_INTERVAL
    local current = self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.InteractButton1)
    local ready = self._proxy:CheckSkillGroupEnable(self._uuid, NATIVE_EXECUTION_SKILL_GROUP)
    if self._nativeProbeGroup == current and self._nativeProbeReady == ready then
        return
    end
    self._nativeProbeGroup, self._nativeProbeReady = current, ready
    Warning("7100529：角色=" .. tostring(self._uuid) .. "，普通处决入口，700006可用="
        .. tostring(ready) .. "，200当前技能组=" .. tostring(current))
end

function XBuffScript7100529:UpdateFlashUi()
    if not self:IsEnabled() then
        self:ReleaseFlashUi("主词缀或手操门禁结束")
        return
    end
    local buffId = self:GetFlashQualification()
    if buffId == 0 and not self:IsNativeExecutionBlocked() then
        self:ReleaseFlashUi("普通处决阶段，恢复原按钮")
        self._nextUiRetry = false
        self:TraceNativeExecutionAvailability()
        return
    end
    local selected = self:SelectFlashTarget()
    local active, pending = self._activeFlash, self._pendingGrant
    -- 目标可能已经退出可索敌列表，死亡回调仍在派发。已起手的批次交给斩杀结算和续接等待收尾。
    local waitingForFlash = active and not active.succeeded and not active.cancelled or pending ~= false and pending ~= nil
    if not selected and not waitingForFlash then
        self._pendingGrant = false
        if self._prepared then
            self:CancelPreparedSkill(self._prepared.skillId, "没有有效目标")
        end
        local reason = SEARCH_DISTANCE .. "米内没有有效目标"
        self:ClearFlashQualifications(reason)
        self:ReleaseFlashUi(reason)
        self:UpdateNativeExecutionBridge()
        self:RefreshFlashUiState("无有效目标，归还原生处决")
        return
    end
    self._nativeProbeAt, self._nativeProbeGroup, self._nativeProbeReady = nil, nil, nil
    self:CreateFlashUi()
    local ui = self._flashUi
    if not ui then
        self:ReleaseFlashCameraHint("一闪按钮暂未挂载")
        return
    end
    local state = self:GetFlashUiState()
    local skillId = buffId == CHAIN_BUFF and 7000120 or 7000119
    self:SyncFlashUiSource()
    if ui.pressed and (ui.upPending or state ~= ui.pressState) and self:Now() - ui.downAt >= UI_INPUT_SAMPLE_SECONDS then
        self:ReleaseFlashUiInput("短按已完成采样，或一闪已起手")
    end
    local sourceActive = not UObjIsNil(ui.sourceRoot) and ui.sourceRoot.activeInHierarchy
    ui.visible, ui.ready, ui.reason = false, false, nil
    if not sourceActive then
        ui.reason = "等待正式处决按钮占槽"
    elseif state == UI_BUSY or waitingForFlash then
        ui.reason = "一闪准备、执行或续接等待中，隐藏按钮并保持流程独占"
    else
        local inputReady, inputReason, groupId = self:CheckFlashUiInput()
        ui.reason = inputReason
        if inputReady and groupId == NATIVE_EXECUTION_SKILL_GROUP then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.InteractButton1, FLASH_SKILL_GROUP)
            groupId = self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.InteractButton1)
            if groupId == FLASH_SKILL_GROUP and IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，资格期间接管处决键200，技能=" .. skillId .. "，目标=" .. selected)
            end
        end
        if inputReady and groupId == FLASH_SKILL_GROUP then
            local owner = self._proxy.Level:GetActor(self._uuid)
            local skills = owner and owner.SkillComponentNew
            if skills then
                local exists, skill = skills:TryGetSkill(skillId)
                if exists and skill then
                    self._checkingFlashButton = true
                    ui.ready = skill:IsReady(nil)
                    self._checkingFlashButton = false
                end
            end
        end
    end
    -- 源槽位仍保持正式输入绑定；副本只在本阶段确实可以立即释放时显示。
    ui.visible = sourceActive and (state == UI_INITIAL or state == UI_CHAIN) and ui.ready == true
    if ui.lastState ~= state or ui.lastReady ~= ui.ready then
        -- 使用战斗时钟，与正式输入记录的按下时间同口径。
        ui.inputReadyAt = ui.ready and self._proxy:GetFightTime() or nil
        ui.rejectedOldPress = false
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
    if ui.ready then
        self:StartFlashCameraHint(skillId, selected)
    else
        self:ReleaseFlashCameraHint("一闪按钮暂不可用")
    end
    self:RenderFlashUi()
end


function XBuffScript7100529:SyncFlashUiSource()
    local ui = self._flashUi
    if not ui or UObjIsNil(ui.clone) then
        return
    end
    local sourceActive = not UObjIsNil(ui.sourceRoot) and ui.sourceRoot.activeInHierarchy
    local now = self:Now()
    if not sourceActive and (not self._nextUiRetry or now >= self._nextUiRetry) then
        self._nextUiRetry = now + UI_RETRY_INTERVAL
        local node, sourceRoot = self:FindCustomFlashButtonSource(ui.fight)
        if not UObjIsNil(sourceRoot) and sourceRoot.activeInHierarchy and sourceRoot ~= ui.sourceRoot then
            SetNativeUiEffectsHidden(ui, false)
            local sourceGroup = sourceRoot:GetComponent(typeof(CanvasGroup))
            if UObjIsNil(sourceGroup) then
                sourceGroup = sourceRoot:AddComponent(typeof(CanvasGroup))
            end
            ui.node, ui.sourceRoot, ui.sourceGroup = node, sourceRoot, sourceGroup
            ui.sourceHidden, ui.sourceRenderers, ui.sourceRendererCount = false, nil, 0
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，重新绑定现版斩杀源按钮=" .. tostring(sourceRoot.name))
            end
        end
    end
    if UObjIsNil(ui.sourceRoot) or not ui.sourceRoot.activeInHierarchy then
        return
    end
    local sourceTransform = ui.sourceRoot.transform
    local cloneTransform = ui.clone.transform
    if cloneTransform.parent ~= sourceTransform.parent then
        cloneTransform:SetParent(sourceTransform.parent, false)
    end
    cloneTransform.anchorMin, cloneTransform.anchorMax, cloneTransform.pivot = sourceTransform.anchorMin, sourceTransform.anchorMax, sourceTransform.pivot
    cloneTransform.anchoredPosition, cloneTransform.sizeDelta = sourceTransform.anchoredPosition, sourceTransform.sizeDelta
    cloneTransform.localScale, cloneTransform.localRotation = sourceTransform.localScale, sourceTransform.localRotation
end

-- 用现有图标的渲染染色做脉冲，避免修改网格顶点色或添加美术节点。
---@param ui table
---@param clickable boolean
---@param state number
function XBuffScript7100529:UpdateFlashButtonPulse(ui, clickable, state)
    local renderer = ui.PulseRenderer
    if UObjIsNil(renderer) then
        return
    end
    local previousState = ui.PulseState
    if not clickable then
        if previousState then
            renderer:SetColor(ui.PulseBaseColor)
            ui.PulseState = nil
        end
        return
    end

    local now = Time.unscaledTime
    if previousState ~= state then
        -- 首次进入可点状态时立刻提亮。若直接切到下一阶段，沿用脉冲前的原色。
        if not previousState then
            local baseColor = renderer:GetColor()
            local highlightColor = Color.yellow
            highlightColor.a = baseColor.a
            ui.PulseBaseColor, ui.PulseHighlightColor = baseColor, Lerp(baseColor, highlightColor, FLASH_UI_PULSE_STRENGTH)
        end
        ui.PulseState, ui.PulseStartedAt = state, now
        if IsDebug and ENABLE_DEBUG_LOG then
            Debug("7100529：角色=" .. tostring(self._uuid) .. "，技能=" .. (state == UI_CHAIN and 7000120 or 7000119) .. "，一闪按钮可点击，播放高亮脉冲")
        end
    elseif ui.PulseSampledAt == now then
        -- 战斗更新和画布回调可能在同一帧调用两次。
        return
    end
    ui.PulseSampledAt = now
    local strength = (1 + cos((now - ui.PulseStartedAt) * FLASH_UI_PULSE_FREQUENCY)) * 0.5
    renderer:SetColor(Lerp(ui.PulseBaseColor, ui.PulseHighlightColor, strength))
end

function XBuffScript7100529:RenderFlashUi()
    local ui = self._flashUi
    if not ui or ui.revision ~= SCRIPT_REVISION then
        return
    end
    self:SyncFlashUiSource()
    if UObjIsNil(ui.root) or UObjIsNil(ui.clone) or UObjIsNil(ui.button) or UObjIsNil(ui.group) then
        self:ReleaseFlashUi("现版按钮覆盖副本已销毁，保留资格并等待重新绑定")
        return
    end
    local state = self:GetFlashUiState()
    local buffId = self:GetFlashQualification()
    local sourceActive = not UObjIsNil(ui.sourceRoot) and ui.sourceRoot.activeInHierarchy
    local flowActive = self:IsNativeExecutionBlocked()
    local visible = sourceActive and buffId ~= 0 and flowActive
        and (state == UI_INITIAL or state == UI_CHAIN) and ui.lastState == state and ui.ready == true
    local clickable = visible
    -- 全流程遮住原生美术，词缀按钮隐藏时也不放出普通入口；源键盘/手柄绑定保持原样。
    SetNativeUiEffectsHidden(ui, flowActive == true)
    ui.visible = visible == true
    ui.group.interactable, ui.group.blocksRaycasts = clickable == true, visible == true
    ui.clone:SetActive(visible == true)
    if ui.lastRenderedVisible ~= visible or ui.lastRenderedFlowActive ~= flowActive then
        ui.lastRenderedVisible, ui.lastRenderedFlowActive = visible, flowActive
        if IsDebug and ENABLE_DEBUG_LOG then
            local run = self._activeFlash or self._prepared or self._pendingGrant and self._pendingGrant.run
            Warning("7100529：角色=" .. tostring(self._uuid) .. "，一闪按钮最终显隐，技能="
                .. tostring(buffId == CHAIN_BUFF and 7000120 or 7000119) .. "，目标=" .. tostring(run and run.targetUUID or 0)
                .. "，状态=" .. tostring(state) .. "，显示=" .. tostring(visible)
                .. "，流程独占=" .. tostring(flowActive) .. "，正式预检=" .. tostring(ui.ready))
        end
    end
    if visible then
        self:ResetFlashButtonVisual(ui, "显示期间保持正常美术")
    end
    self:UpdateFlashButtonPulse(ui, clickable == true, state)
    if not visible then
        return
    end
    ui.root.transform:SetAsLastSibling()
    -- 保留原生底板、图标的透明度和子节点显隐，并沿用原有按钮动画。
    local buttonGroup = ui.button:GetComponent(typeof(CanvasGroup))
    if not UObjIsNil(buttonGroup) then
        buttonGroup.interactable, buttonGroup.blocksRaycasts = clickable == true, true
    end
    -- 仅在显示状态变化时采样，记录现版源按钮与覆盖副本坐标，定位槽位和缩放。
    if IsDebug and (ui.lastVisualState ~= state or ui.lastVisualReady ~= ui.ready or ui.lastVisualStatus ~= ui.lastStatus) then
        ui.lastVisualState, ui.lastVisualReady, ui.lastVisualStatus = state, ui.ready, ui.lastStatus
        local ok, reason = pcall(function()
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色="
                        .. tostring(self._uuid)
                        .. "，"
                        .. "一闪UI画面采样，状态="
                        .. state
                        .. "，技能="
                        .. (state == UI_CHAIN and 7000120 or 7000119)
                        .. "，现版源按钮位置="
                        .. tostring(ui.sourceRoot.transform.position)
                        .. "，覆盖按钮位置="
                        .. tostring(ui.button.transform.position)
                        .. "，现版源按钮缩放="
                        .. tostring(ui.sourceRoot.transform.localScale)
                        .. "，覆盖根缩放="
                        .. tostring(ui.root.transform.localScale)
                        .. "，已屏蔽源按钮渲染器数量="
                        .. tostring(ui.sourceRenderers and (ui.sourceRendererCount or #ui.sourceRenderers) or 0))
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
    ui.pointerPressForReadyAt = ui.inputReadyAt
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色="
                .. tostring(self._uuid)
                .. "，"
                .. "一闪按钮按下，状态="
                .. ui.pressState
                .. "，技能="
                .. (ui.pressState == UI_CHAIN and 7000120 or 7000119)
                .. "，按键=200，提交正式UI指针Down，目标="
                .. tostring(self:SelectFlashTarget()))
    end
    local ok, err = pcall(function()
        -- XLua检查的是C#枚举类型，不能传XDlcFightEnum里的同值Lua数字。
        ui.fight.InputManager:OperateFromUiPointer(FlashOperationKey, Down, false)
    end)
    if ok then
        local played, soundError = pcall(self._proxy.PlaySound, self._proxy, EXECUTE_CLICK_CUE)
        if not played then
            Error("7100529 一闪按钮点击音播放失败，角色=" .. tostring(self._uuid) .. "，原因=" .. tostring(soundError))
        end
    else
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
        ui.fight.InputManager:OperateFromUiPointer(FlashOperationKey, Up, false)
    end)
    if not ok then
        Error("7100529 UI 抬起提交失败，角色=" .. tostring(self._uuid) .. "，原因=" .. tostring(err))
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "一闪按钮抬起，按键=200，提交正式UI指针Up，结果=" .. tostring(ok) .. "，原因=" .. tostring(reason) .. "，异常=" .. tostring(err))
    end
end

---@param reason string
function XBuffScript7100529:ReleaseFlashUi(reason)
    -- 镜头或输入回收失败也必须继续恢复原按钮和销毁本词缀美术。
    local function Cleanup(name, callback)
        local ok, err = pcall(callback)
        if not ok then
            Error("7100529 UI 回收失败，角色=" .. tostring(self._uuid) .. "，步骤=" .. name .. "，原因=" .. tostring(err))
        end
    end
    Cleanup("镜头提示", function() self:ReleaseFlashCameraHint(reason) end)
    local ui = self._flashUi
    if not ui then
        return
    end
    Cleanup("配对输入", function() self:ReleaseFlashUiInput(reason) end)
    self._flashUi = false
    if ui.renderRegistered then
        Cleanup("渲染订阅", function()
            preWillRenderCanvases("-", ui.render)
        end)
    end
    Cleanup("按钮监听", function()
        if not UObjIsNil(ui.button) then
            ui.button:RemoveAllListeners()
        end
        if not UObjIsNil(ui.clone) then
            local engineButton = ui.clone:GetComponentInChildren(typeof(XUiButtonExt), true)
            if not UObjIsNil(engineButton) then
                engineButton.onClick:RemoveAllListeners()
            end
        end
    end)
    Cleanup("现版源按钮显隐", function()
        SetNativeUiEffectsHidden(ui, false)
    end)
    Cleanup("美术副本", function()
        if UObjIsNil(ui.root) then
            return
        end
        ui.root:SetActive(false)
        Destroy(ui.root)
    end)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "回收现版自定义200按钮覆盖及配对输入，恢复源按钮状态，原因=" .. tostring(reason))
    end
end

-- 角色自动投技在AbortAction之前读取此门禁；普通已起手的投技链仍可正常完成。
---@return boolean
function XBuffScript7100529:IsNativeExecutionBlocked()
    if not self:IsEnabled() then
        return false
    end
    -- 独占由本轮流程决定，不依赖按钮显示；首闪资格未发的等待段也不放开原生入口。
    if self:HasNativeFlashStage() or self._prepared or self._pendingGrant or self._grantTransition then
        return true
    end
    local active = self._activeFlash
    return active ~= nil and active ~= false and not active.succeeded and not active.cancelled
end

---@return boolean
function XBuffScript7100529:HasNewFlashPress()
    local ui = self._flashUi
    if not ui or not ui.ready or not ui.inputReadyAt or ui.lastState ~= self:GetFlashUiState() then
        return false
    end
    if ui.pressed and ui.pressState == ui.lastState and ui.pointerPressForReadyAt == ui.inputReadyAt then
        return true
    end
    -- 键盘、手柄和原生按钮都走正式输入采样。补发旧事件不会改写这次物理按下的时间。
    local held, duration = self._proxy:IsKeyHold(ENpcOperationKey.InteractButton1)
    local accepted = held and self._proxy:GetFightTime() - duration > ui.inputReadyAt
    if accepted and IsDebug and ENABLE_DEBUG_LOG and ui.keyboardPressLoggedForReadyAt ~= ui.inputReadyAt then
        ui.keyboardPressLoggedForReadyAt = ui.inputReadyAt
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，键盘/手柄正式按下通过，按键=200，技能=" .. (ui.lastState == UI_CHAIN and 7000120 or 7000119) .. "，目标=" .. tostring(self:SelectFlashTarget()) .. "，原生绑定投递，本阶段首次新按下")
    end
    return accepted
end

---@return boolean
function XBuffScript7100529:HasNativeFlashStage()
    return self:GetFlashQualification() ~= 0
end

---@return number
function XBuffScript7100529:GetFlashQualification()
    if self:IsQualificationActive(CHAIN_BUFF) then
        return CHAIN_BUFF
    end
    if self:IsQualificationActive(INITIAL_BUFF) then
        return INITIAL_BUFF
    end
    return 0
end

---@param buffId number
---@return boolean
function XBuffScript7100529:IsQualificationActive(buffId)
    local expiresAt = self._qualificationUntil and self._qualificationUntil[buffId]
    -- 本地没有确认过本轮资格，或已撤回，都不能凭引擎Kind残留继续独占。
    if not expiresAt or expiresAt <= 0 then
        return false
    end
    local now = self:Now()
    local holding = self._qualificationHoldUntil and now < self._qualificationHoldUntil
    if not holding and now >= expiresAt then
        return false
    end
    return self._proxy:CheckBuffByKind(self._uuid, buffId)
end

---@param buffId number|nil
---@param duration number|nil
function XBuffScript7100529:RefreshQualificationLifetime(buffId, duration)
    self._qualificationUntil = self._qualificationUntil or {}
    -- 0表示本实例已经结束该阶段；不能清成nil，让残留Kind绕过到期校验重新占用按钮。
    self._qualificationUntil[INITIAL_BUFF], self._qualificationUntil[CHAIN_BUFF] = 0, 0
    if buffId and duration and duration > 0 then
        self._qualificationUntil[buffId] = self:Now() + duration
    end
end

---@param reason string
function XBuffScript7100529:ClearFlashQualifications(reason)
    local run = self._activeFlash or self._prepared or self._pendingGrant and self._pendingGrant.run
    -- 先结束本地流程，之后任何引擎移除异常都不能把旧阶段重新认成有效。
    self._qualificationHoldUntil = false
    self:RefreshQualificationLifetime(nil, nil)
    self._flowSerial = self._flowSerial + 1
    if self._activeFlash then
        self._activeFlash.stopChain, self._activeFlash.cancelled = true, true
    end
    self._prepared, self._activeFlash, self._pendingGrant, self._grantTransition = false, false, false, false
    self._qualificationGrantSeen = false
    self._nativeRecoveryPending, self._nativeRecoveryAt = true, nil
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，本地资格已撤回，技能="
            .. tostring(run and run.skillId or 0) .. "，目标=" .. tostring(run and run.targetUUID or 0)
            .. "，恢复原生斩杀入口，原因=" .. tostring(reason))
    end
    -- UI恢复、退组、两项Buff移除分别保护，不因一处失败跳过后续收尾。
    local uiOk, uiError = pcall(self.ReleaseFlashUi, self, reason)
    if not uiOk then
        Error("7100529：角色=" .. tostring(self._uuid) .. "，恢复原生按钮失败：" .. tostring(uiError))
    end
    self:TryRestoreNativeExecution(reason)
    if self._proxy:CheckNpc(self._uuid) then
        for index = 1, 2 do
            local buffId = index == 1 and INITIAL_BUFF or CHAIN_BUFF
            local ok, err = pcall(self._proxy.RemoveBuff, self._proxy, self._uuid, buffId)
            if not ok then
                Error("7100529：角色=" .. tostring(self._uuid) .. "，移除资格异常，Buff=" .. tostring(buffId)
                    .. "，原因=" .. tostring(err) .. "；本地已失效，不再屏蔽原生入口")
            end
        end
    end
    local bridgeOk, bridgeError = pcall(self.UpdateNativeExecutionBridge, self)
    if not bridgeOk then
        Error("7100529：角色=" .. tostring(self._uuid) .. "，恢复原生拦截回调失败：" .. tostring(bridgeError))
    end
    self:RefreshFlashUiState("资格已撤回，原生入口恢复不依赖Buff移除结果")
end

function XBuffScript7100529:ExpireQualifications()
    local lifetimes = self._qualificationUntil
    if not lifetimes then
        return
    end
    local now = self:Now()
    if self._qualificationHoldUntil then
        if now >= self._qualificationHoldUntil then
            if self._prepared then
                self:CancelPreparedSkill(self._prepared.skillId, "一闪资格占槽超时")
            end
            if self._activeFlash then
                self._activeFlash.stopChain = true
            end
            self._pendingGrant = false
            self:ClearFlashQualifications("一闪资格占槽超时")
            self:ReleaseFlashUi("一闪资格占槽超时")
        end
        return
    end
    local pending = self._pendingGrant
    if pending and now >= pending.readyAt + EXECUTION_TIMEOUT then
        self:ClearFlashQualifications("待发资格超时")
        return
    end
    local initialUntil, chainUntil = lifetimes[INITIAL_BUFF], lifetimes[CHAIN_BUFF]
    if (initialUntil and initialUntil > 0 and now >= initialUntil)
        or (chainUntil and chainUntil > 0 and now >= chainUntil) then
        self:ClearFlashQualifications("阶段资格到期")
    end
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

---@return number|nil @范围内最优目标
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
    return selectedUuid ~= 0 and selectedUuid or nil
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
    elseif not self:IsQualificationActive(config.buffId) then
        reason = "缺少阶段资格" .. config.buffId
    elseif config.stage == "initial" and self:IsQualificationActive(CHAIN_BUFF) then
        reason = "连闪资格存在，首次阶段不得抢占"
    end
    local targetId = reason == "" and self:SelectFlashTarget() or nil
    if reason == "" and not targetId then
        reason = SEARCH_DISTANCE .. "米内没有有效敌人"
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
    -- 资格窗口已由玩家使用，仅延长引擎标记以保持正式槽位。下一次资格重新计时。
    self._qualificationHoldUntil = self._prepared.preparedAt + QUALIFICATION_HOLD_LIMIT
    self._proxy:ChangeBuffTimeByTemplateIdOptimise(config.buffId, QUALIFICATION_HOLD_LIMIT, EBuffModifyType.Value, EBuffValueRefType.BornTime)
    self:ReleaseFlashCameraHint("玩家已按下一闪，正式请求已冻结")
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
    self._qualificationHoldUntil = false
    self:RefreshFlashUiState("取消准备，保留阶段资格的原到期时间")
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

-- Buff与正式Skill共用原有部位解析；保留原锁定部位和部位筛选顺序，不另行索敌。
---@param targetUUID number
---@return number|nil
function XBuffScript7100529:GetFlashSearchTarget(targetUUID)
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

-- 资格真实生效后的一次性硬锁；复用正式Skill的目标部位解析，不重新按镜头索敌。
---@param skillId number
---@param targetUUID number
function XBuffScript7100529:LockFlashQualificationTarget(skillId, targetUUID)
    if not IsClient then
        return
    end
    local searchTargetId = self:GetFlashSearchTarget(targetUUID)
    if not searchTargetId then
        Error("[一闪529锁定] 资格设锁失败，角色=" .. tostring(self._uuid) .. "，技能=" .. skillId .. "，目标=" .. targetUUID .. "，原因=选定敌人没有有效搜索部位")
        return
    end
    local proxy = self._proxy
    proxy:SetHardLock(self._uuid, searchTargetId)
    if IsDebug and ENABLE_DEBUG_LOG then
        local _, lockedNpcUUID = proxy:GetLockTarget()
        Debug("[一闪529锁定] 资格开放，首次硬锁请求已发送，角色=" .. tostring(self._uuid) .. "，技能=" .. skillId .. "，候选目标=" .. targetUUID .. "，搜索部位=" .. searchTargetId .. "，当前生效目标=" .. lockedNpcUUID .. "；本窗口不再追锁")
    end
end

-- 仅在按钮正式预检成功时施加拉近；候选记录不写入公共镜头或原生锁定目标。
---@param skillId number
---@param targetId number
function XBuffScript7100529:StartFlashCameraHint(skillId, targetId)
    local oldTarget = self._flashCameraHintTarget or 0
    if not IsClient or oldTarget == targetId and self._flashCameraHintSkillId == skillId then
        return
    end
    self._flashCameraHintTarget = targetId
    self._flashCameraHintSkillId = skillId
    local proxy = self._proxy
    if oldTarget == 0 then
        proxy:ApplyMagic(self._uuid, self._uuid, FLASH_FOV_BUFF, 1)
        if not proxy:CheckBuffByKind(self._uuid, FLASH_FOV_BUFF) then
            Error("[一闪529镜头] 拉近施加失败，角色=" .. tostring(self._uuid) .. "，技能=" .. skillId .. "，候选目标=" .. targetId .. "，效果=" .. FLASH_FOV_BUFF)
            return
        end
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Debug("[一闪529镜头] 按键可用，仅拉近，原生锁定管理目标，角色=" .. tostring(self._uuid) .. "，技能=" .. skillId .. "，候选目标=" .. targetId .. "，效果=" .. FLASH_FOV_BUFF)
    end
end

---@param reason string
function XBuffScript7100529:ReleaseFlashCameraHint(reason)
    local targetId = self._flashCameraHintTarget or 0
    if targetId == 0 then
        return
    end
    local skillId = self._flashCameraHintSkillId
    self._flashCameraHintTarget = 0
    self._flashCameraHintSkillId = 0
    local proxy = self._proxy
    if proxy:CheckNpc(self._uuid) then
        proxy:RemoveBuff(self._uuid, FLASH_FOV_BUFF)
    end
    if IsDebug and ENABLE_DEBUG_LOG then
        Debug("[一闪529镜头] 退出拉近，不修改原生镜头目标，角色=" .. tostring(self._uuid) .. "，技能=" .. skillId .. "，候选目标=" .. targetId .. "，原因=" .. reason)
    end
end

-- 正式命中包含批次，不能用Magic同号或动作当前目标猜测命中。
-- 仅返回两套正式词缀技能的普通伤害，未知技能不能冒认；不改变原生7100114斩杀。
---@param skillId number
---@return number
function XBuffScript7100529:GetFlashDamageMagic(skillId)
    if skillId == 7000119 then return 7100113 end
    if skillId == 7000120 then return 7100624 end
    return 0
end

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
    -- 【伤害结果诊断开始】实际伤害已经发生时，区分ID、目标、批次和伤害前快照的拒绝原因。
    if IsDebug and ENABLE_DEBUG_LOG and self._activeFlash then
        local diagnosticRun = self._activeFlash
        local reason = "通过真实命中来源筛选"
        if not run then
            reason = "伤害动作或批次未找到本地记录"
        elseif not run.isFlash or run ~= diagnosticRun then
            reason = "实际伤害不是当前词缀一闪批次"
        elseif run.cancelled or run.exited or run.flowSerial ~= self._flowSerial then
            reason = "实际伤害到达时本轮已取消、退出或失效"
        elseif args.MagicId ~= self:GetFlashDamageMagic(run.skillId) then
            reason = "实际伤害ID与本刀伤害ID不一致"
        elseif args.TargetId ~= run.targetUUID then
            reason = "实际命中目标与本刀结算目标不一致"
        elseif not run.latestHit then
            reason = "实际伤害已到达，但伤害前命中记录缺失"
        elseif run.latestHit.confirmed then
            reason = "本次命中已经确认，重复伤害结果不重复认领"
        end
        local diagnosticKey = tostring(diagnosticRun.flowSerial) .. ":" .. tostring(args.MagicId) .. ":" .. tostring(args.TargetId)
            .. ":" .. tostring(args.SkillActionId) .. ":" .. tostring(args.SkillActionCastId) .. ":" .. reason
        if self._flashDamageDiagnostic ~= diagnosticKey then
            self._flashDamageDiagnostic = diagnosticKey
            Warning("7100529【伤害结果诊断】：角色=" .. tostring(self._uuid) .. "，技能=" .. tostring(diagnosticRun.skillId)
                .. "，预期伤害=" .. tostring(self:GetFlashDamageMagic(diagnosticRun.skillId)) .. "，实际伤害=" .. tostring(args.MagicId)
                .. "，起手目标=" .. tostring(diagnosticRun.startTargetUUID or diagnosticRun.targetUUID)
                .. "，结算目标=" .. tostring(diagnosticRun.targetUUID) .. "，实际目标=" .. tostring(args.TargetId)
                .. "，预期动作=" .. tostring(diagnosticRun.actionId) .. "，实际动作=" .. tostring(args.SkillActionId)
                .. "，预期批次=" .. tostring(diagnosticRun.castId) .. "，实际批次=" .. tostring(args.SkillActionCastId)
                .. "，物理伤害=" .. tostring(args.PhysicalDamage) .. "，元素伤害=" .. tostring(args.ElementDamage) .. "，结论=" .. reason)
        end
    end
    -- 【伤害结果诊断结束】
    if not run or not run.isFlash or not run.hasHitTarget or run.cancelled or run.exited or run.flowSerial ~= self._flowSerial or args.MagicId ~= self:GetFlashDamageMagic(run.skillId) or args.TargetId ~= run.targetUUID then
        return
    end
    local hit = run.latestHit
    if not hit or hit.confirmed or hit.targetUUID ~= args.TargetId or hit.magicId ~= args.MagicId
        or hit.sourceActionId ~= args.SkillActionId or hit.sourceCastId ~= args.SkillActionCastId then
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
    end
    -- 正式DamageV3先扣血、发NpcDamage，再处理生命死亡。
    -- 本刀正式伤害把已登记目标打至0血，也可续接528，不再要求命中前破韧。
    -- 此处只登记死亡候选；仍由真实死亡及同一伤害Magic确认，不重复NpcDie或额外取奖。
    if self._proxy:GetNpcAttribValueOptimise(args.TargetId, 0) <= 0 then
        run.executionRequested, run.executionRequestedAt, run.naturalExecution = true, self:Now(), true
        self._deathCandidates[args.TargetId] = { run = run, magicId = self:GetFlashDamageMagic(run.skillId), executeType = "一闪斩杀", sourceActionId = run.actionId, sourceCastId = run.castId, time = self:Now() }
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：本刀正式生命伤害致死，登记词缀一闪成功候选，角色=" .. tostring(self._uuid)
                .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. tostring(run.actionId) .. "，批次=" .. tostring(run.castId)
                .. "，目标=" .. tostring(args.TargetId) .. "，伤害Magic=" .. tostring(args.MagicId)
                .. "，命中前破韧=" .. tostring(hit.beforeBroken) .. "；等待真实死亡确认后续接7100528，不重复斩杀")
        end
        -- 其他回调可能让真实死亡先于完整Damage到达；命中证据补齐后确认，不凭伤害前快照提前授奖。
        local death = self._deaths[args.TargetId]
        if death and death.killerUUID == self._uuid and death.magicId == self:GetFlashDamageMagic(run.skillId) then
            self:ConfirmExecution(args.TargetId, run, "一闪斩杀")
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
    -- 【削韧诊断开始】保留实际削韧与破韧状态，明确为什么没有设置本轮斩杀资格。
    if IsDebug and ENABLE_DEBUG_LOG and self._activeFlash then
        local diagnosticRun = self._activeFlash
        local reason = "通过削韧来源筛选"
        if not run then
            reason = "削韧动作或批次未找到本地记录"
        elseif not run.isFlash or run ~= diagnosticRun then
            reason = "实际削韧不是当前词缀一闪批次"
        elseif run.cancelled or run.exited or run.flowSerial ~= self._flowSerial then
            reason = "削韧到达时本轮已取消、退出或失效"
        elseif args.MagicId ~= self:GetFlashDamageMagic(run.skillId) then
            reason = "实际削韧伤害ID与本刀伤害ID不一致"
        elseif args.TargetId ~= run.targetUUID then
            reason = "实际削韧目标与本刀结算目标不一致"
        elseif not run.latestHit then
            reason = "实际削韧已到达，但伤害前命中记录缺失"
        end
        local diagnosticKey = tostring(diagnosticRun.flowSerial) .. ":" .. tostring(args.MagicId) .. ":" .. tostring(args.TargetId)
            .. ":" .. tostring(args.SkillActionId) .. ":" .. tostring(args.SkillActionCastId) .. ":" .. reason
        if self._flashBreakDiagnostic ~= diagnosticKey then
            self._flashBreakDiagnostic = diagnosticKey
            local gauge = -1
            local isBroken = false
            if args.TargetId > 0 and self._proxy:CheckNpc(args.TargetId) then
                gauge = self._proxy:GetNpcBreakGauge(args.TargetId)
                isBroken = self._proxy:GetNpcInBrokenState(args.TargetId)
            end
            Warning("7100529【削韧诊断】：角色=" .. tostring(self._uuid) .. "，技能=" .. tostring(diagnosticRun.skillId)
                .. "，预期伤害=" .. tostring(self:GetFlashDamageMagic(diagnosticRun.skillId)) .. "，实际伤害=" .. tostring(args.MagicId)
                .. "，起手目标=" .. tostring(diagnosticRun.startTargetUUID or diagnosticRun.targetUUID)
                .. "，结算目标=" .. tostring(diagnosticRun.targetUUID) .. "，实际目标=" .. tostring(args.TargetId)
                .. "，预期动作=" .. tostring(diagnosticRun.actionId) .. "，实际动作=" .. tostring(args.SkillActionId)
                .. "，预期批次=" .. tostring(diagnosticRun.castId) .. "，实际批次=" .. tostring(args.SkillActionCastId)
                .. "，本击削韧=" .. tostring(args.BreakValue) .. "，弱点剩余=" .. tostring(gauge) .. "，当前破韧=" .. tostring(isBroken) .. "，结论=" .. reason)
        end
    end
    -- 【削韧诊断结束】
    if not run or not run.isFlash or not run.hasHitTarget or run.cancelled or run.exited or run.flowSerial ~= self._flowSerial or args.MagicId ~= self:GetFlashDamageMagic(run.skillId) or args.TargetId ~= run.targetUUID then
        return
    end
    local hit = run.latestHit
    if not hit or hit.breakConfirmed or hit.targetUUID ~= args.TargetId or hit.magicId ~= args.MagicId
        or hit.sourceActionId ~= args.SkillActionId or hit.sourceCastId ~= args.SkillActionCastId then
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

-- 只作废失败批次。拥有当前资格的批次同时归还200并回收词缀按钮，动画仍按正式配置退出。
---@param run table
---@param reason string
function XBuffScript7100529:CancelFlashRun(run, reason)
    if not run then
        return
    end
    local wasCancelled = run.cancelled
    local ownsQualification = run.flowSerial == self._flowSerial
        and (self._activeFlash == run or (self._pendingGrant and self._pendingGrant.run == run))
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
    if ownsQualification then
        -- 先退出词缀还在占用的处决流程，再交回原生输入与显示。
        local exited, exitError = pcall(self.ExitExecutionFlow, self, reason)
        if not exited then
            Error("7100529：角色=" .. tostring(self._uuid) .. "，公共处决退出异常：" .. tostring(exitError)
                .. "；继续撤回一闪资格和恢复原生入口")
        end
        self:ClearFlashQualifications(reason)
        self:ReleaseFlashUi(reason)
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
    if not run or run.succeeded or run.cancelled or run.executionRequested then
        return
    end
    if not run.readyToExecute then
        local hit = run.latestHit
        -- DamageV3会在伤害事件之后同步处理削韧。远端目标的伤害与削韧通知可分开到达，等该击的削韧结果或动作退出。
        if hit and hit.confirmed and (hit.breakConfirmed or (run.target and run.target.IsLocalControl)) then
            self:CancelFlashRun(run, "一闪命中，实际命中目标未进入弱点破坏")
        end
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
    self._deathCandidates[targetId] = { run = run, magicId = self:GetFlashDamageMagic(run.skillId), executeType = "一闪斩杀", sourceActionId = run.actionId, sourceCastId = run.castId, time = self:Now() }
    self._executingRun = run
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "请求单目标一闪斩杀，技能=" .. tostring(run.skillId) .. "，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，目标=" .. targetId .. "，死亡Magic=" .. self:GetFlashDamageMagic(run.skillId))
    end
    local ok, reason = pcall(self.ExecuteFlashTargetWithReward, self, targetId)
    self._executingRun = false
    if not ok then
        self:CancelFlashRun(run, "单目标斩杀调用失败：" .. tostring(reason))
    end
end

--- 只由已经通过一闪处决资格、真实命中及目标破韧校验的请求点调用。
---@param targetId number
function XBuffScript7100529:ExecuteFlashTargetWithReward(targetId)
    self._proxy:FightRewardTakePercent(self._uuid, targetId, 0.7, false)
    self._proxy:FightRewardTakePercent(self._uuid, targetId, 1, false)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：基础UT奖励请求，角色=" .. self._uuid .. "，目标=" .. targetId .. "，动作=" .. self._executingRun.actionId .. "，比例=0.7+剩余额度1，独立奖励池=false；随后请求单目标斩杀")
    end
    self._proxy:NpcDie(targetId, self:GetFlashDamageMagic(self._executingRun.skillId), self._uuid)
end

---@param targetId number
---@param run table
---@param executeType string
function XBuffScript7100529:ConfirmExecution(targetId, run, executeType)
    local death = self._deaths[targetId]
    if not run or not death or death.killerUUID ~= self._uuid or self._executed[targetId] or not self:IsEnabled() or run.invalidFlash or run.cancelled then
        return
    end
    if self.IsGunExecutionSource(run, death.magicId) then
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
        if run.flowSerial == self._flowSerial and not run.grantScheduled and not run.stopChain
            and (run.isFlash or not self:HasNativeFlashStage()) then
            local sourceId = (run.skillId or 0) > 0 and run.skillId or run.actionId
            local delay = OPEN_DELAY_BY_SKILL[sourceId]
            if type(delay) ~= "number" or delay <= 0 then
                delay = run.isFlash and DEFAULT_CHAIN_OPEN_DELAY or DEFAULT_INITIAL_OPEN_DELAY
            end
            run.grantScheduled = true
            self._pendingGrant = { run = run, buffId = run.isFlash and CHAIN_BUFF or INITIAL_BUFF, readyAt = death.time + delay, flowSerial = self._flowSerial }
            self:RefreshFlashUiState("真实斩杀成功，等待下一资格开放")
            -- 首次待发资格立即沿用既有拦截，避免等到下一帧才锁住新原生斩杀入口。
            self:UpdateNativeExecutionBridge()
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
    -- 成功监听者位于Buff中；保留Npc通道，不进入公共Skill分发的空引用分支。
    local eventTarget = ELuaEventTarget.Npc | ELuaEventTarget.Buff
    self._proxy:DispatchLuaEvent(eventTarget, SUCCESS_LUA_EVENT, {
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
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：斩杀成功通知分发完成，角色=" .. self._uuid .. "，目标=" .. targetId .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. run.actionId .. "，Magic=" .. death.magicId .. "，事件=" .. SUCCESS_LUA_EVENT .. "，范围=Npc+Buff")
    end
end

-- 公共世界事件和Lua桥是两条通道；通知不能替代合法破韧证据及真实死亡确认。
---@param args table
function XBuffScript7100529:OnExecuteEnemySuccess(args)
    if not args or args.LauncherUUID ~= self._uuid or not self:IsEnabled() or args.FromBuff7100529 then
        return
    end
    if args.FromBuff7100523 or self.IsGunExecutionSource(nil, args.DeathMagicId) then
        if IsDebug and ENABLE_DEBUG_LOG then
            local reason = "目标=" .. tostring(args.TargetUUID) .. "，Magic=" .. tostring(args.DeathMagicId) .. "，动作=" .. tostring(args.SkillActionId) .. "，批次=" .. tostring(args.SkillActionCastId)
            if self._waitReasons["枪结果通知"] ~= reason then
                self._waitReasons["枪结果通知"] = reason
                Warning("7100529：拒绝枪狙杀成功通知，角色=" .. self._uuid .. "，" .. reason .. "；不授予或刷新527/528")
            end
        end
        return
    end
    local targetId = args.TargetUUID
    if not targetId or self._executed[targetId] or not args.DeathMagicId then
        return
    end
    local run = self:GetRun(args.SkillActionId, args.SkillActionCastId)
    if not run or run.invalidFlash or run.cancelled or self.IsGunExecutionSource(run, args.DeathMagicId) then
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

function XBuffScript7100529:ProcessGrants()
    local pending = self._pendingGrant
    if not pending or not self:IsEnabled() then
        return
    end
    local run = pending.run
    if run and self.IsGunExecutionSource(run, self._deaths[run.targetUUID] and self._deaths[run.targetUUID].magicId) then
        self._pendingGrant = false
        if IsDebug and ENABLE_DEBUG_LOG then
            Warning("7100529：撤销枪来源待发记录，角色=" .. self._uuid .. "，技能=" .. tostring(run.skillId) .. "，动作=" .. run.actionId .. "，批次=" .. run.castId .. "，目标=" .. tostring(run.targetUUID) .. "；保留已有527/528")
        end
        self:RefreshFlashUiState("枪来源不能授予资格，保留原阶段")
        return
    end
    if pending.flowSerial ~= self._flowSerial or run.cancelled or not run.succeeded then
        self._pendingGrant = false
        if run.isFlash and pending.flowSerial == self._flowSerial and self._qualificationHoldUntil then
            self:ClearFlashQualifications("后续资格等待已失效")
        end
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
        if run.isFlash then
            self:ClearFlashQualifications("资格等级无效")
        end
        self:RefreshFlashUiState("等级无效，取消资格授予并恢复普通入口")
        return
    end
    -- 资格等待与动作后摇独立；这里只发资格，不主动结束旧动作或操作输出轨。
    -- 下一刀由正式新按键通过Skill/Action门禁后切招；来源已失效时不续资格。
    if pending ~= self._pendingGrant or not self:IsEnabled() or pending.flowSerial ~= self._flowSerial or run.cancelled then
        return
    end
    local qualificationTarget = self:SelectFlashTarget()
    if not qualificationTarget then
        self._pendingGrant = false
        if run.isFlash then
            local reason = "续接等待结束，复查" .. SEARCH_DISTANCE .. "米内没有有效目标"
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. self._uuid .. "，续接条件未通过，技能=" .. run.skillId .. "，动作=" .. run.actionId
                    .. "，批次=" .. run.castId .. "，已斩杀目标=" .. run.targetUUID .. "，原因=" .. reason)
            end
            self:ClearFlashQualifications(reason)
            self:ReleaseFlashUi(reason)
        end
        self:RefreshFlashUiState("斩杀后没有有效目标")
        return
    end
    -- 同阶段刷新时间，首闪换连闪时先加528再移527，使200始终有一项有效资格。
    self._grantTransition, self._pendingGrant, run.granted = pending, false, true
    self._qualificationGrantSeen = false
    self:RefreshFlashUiState("资格授予事务开始")
    local buffId = pending.buffId
    local duration = buffId == CHAIN_BUFF and 1 or 3
    local alreadyExists = self:IsQualificationActive(buffId)
    if not alreadyExists and not run.qualificationRequested then
        run.qualificationRequested = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, level, 0, 0)
    end
    if self._grantTransition ~= pending then
        return
    end
    if not self:IsEnabled() or pending.flowSerial ~= self._flowSerial or run.cancelled then
        self._grantTransition = false
        if not self._pendingGrant and _registry.Get(self._uuid) == self and self._proxy:CheckNpc(self._uuid) then
            self:ClearFlashQualifications("授予资格的来源已失效")
        end
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, buffId) or not alreadyExists and not self._qualificationGrantSeen then
        -- 在线回信可能下一帧才到；只请求一次，保留待发记录，超时由统一保底结束。
        self._grantTransition, self._pendingGrant, run.granted = false, pending, false
        self:RefreshFlashUiState("等待本轮资格真实添加回调")
        return
    end
    local extension = QUALIFICATION_ENGINE_GRACE + (alreadyExists and duration or 0)
    self._proxy:ChangeBuffTimeByTemplateIdOptimise(buffId, extension, EBuffModifyType.Value, EBuffValueRefType.BornTime)
    self._qualificationHoldUntil = false
    self:RefreshQualificationLifetime(buffId, duration)
    local previousBuffId = buffId == CHAIN_BUFF and INITIAL_BUFF or CHAIN_BUFF
    if self._proxy:CheckBuffByKind(self._uuid, previousBuffId) then
        local removed, removeError = pcall(self._proxy.RemoveBuff, self._proxy, self._uuid, previousBuffId)
        if not removed then
            Error("7100529：角色=" .. tostring(self._uuid) .. "，交接时旧资格移除异常，Buff="
                .. tostring(previousBuffId) .. "，原因=" .. tostring(removeError) .. "；旧阶段已本地失效")
        end
    end
    if self._grantTransition ~= pending then
        return
    end
    self._grantTransition = false
    -- 每次资格事务成功只设锁一次，后续Update与UI刷新不再修正玩家锁定。
    self:LockFlashQualificationTarget(buffId == CHAIN_BUFF and 7000120 or 7000119, qualificationTarget)
    self:RefreshFlashUiState("资格实际生效，开放对应一闪")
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
                .. "，可操作秒数="
                .. duration
                .. "，表内资格生效="
                .. tostring(self._proxy:CheckBuffByKind(self._uuid, pending.buffId))
                .. (run.isFlash and "，保留旧一刀后摇，下一刀正式释放时才切招" or ""))
    end
end

---@param reason string
function XBuffScript7100529:ResetFlow(reason)
    self._flashBeforeDiagnostic, self._flashDamageDiagnostic, self._flashBreakDiagnostic, self._flashBrokenDiagnostic = "", "", "", ""
    self:ReleaseFlashCameraHint(reason)
    self:ReleaseFlashUiInput(reason)
    self:RefreshQualificationLifetime(nil, nil)
    if IsDebug and ENABLE_DEBUG_LOG then
        Warning("7100529：角色=" .. tostring(self._uuid) .. "，" .. "清理正式一闪流程，原因=" .. reason .. "，流程=" .. tostring(self._flowSerial))
    end
    self._flowSerial = self._flowSerial + 1
    self._prepared, self._pendingGrant, self._activeFlash, self._currentRun, self._normalStart = false, false, false, false, false
    self._knifeExecutionStart = false
    self._gunAimExitTime = -1
    self._preparedGunSourceAction, self._preparedGunSourceCastId, self._preparedGunSourceTarget, self._preparedGunSourceTime = 0, 0, 0, -1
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
        self:ClearFlashQualifications(reason)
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
    -- 两个正式一闪Skill不输出日志；动作与资格调试由主Buff记录。
    --------------------------------------------------------------------require文件--------------------------------------------------------------------

    local Base = require("Skill/Common/XSkillBase")

    --------------------------------------------------------------------注册实例--------------------------------------------------------------------

    -- 共用实现不占用正式脚本注册编号，只有两个入口脚本进行 RegSkillScript。
    ---@class XCommanderFlash529Skill
    ---@field _configValid boolean
    ---@field _flashSkillId number
    ---@field _flashActionId number
    ---@field _stageBuffId number
    ---@field _readyController XBuffScript7100529|false
    ---@field _readyTargetUUID number|false
    ---@field _preparedRequest table|false
    ---@field _execRunning boolean
    local XCommanderFlash529Skill = XClass(Base, "XCommanderFlash529Skill")

    --------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------

    function XCommanderFlash529Skill:Init()
        Base.Init(self)
        self._flashSkillId, self._flashActionId, self._stageBuffId = self:GetFlashConfig()
        self._configValid = self.SkillId == self._flashSkillId and #self.Template.ActionList1 == 1 and self.Template.ActionList1[1] == self._flashActionId and #self.Template.ActionList2 == 0 and #self.Template.ActionList3 == 0
        self._readyController, self._readyTargetUUID = false, false
        self._preparedRequest, self._execRunning = false, false
    end

    function XCommanderFlash529Skill:Terminate()
        local request = self._preparedRequest
        if request then
            self:CancelRequest(request.controller, "Skill脚本终止")
        end
        self._readyController, self._readyTargetUUID = false, false
        Base.Terminate(self)
    end

    --------------------------------------------------------------------ILuaFightSkillScript--------------------------------------------------------------------

    ---@return boolean
    function XCommanderFlash529Skill:IsReady()
        self._readyController, self._readyTargetUUID = false, false
        local ready, controller, targetUUID, searchTargetId = self:CheckFlashReady()
        -- 显示预检可以先跑。正式输入须由词缀组接收，并来自本次开放后的新按下。
        if ready and not controller._checkingFlashButton then
            if self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.InteractButton1) ~= FLASH_SKILL_GROUP then
                return false
            end
            if not controller:HasNewFlashPress() then
                local ui = controller._flashUi
                if IsDebug and ENABLE_DEBUG_LOG and ui and ui.ready and not ui.rejectedOldPress then
                    ui.rejectedOldPress = true
                    Warning("7100529：角色=" .. tostring(self._uuid) .. "，拒绝补发的一闪输入，技能=" .. self.SkillId .. "，目标=" .. targetUUID .. "，等待处决键200重新按下")
                end
                return false
            end
        end
        if ready and not self._proxy:CheckNpcCanAbortCurrentSkill(self._uuid, self.SkillId) then
            ready = false
        end
        -- 使用真实基类检查输入、动作条件、动作打断关系和死亡/受击/禁放/空中状态。
        if ready and not self:CheckCastCondition(self._flashActionId, 0, searchTargetId) then
            ready = false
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
            return false
        end
        -- AOutput.Exec 已先插入本次输出片段；不能再调用 IsReady 或技能输出轨 CanAbort。
        self._execRunning = true
        local callOk, result = pcall(self.CastStartAction, self)
        self._execRunning = false
        self._readyController, self._readyTargetUUID = false, false
        if not callOk then
            local request = self._preparedRequest
            return self:CancelRequest(request and request.controller, "正式Skill启动异常：" .. tostring(result))
        end
        return result
    end

    function XCommanderFlash529Skill:OnInputDisable()
        self._readyController, self._readyTargetUUID = false, false
        Base.OnInputDisable(self)
    end

    --------------------------------------------------------------------自定义函数--------------------------------------------------------------------

    -- 主 Buff 的 targetId 实为 NPC UUID；基类条件与正式指定目标输出需要搜索部位 UID。
    -- 只读已登记部位，保留同一敌人的锁定部位；不用部位0拼号，也不重新索敌或改锁定。
    ---@param targetUUID number
    ---@return number|nil
    function XCommanderFlash529Skill:GetSelectedSearchTarget(targetUUID)
        return XBuffScript7100529.GetFlashSearchTarget(self, targetUUID)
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
            return false, nil, nil, nil, "主Buff控制器未登记"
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
    ---@return boolean
    function XCommanderFlash529Skill:CancelRequest(controller, reason)
        if controller then
            controller:CancelPreparedSkill(self.SkillId, reason)
        end
        self._preparedRequest = false
        return false
    end

    ---@param context table
    ---@return boolean
    function XCommanderFlash529Skill:TryCastStartAction(context)
        -- 只受理由正式输出轨送达且仍归词缀组的操作，拒绝回退前排队的旧一闪。
        if not self._execRunning then
            return false
        end
        local groupId = self._proxy:GetSkillGroupByOperationKeyOptimise(self._uuid, ENpcOperationKey.InteractButton1)
        if groupId ~= FLASH_SKILL_GROUP then
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，拒绝旧一闪输入，技能=" .. self.SkillId .. "，当前处决技能组=" .. groupId)
            end
            return false
        end
        local ready, controller, targetUUID, searchTargetId, reason = self:CheckFlashReady()
        if not ready then
            return self:CancelRequest(controller, reason)
        end
        if not controller:HasNewFlashPress() then
            if IsDebug and ENABLE_DEBUG_LOG then
                Warning("7100529：角色=" .. tostring(self._uuid) .. "，拒绝缓存的一闪释放，技能=" .. self.SkillId .. "，目标=" .. targetUUID .. "，未收到新的处决键200按下")
            end
            return false
        end
        -- 预检之后允许主 Buff 重选目标，但控制器替换必须重新通过一次正式预检。
        if self._readyController and self._readyController ~= controller then
            return self:CancelRequest(controller, "主Buff控制器已替换")
        end
        if not self:CheckCastCondition(self._flashActionId, 0, searchTargetId) then
            return self:CancelRequest(controller, "基类动作条件、动作打断或角色状态检查未通过")
        end
        local action = self._proxy:GetSkillActionTemplate(self._flashActionId)
        if not action then
            return self:CancelRequest(controller, "正式动作模板不存在")
        end
        local request = { controller = controller, targetUUID = targetUUID, searchTargetId = searchTargetId }
        self._preparedRequest = request
        if not controller:PrepareSkill(self.SkillId, targetUUID) then
            return self:CancelRequest(controller, "主Buff冻结失败，资格或目标已变化")
        end
        context.TargetUUID, context.SearchTargetId = targetUUID, searchTargetId
        -- 此 NotCheck 是基类门禁通过后的正式 Skill 内部输出；代理自动绑定所属Skill。
        -- 不经 CastActionBySearchEnemy/默认 Exec，避免重新索敌覆盖主 Buff 选定的敌人。
        local callOk, result = pcall(self._proxy.CastSkillActionToSearchTargetNotCheck, self._proxy, self._uuid, self._flashActionId, searchTargetId, action.StartTime, action.EndTime)
        if not callOk or not result then
            return self:CancelRequest(controller, callOk and "正式动作输出返回失败" or "正式动作输出异常：" .. tostring(result))
        end
        if self._preparedRequest == request then
            self._preparedRequest = false
        end
        -- 正式动作输出成功后第二次修正锁定，使用本次冻结的搜索部位，不用预览目标或重新索敌。
        if IsClient then
            self._proxy:SetHardLock(self._uuid, searchTargetId)
            if IsDebug and ENABLE_DEBUG_LOG then
                local _, lockedNpcUUID = self._proxy:GetLockTarget()
                Debug("[一闪529锁定] 正式起手，第二次硬锁请求已发送，角色=" .. tostring(self._uuid) .. "，技能=" .. self.SkillId .. "，动作=" .. self._flashActionId
                    .. "，最终目标=" .. targetUUID .. "，搜索部位=" .. searchTargetId .. "，当前生效目标=" .. lockedNpcUUID)
            end
        end
        return true
    end

    XBuffScript7100529.FlashSkillBase = XCommanderFlash529Skill
end

return XBuffScript7100529
