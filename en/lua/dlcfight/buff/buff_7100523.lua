--v26
--[[
枪一闪词缀：7100523常驻主效果，7100524首枪5秒资格，7100591第二枪资格。
整体流程：本人枪狙杀死亡与同批次后坐力通知到齐→双圆心选敌→首枪资格524→正式技能7000129→命中定身→首枪末姿势定格→591。
首枪候选位于死亡点或指挥官任一方的20米范围内即可。精准枪处决7000041的按键窗口跟随后坐力，期间单人启用世界时缓7100616。
首枪等待期间挂D100推镜7100617与FOV7100618。来源退出、目标消失或取消时同步回收，固定5战斗秒仅作收尾兜底。
首枪换位前用7100622保留旧机位。0.06秒越肩帧从该机位接入，位置、旋转、FOV在A100中淡入，时长0.18秒。
首枪A播Attack117的0～1.17秒。7000129正式起手当帧侧闪并转向首枪目标，0.20秒从落点开火，0.60秒以7100595定格本人。
首枪落点优先首枪目标左或右90度的8米处，至少移动6米，落点2米内须无活怪；没有安全落点就在原地开枪。
首枪定格时从本组尚未使用的B（7000125）、C（7000127）、D（7000128）等概率抽一个，再发7100591。
二枪正式起手并取得锁血后才计数。每三个有效二枪各播一次B、C、D，起手前取消的轮次不消耗切片。普攻键1、蓝球键15、处决键105都可开启首枪和接续二枪。等满2个战斗秒也会自动接枪，解除定格并续播A。
接枪后A续播到1.17秒，重新确认二枪目标并换位。仍以首枪目标的自身朝向为准，只选左、右90度侧边，优先8米，必要时试7米和9米。
落点距首枪开火位置至少6米，优先挑2米内无怪的安全点。完成换位后朝向正式二枪目标并接B/C/D。
B/C/D分别播放Attack117的1.18～2.23、5.20～6.20、11.14～12.13秒切片。每个切片末尾的正式帧事件发弹，主体结束时短定格，弹着结算后解冻，朝向二枪目标切7000126（Attack97）。
二枪从正式起手到弹着锁定实际射击目标，切97或中断时恢复普通镜头和操作。越肩位置、FOV及枪火由A100动作帧事件控制。
表现弹沿用普通瞄准弹的轨迹与火花资源。每发保存固定终点，按照两发表现弹配置的0.20秒结算。
取消、中断、死亡、失控或主Buff移除都按实例回收定格，不改变世界或其他目标的速率。
97的帧事件700012601控制爆炸时机，届时对本轮有效命中的目标统一结算7100593；第二枪或97在开火后被中断仍补结算。
7100594为专用锁血：发弹前取得本人实例，首枪目标保留到第二枪和二段都完成；解除本轮锁血后统一死亡。
同一个目标两枪只二段一次。正式伤害扣血前后的证据记录致死结果，不把1血或显示资格当作斩杀成功。
二段后实际破韧才请求7100137枪狙杀；纯血量致死保留原伤害Magic归因，不派发快速狙杀事件。
第二枪已开火后，97动作结束或被打断均保留两枪与二段结算；死亡、失控、主Buff移除仍完整回收本轮状态。

配置编号与可调参数集中在Ctor开头，不在文件作用域存放业务变量。
两个技能脚本负责正式输入/输出轨，Buff负责资格、索敌、定时伤害与生命周期。
A100以枪闪技能自身的禁止打断表，保护动作和预约期间的输出轨，防止原生松键、长按或连按技能抢掉这一轮。
角色只使用既有AttachGunFlash523/GetGunFlash523/DetachGunFlash523实例桥，不改原生处决流程或公共UI。
处决键接续的门禁是附近存在破韧敌人；第二枪目标仍按破韧、弱点值、距离排序，并优先不同敌人。

7.0版本冲锋临时实现：自动二枪提交、敌我与目标实例核对、按运行编号移除Buff暂沿用内部入口，等对应公开代理后替换。
原来的非目标碰撞体遍历和碰撞命中结算已撤掉，不能再给表现子弹配置7100581，否则会重复伤害。
伤害结算复用正式Magic，保留目标无敌和外部锁血；本人锁血只回收本轮运行编号，不移除其他系统的状态。
新增资源须连同源JSON、DTO、bytes及独立碰撞导出上传，594须源表/运行导出/依赖登记齐全。
当前切片共用Attack117，实机需确认各节点姿势和镜头取景。
真实快速狙杀死亡后调用正式FightRewardDropPercent，按目标初始奖励总额100%额外掉包；目标关卡须已有UT战斗奖励与帧掉落配置。
]]

--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100523 : XBuffBase
---@field _character XCharSir|boolean
---@field _active boolean
---@field _terminated boolean
---@field _state number 0空闲，1首枪资格，2首枪动作，3第二枪等待，4第二枪动作，5后摇结算，6首枪续播
---@field _round number
---@field _sourceAction number
---@field _sourceCastId number
---@field _sourceTarget number
---@field _sourceActor userdata|boolean
---@field _sourceDeathPosition table<string,number> 被处决目标的死亡点
---@field _sourceStartPlayerPosition table<string,number> 诊断用的处决起手玩家坐标
---@field _sourceDeathPlayerPosition table<string,number> 诊断用的死亡回调玩家坐标
---@field _firstTargetDiagnosticLines string[] 首枪失败日志的复用行缓冲
---@field _sourceExpiresAt number
---@field _sourceDead boolean
---@field _sourceReady boolean
---@field _sourceSlowActive boolean 本轮持有世界时缓
---@field _nextFirstTargetCheckAt number 首枪窗口下次目标检验时点
---@field _preparedSourceAction number
---@field _preparedSourceTarget number
---@field _preparedSourceTime number
---@field _aimExitTime number
---@field _windowDeadline number
---@field _roundDeadline number
---@field _secondSkillCycleCount number 本组已经成功起手的切片数，满组归零
---@field _secondInputKey number 接枪请求来源，0自动，1普攻，15蓝球，105处决
---@field _secondReadyToStart boolean 首枪到达换位帧且本轮第二枪已可提交
---@field _nextPollAt number
---@field _isTransitioning boolean
---@field _isClearing boolean
---@field _grantStage number
---@field _stageBuffUUIDs table<number,number> 阶段到本人资格运行编号
---@field _skills table<number,table|boolean> 阶段到正式技能实例
---@field _skillCastIds table<number,number>
---@field _actionCastIds table<number,number>
---@field _targetIds table<number,number>
---@field _targetActors table<number,userdata|boolean>
---@field _missileIds table<number,number>
---@field _shotFired table<number,boolean>
---@field _shotHit table<number,boolean>
---@field _shotFinished table<number,boolean>
---@field _freezeRequested table<number,boolean>
---@field _lockRequested table<number,boolean>
---@field _lockUUIDs table<number,number> 本轮锁血Buff实例
---@field _shotDueAt table<number,number> 发弹时确定的伤害时刻
---@field _launchPosition table<string,number> 本轮发弹起点复用坐标
---@field _shotTargetPositions table<number,table<string,number>> 两发表现弹分别保存的固定终点，二枪失效时用于后摇朝向
---@field ShotFlightSeconds number 表现弹飞行时间，单位秒
---@field MuzzleHeight number
---@field MuzzleForward number
---@field ShotTargetHeight number
---@field _shotDamageRequested table<number,boolean>
---@field _shotDamageCompleted table<number,boolean>
---@field _shotLifeBefore table<number,number>
---@field _shotShieldBefore table<number,number>
---@field _blastLifeBefore table<number,number>
---@field _blastShieldBefore table<number,number>
---@field _lethalMagic table<number,number> 被本人锁血延迟的致死Magic
---@field _finalized boolean 是否已统一解除本人锁血
---@field _applyingStage number 当前同步Magic结算阶段
---@field _applyingMagic number 当前同步Magic编号
---@field _protectorChange number 本次同步伤害中全部护盾变化的累计值
---@field _protectorHurtChange number 本次伤害护盾消耗事件对应的汇总变化
---@field _recoilEnded boolean
---@field _recoilBlastReady boolean 97已到正式爆炸帧
---@field _firstFireX number 首枪实际开火点的世界X
---@field _firstFireZ number 首枪实际开火点的世界Z
---@field _firstTargetYaw number 首枪开火时目标自身的水平朝向，目标失效时复用
---@field _recoilActionCastId number
---@field _poseHoldBuffUUID number 本轮本人定格Buff实例
---@field _poseHoldRequested boolean 正在同步申请定格实例
---@field _poseHoldActionPending boolean 本轮首枪或第二枪尚处在接续前的受控动作
---@field _freezeUUIDs table<number,number>
---@field _blastRequested table<number,boolean>
---@field _blastHit table<number,boolean>
---@field _deathRequested table<number,boolean>
---@field _deathConfirmed table<number,boolean>
---@field _landingPosition table<string,number> 世界坐标
---@field _firstTargetPosition table<string,number> 首枪目标最后有效位置
---@field _successPayload table 现有32005事件字段
---@field _executionPublished table<number,boolean> 本轮每个唯一目标是否已通知成功并请求掉包
---@field _scanIds table<number,number> 关卡Npc编号数组
---@field _scanAt number
---@field MainBuff number
---@field FirstQualificationBuff number
---@field SecondQualificationBuff number
---@field FreezeBuff number
---@field LockLifeBuff number
---@field PoseHoldBuff number 只定格本人的零速率Buff
---@field FirstSkill number
---@field SecondSkillCandidates number[] B/C/D正式技能数组，已使用的切片放在本组数组前部
---@field SecondSkill number 本轮选中的第二枪技能，0表示未抽取
---@field FirstAction number
---@field SecondAction number
---@field RecoilAction number
---@field FirstMissile number
---@field SecondMissile number
---@field ShotDamage number
---@field BlastDamage number
---@field GunSnipeDamage number
---@field AdsorbExecutionDamage number
---@field QuickSnipeDeathMagic number
---@field SuccessEvent number
---@field RewardDropPercent number 目标初始奖励比例，1为100%
---@field RewardIndependentOfPool boolean 词缀额外投放，不消耗普通死亡奖励池
---@field FirstWindowSeconds number
---@field SecondWaitSeconds number
---@field SecondHandoffGraceSeconds number 接枪确认后延长正式动作条件的安全余量
---@field SourceTimeoutSeconds number
---@field ResultTimeoutSeconds number
---@field FirstPlayerTargetRange number 首枪候选距指挥官的上限，单位米
---@field SourceTargetRange number 首枪候选距死亡点的上限，单位米
---@field GunSnipeAction number 精准枪处决动作
---@field GunSnipeSlowBuff number 世界时缓Buff及同号添加Magic
---@field SecondTargetRange number
---@field TeleportSideDistances number[] 目标左右侧的候选距离，单位米
---@field MinSecondShotSeparation number 侧闪最小水平位移，二枪同时要求离首枪开火点至少该距离，单位米
---@field TeleportEnemyClearance number 落点周围需要优先避开的怪物范围，单位米
---@field TeleportGroundRayDistance number 闪现地面检查距离，单位米
---@field TeleportGroundHorizontalTolerance number 允许的落地修正水平误差，单位米
---@field TargetScanInterval number
---@field ResultPollInterval number
---@field AllowExternalQualification boolean
---@field AllowRepeatOnlySoleEnemy boolean
---@field SourceReadyEventName string
---@field FirstFireEventName string
---@field SecondFireEventName string
---@field FirstTeleportEventName string
---@field RecoilBlastEventName string
---@field TeleportDepartureEffect string
---@field TeleportArrivalEffect string
---@field BlastEffect string
---@field BlastEffectHeight number 爆点相对目标脚底的高度，单位米
---@field FirstFlashCameraHoldBuff number 首枪位移前锁定相机位置及朝向
---@field GunFlashCameraBuffKinds number[] A100首枪越肩位置、旋转、FOV及闪前机位保留的Buff类型
---@field SecondGunFlashCameraBuffKinds number[] A100二枪镜头Buff，依次控制相机坐标偏移和FOV
---@field _secondCameraTarget number 二枪当前接管的相机目标，0表示未接管
---@field _secondCameraPreviousTarget number 接管前或锁定系统更新后的常规相机目标
---@field FirstWindowCameraBuffKinds number[] D100首枪等待特写，依次推镜和FOV
local XBuffScript7100523 = XDlcScriptManager.RegBuffScript(7100523, "XBuffScript7100523", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100523:Ctor()
    -- 以下均为本效果的可调参数，时间单位秒、距离单位米；三级不改变固定两枪流程。
    self.MainBuff = 7100523
    self.FirstQualificationBuff = 7100524
    self.SecondQualificationBuff = 7100591
    self.FreezeBuff = 7100592
    self.LockLifeBuff = 7100594 -- 表内添加Npc状态43，10秒安全寿命，流程结束按本人实例移除。
    self.PoseHoldBuff = 7100595 -- D100：修改速率Buff，倍率0、安全寿命3秒；只定格本人，不跟随本人速率计时。
    self.FirstSkill = 7000129
    self.SecondSkillCandidates = {7000125, 7000127, 7000128}
    self.SecondSkill = 0
    self.FirstAction = 7000129
    self.SecondAction = 0
    self.RecoilAction = 7000126
    self.FirstMissile = 700012401
    self.SecondMissile = 700012501
    self.ShotFlightSeconds = 0.20 -- 与两发表现弹的轨迹Duration一致，调子弹飞行时同步调这里。
    self.ShotDamage = 7100581
    self.BlastDamage = 7100593
    self.GunSnipeAction = 7000041
    self.GunSnipeDamage = 7100136
    self.GunSnipeSlowBuff = 7100616 -- D100专用时缓，仅在同批次后坐力期间生效。
    self.AdsorbExecutionDamage = 7100120
    self.QuickSnipeDeathMagic = 7100137
    self.SuccessEvent = 32005
    self.RewardDropPercent = 1 -- 正式接口单位为0到1，按目标初始战斗奖励总额计算。
    self.RewardIndependentOfPool = true -- 词缀额外掉落，普通死亡投放不影响本次额度。
    self.FirstWindowSeconds = 5 -- 安全上限，单位为战斗秒。常规收尾以来源动作退出为准。
    self.SecondWaitSeconds = 2 -- 自动接续时点须早于7100591与7100595的安全寿命。
    self.SecondHandoffGraceSeconds = 2 -- 只延长本轮专用资格，起手或取消即按实例移除。
    self.SourceTimeoutSeconds = 12
    self.ResultTimeoutSeconds = 8
    self.FirstPlayerTargetRange = 20
    self.SourceTargetRange = 20
    self.SecondTargetRange = 10
    self.TeleportSideDistances = {8, 7, 9} -- 先试左右8米，再沿同一条侧向线尝试7、9米。
    self.MinSecondShotSeparation = 6 -- 首枪距起手点至少6米，二枪距当前点和首枪开火点都至少6米。
    self.TeleportEnemyClearance = 2 -- 优先选2米内没有活怪的落点。
    self.TeleportGroundRayDistance = 4
    self.TeleportGroundHorizontalTolerance = 0.05 -- 拒绝被裁剪到侧向线外或提前停下的落点。
    -- 临时枪口与目标点偏移，单位米；原发射器是本人(0,1.5,1.5)、目标高度2。
    -- 固定点代理不会自动应用发射器偏移，正式化后可换美术枪口节点。
    self.MuzzleHeight = 1.5
    self.MuzzleForward = 1.5
    self.ShotTargetHeight = 2
    self.TargetScanInterval = 0.2
    self.ResultPollInterval = 0.05
    self.AllowExternalQualification = true
    self.AllowRepeatOnlySoleEnemy = true
    self.SourceReadyEventName = "GunSnipeRecoilReady"
    self.FirstFireEventName = "GunFlash1Fire"
    self.SecondFireEventName = "GunFlash2Fire"
    self.FirstTeleportEventName = "GunFlash1Teleport" -- A100：700012904，仅负责接枪后的二枪换位。
    self.RecoilBlastEventName = "GunFlashRecoilBlast" -- 700012601，97开始后0.25秒，可在A100帧事件中调整。
    self.TeleportDepartureEffect = "FxTongyonXiaoshi"
    self.TeleportArrivalEffect = "FxTongyonShanxian"
    self.BlastEffect = "FxZhihuiguanPoren02" -- 原精准枪处决专用弹700004102的消失爆炸。
    self.BlastEffectHeight = 1 -- 目标实体脚底上方，单位米。
    self.FirstFlashCameraHoldBuff = 7100622 -- 越肩起效时解除，表内寿命只用于收尾。
    self.GunFlashCameraBuffKinds = {7100597, 7100598, 7100599, self.FirstFlashCameraHoldBuff}
    self.SecondGunFlashCameraBuffKinds = {7100620, 7100621}
    self._secondCameraTarget = 0
    self._secondCameraPreviousTarget = 0
    self.FirstWindowCameraBuffKinds = {7100617, 7100618}
    -- 表中实际伤害和弱点倍率可单独调，不在这里重复放大正式伤害。
    self._character = false
    self._active = false
    self._terminated = false
    self._state = 0
    self._round = 0
    self._windowDeadline = 0
    self._roundDeadline = 0
    self._secondSkillCycleCount = 0
    self._secondInputKey = 0
    self._secondReadyToStart = false
    self._nextPollAt = 0
    self._isTransitioning = false
    self._isClearing = false
    self._grantStage = 0
    self._sourceAction = 0
    self._sourceCastId = 0
    self._sourceTarget = 0
    self._sourceActor = false
    self._sourceExpiresAt = 0
    self._sourceDead = false
    self._sourceReady = false
    self._preparedSourceAction = 0
    self._preparedSourceTarget = 0
    self._preparedSourceTime = 0
    self._aimExitTime = -1
    self._sourceSlowActive = false
    self._nextFirstTargetCheckAt = 0
    self._sourceDeathPosition = { x = 0, y = 0, z = 0 }
    self._sourceStartPlayerPosition = { x = 0, y = 0, z = 0 }
    self._sourceDeathPlayerPosition = { x = 0, y = 0, z = 0 }
    self._firstTargetDiagnosticLines = {}
    self._stageBuffUUIDs = { 0, 0 }
    self._skills = { false, false }
    self._skillCastIds = { 0, 0 }
    self._actionCastIds = { 0, 0 }
    self._targetIds = { 0, 0 }
    self._targetActors = { false, false }
    self._missileIds = { 0, 0 }
    self._shotFired = { false, false }
    self._shotHit = { false, false }
    self._shotFinished = { false, false }
    self._freezeRequested = { false, false }
    self._lockRequested = { false, false }
    self._lockUUIDs = { 0, 0 }
    self._shotDueAt = { 0, 0 }
    self._launchPosition = { x = 0, y = 0, z = 0 }
    self._shotTargetPositions = { { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 } }
    self._shotDamageRequested = { false, false }
    self._shotDamageCompleted = { false, false }
    self._shotLifeBefore = { 0, 0 }
    self._shotShieldBefore = { 0, 0 }
    self._blastLifeBefore = { 0, 0 }
    self._blastShieldBefore = { 0, 0 }
    self._lethalMagic = { 0, 0 }
    self._finalized = false
    self._applyingStage = 0
    self._applyingMagic = 0
    self._protectorChange = 0
    self._protectorHurtChange = 0
    self._recoilEnded = false
    self._recoilBlastReady = false
    self._firstFireX = 0
    self._firstFireZ = 0
    self._firstTargetYaw = 0
    self._recoilActionCastId = 0
    self._poseHoldBuffUUID = 0
    self._poseHoldRequested = false
    self._poseHoldActionPending = false
    self._freezeUUIDs = { 0, 0 }
    self._blastRequested = { false, false }
    self._blastHit = { false, false }
    self._deathRequested = { false, false }
    self._deathConfirmed = { false, false }
    self._landingPosition = { x = 0, y = 0, z = 0 }
    self._firstTargetPosition = { x = 0, y = 0, z = 0 }
    self._scanIds = {}
    self._scanAt = -1
    self._successPayload = { LauncherUUID = 0, TargetUUID = 0, SkillId = 0, SkillCastId = 0, SkillActionId = 0, SkillActionCastId = 0, DeathMagicId = 0, ExecuteType = "快速狙杀", DeathConfirmed = true, FromBuff7100523 = true }
    self._executionPublished = { false, false }
end

function XBuffScript7100523:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.LockTargetChanged)
    -- 源表发送范围为本人，必须按目标UUID订阅；只注册全局桶会漏掉正式帧通知。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionCastTimeEnd, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcBreak)
    self._proxy:RegisterEvent(EWorldEvent.NpcHurtProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    self._proxy:RegisterEvent(EWorldEvent.MissileDead)
end

---@param isGainControl boolean
function XBuffScript7100523:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._active = true
    self._terminated = false
    self._character = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, 7000) or false
    if not self._character or not self._character.AttachGunFlash523 then
        self._active = false
        XLog.Error("[枪一闪523] 角色=" .. self._uuid .. "，实例=" .. self._buffUUID .. "，角色缺少当前523实例访问接口，禁止启动")
        return
    end
    self._character:AttachGunFlash523(self, self._buffUUID)
    -- 初始化只登记实例与事件，禁止在Buff初始化链中施加任何新增Buff。
    if IsDebug then
        XLog.Debug("[枪一闪523] 初始化7000129回退版，角色", self._uuid, "实例", self._buffUUID, "首枪", self.FirstSkill,
            "首枪等待秒数", self.FirstWindowSeconds, "二枪候选", table.concat(self.SecondSkillCandidates, ","), "二枪等待秒数", self.SecondWaitSeconds)
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript7100523:OnNpcAddBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if not self._active or casterUUID ~= self._uuid then
        return
    end
    if npcUUID == self._uuid then
        if self._state == 2 then
            if buffId == self.FirstFlashCameraHoldBuff then
                if IsDebug then
                    XLog.Debug("[枪一闪523] 首枪保留闪前机位，角色", self._uuid, "轮", self._round,
                        "动作", self.FirstAction, "动作批次", self._actionCastIds[1], "目标", self._targetIds[1],
                        "Buff", buffId, "实例", buffUUID)
                end
            elseif buffId == self.GunFlashCameraBuffKinds[1] and self._proxy:CheckBuffByKind(self._uuid, self.FirstFlashCameraHoldBuff) then
                -- 添加事件在越肩位置已读取旧机位后派发，可以交还跟随而不重置镜头。
                self._proxy:RemoveBuffByKindAndCount(self._uuid, self.FirstFlashCameraHoldBuff, 0)
                if IsDebug then
                    XLog.Debug("[枪一闪523] 首枪镜头从旧机位过渡到越肩，角色", self._uuid, "轮", self._round,
                        "动作", self.FirstAction, "动作批次", self._actionCastIds[1], "目标", self._targetIds[1], "Buff", buffId)
                end
            end
        end
        if IsDebug and (buffId == self.GunFlashCameraBuffKinds[1] and self._state == 2
            or buffId == self.SecondGunFlashCameraBuffKinds[1] and self._state == 4)
        then
            local stage = self._state == 4 and 2 or 1
            XLog.Debug("[枪一闪523] 动作帧事件施加越肩镜头位置Buff，角色", self._uuid, "轮", self._round, "阶段", stage,
                "动作", stage == 1 and self.FirstAction or self.SecondAction, "目标", self._targetIds[stage], "Buff", buffId, "实例", buffUUID)
        end
        if buffId == self.PoseHoldBuff and self._poseHoldRequested and self._poseHoldBuffUUID == 0 then
            self._poseHoldBuffUUID = buffUUID
        end
        local stage = buffId == self.FirstQualificationBuff and 1 or buffId == self.SecondQualificationBuff and 2 or 0
        if stage > 0 then
            self._stageBuffUUIDs[stage] = buffUUID
            if self._grantStage ~= stage and stage == 1 and self._state == 0 and self.AllowExternalQualification then
                self:ClearGunSnipeSource()
                self._state = 1
                self._windowDeadline = self:Now() + self.FirstWindowSeconds
                self._round = self._round + 1
                if IsDebug then
                    XLog.Debug("[枪一闪523] 外部524资格开放首枪测试，角色=" .. self._uuid .. "，资格实例=" .. buffUUID .. "；此记录不证明枪狙杀入口已经成功")
                end
            end
        end
    elseif buffId == self.FreezeBuff or buffId == self.LockLifeBuff then
        for stage = 1, 2 do
            if self._targetIds[stage] == npcUUID then
                if buffId == self.FreezeBuff and self._freezeRequested[stage] and self._freezeUUIDs[stage] == 0 then
                    self._freezeUUIDs[stage] = buffUUID
                    break
                elseif buffId == self.LockLifeBuff and self._lockRequested[stage] and self._lockUUIDs[stage] == 0 then
                    self._lockUUIDs[stage] = buffUUID
                    break
                end
            end
        end
    end
end

---@param casterUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUID number
function XBuffScript7100523:OnNpcRemoveBuffEvent(casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        for stage = 1, 2 do
            if buffId == self.FreezeBuff and self._targetIds[stage] == npcUUID and self._freezeUUIDs[stage] == buffUUID then
                self._freezeUUIDs[stage] = 0
            elseif buffId == self.LockLifeBuff and self._targetIds[stage] == npcUUID and self._lockUUIDs[stage] == buffUUID then
                self._lockUUIDs[stage] = 0
                if not self._isClearing and not self._finalized then
                    self:ResetGunFlash("本轮锁血提前失效，停止未完成伤害")
                    return
                end
            end
        end
        return
    end
    if buffId == self.MainBuff and buffUUID == self._buffUUID then
        self:ResetGunFlash("主Buff移除")
        self._active = false
    elseif buffId == self.GunSnipeSlowBuff and casterUUID == self._uuid and self._sourceSlowActive then
        self._sourceSlowActive = false
        if not self._isClearing and self._state == 1 then
            self:ResetGunFlash("本轮世界时缓到期或被移除")
        end
    elseif buffId == self.PoseHoldBuff and buffUUID == self._poseHoldBuffUUID then
        self._poseHoldBuffUUID = 0
        if not self._isClearing and self._state == 3 then
            self:ResetGunFlash("首枪定格安全寿命到期或被外部移除")
        end
    elseif not self._isClearing and not self._isTransitioning then
        if buffId == self.FirstQualificationBuff and self._stageBuffUUIDs[1] == buffUUID and self._state == 1 then
            self._stageBuffUUIDs[1] = 0
            self:ResetGunFlash("首枪资格到期或被移除")
        elseif buffId == self.SecondQualificationBuff and self._stageBuffUUIDs[2] == buffUUID and (self._state == 3 or self._state == 6) then
            self._stageBuffUUIDs[2] = 0
            self:ResetGunFlash("第二枪安全资格到期或被移除")
        end
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param args userdata
function XBuffScript7100523:HandleEvent(eventType, args)
    if self._terminated then
        return
    end
    if eventType == EWorldEvent.NpcDamage then
        self:HandleGunFlashDamage(args)
    elseif eventType == EWorldEvent.NpcBreak then
        self:HandleGunFlashBreak(args)
    elseif eventType == EWorldEvent.NpcHurtProtector or eventType == EWorldEvent.NpcChangeProtector then
        local stage = self._applyingStage
        if stage > 0 and args.TargetId == self._targetIds[stage] and self._targetActors[stage] == self._proxy.Level:GetActor(args.TargetId) then
            if eventType == EWorldEvent.NpcHurtProtector then
                self._protectorHurtChange = self._protectorHurtChange + args.Value
            else
                self._protectorChange = self._protectorChange + args.Value
            end
        end
    elseif eventType == EWorldEvent.NpcCastActionBefore or eventType == EWorldEvent.NpcCastActionAfter or eventType == EWorldEvent.NpcExitAction then
        self:HandleGunFlashAction(eventType, args)
    elseif eventType == EWorldEvent.NpcSkillActionKeyframeSendEvent then
        self:HandleGunFlashFrame(args)
    elseif eventType == EWorldEvent.NpcSkillActionCastTimeEnd then
        if args.SkillActionId == self.FirstAction then
            self:HoldGunFlashFirstPose(args)
        elseif self._state == 4 and args.SkillActionId == self.SecondAction
            and args.LauncherNpcUUID == self._uuid and not args.IsAbort
            and args.SkillActionCastId == self._actionCastIds[2] and args.SkillCastId == self._skillCastIds[2] then
            if self._shotFired[2] then
                if not self:HoldGunFlashPose(2) then
                    XLog.Error("[枪一闪523] 第二枪开火后未取得定格，保留弹着结算，角色", self._uuid, "轮", self._round,
                        "技能", self.SecondSkill, "动作", self.SecondAction, "目标", self._targetIds[2])
                end
            else
                self:ResetGunFlash("第二枪主体结束但未收到开火帧")
            end
        end
    elseif eventType == EWorldEvent.LockTargetChanged then
        if self._secondCameraTarget > 0 and self:IsGunFlashEnabled() then
            self:RefreshSecondGunFlashCamera()
        end
    elseif eventType == EWorldEvent.NpcDie then
        self:HandleGunFlashDeath(args)
    elseif eventType == EWorldEvent.NpcRevive then
        if args.NpcId == self._uuid or args.NpcId == self._targetIds[1] or args.NpcId == self._targetIds[2] or args.NpcId == self._sourceTarget then
            self:ResetGunFlash("关联实体复活，不沿用上一条生命")
        end
    elseif eventType == EWorldEvent.MissileDead then
        for stage = 1, 2 do
            if self._missileIds[stage] > 0 and args.MissileUUID == self._missileIds[stage] then
                self._shotFinished[stage] = true
                -- 表现弹的生命周期与已发射的伤害独立；完整取消仍由角色死亡、失控等本轮清理负责。
                if IsDebug then
                    XLog.Debug("[枪一闪523] 表现弹消失，保留已登记的伤害时刻，角色=" .. self._uuid .. "，阶段=" .. stage
                        .. "，子弹实例=" .. args.MissileUUID .. "，伤害时刻=" .. self._shotDueAt[stage])
                end
            end
        end
    else
        Base.HandleEvent(self, eventType, args)
    end
end

---@param dt number
function XBuffScript7100523:Update(dt)
    Base.Update(self, dt)
    if not self._active or self._terminated then
        return
    end
    if not self:IsGunFlashEnabled() then
        if self._state > 0 or self._sourceAction > 0 then
            self:ResetGunFlash("角色死亡、非主控或当前主Buff实例失效")
        end
        return
    end
    local now = self:Now()
    if self._state >= 2 then
        self:ProcessGunFlashShots()
    end
    if self._state == 3 and now >= self._windowDeadline
        and not self:RequestGunFlashSecond(self.SecondSkill, 0, 0) then
        self:ResetGunFlash("第二枪等待到期，无法预约接枪")
    end
    if now < self._nextPollAt then
        return
    end
    self._nextPollAt = now + self.ResultPollInterval
    if self._secondCameraTarget > 0 and not self._proxy:CheckNpc(self._secondCameraTarget) then
        self:ReleaseSecondGunFlashCamera("二枪目标已移除")
    end
    if self._sourceAction > 0 and self._state == 0 and now > self._sourceExpiresAt then
        self:ClearGunSnipeSource()
    end
    if self._state == 1 then
        if now >= self._windowDeadline then
            self:ResetGunFlash("首枪窗口超过安全上限")
        elseif self._sourceAction > 0 and now >= self._nextFirstTargetCheckAt then
            self._nextFirstTargetCheckAt = now + self.TargetScanInterval
            if not self:IsGunSnipeSourceCurrent() then
                self:ResetGunFlash("来源后坐力动作已退出")
            elseif self:FindGunFlashTarget(1, false) == 0 then
                self:ResetGunFlash("双圆心内已无合法敌人")
            elseif self._sourceSlowActive and self._proxy:GetPlayerCount() > 1 then
                self:ReleaseGunSnipeSlow("战斗加入其他玩家")
            end
        end
    elseif self._state >= 2 and self._roundDeadline > 0 and now >= self._roundDeadline then
        self:ResetGunFlash("动作或子弹结果等待超时")
    end
    if self._state == 5 then
        self:ProcessGunFlashBlasts()
    end
end

function XBuffScript7100523:CancelControl()
    self:ResetGunFlash("失去控制权")
    self._active = false
    self._skills[1] = false
    self._skills[2] = false
    if self._character then
        self._character:DetachGunFlash523(self, self._buffUUID)
    end
    Base.CancelControl(self)
end

function XBuffScript7100523:Terminate()
    self:ResetGunFlash("脚本卸载")
    self._active = false
    self._terminated = true
    self._skills[1] = false
    self._skills[2] = false
    if self._character then
        self._character:DetachGunFlash523(self, self._buffUUID)
    end
    self._character = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return number
function XBuffScript7100523:Now()
    return self._proxy:GetFightTime()
end

---@return boolean
function XBuffScript7100523:IsGunFlashEnabled()
    return self._active and not self._terminated and self._character and self._character:GetGunFlash523() == self
        and self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid)
        and self._proxy:GetLocalPlayerNpcId() == self._uuid and self._proxy:CheckBuffByKind(self._uuid, self.MainBuff)
end

---@param targetId number
---@param dead boolean
---@return userdata|boolean
---@return string|nil 被筛掉时的原因，用于首枪索敌诊断
function XBuffScript7100523:GetGunFlashEnemy(targetId, dead)
    if targetId <= 0 or targetId == self._uuid then
        return false, "无效编号或指挥官本人"
    end
    if not self._proxy:CheckNpc(targetId) then
        return false, "实体不存在"
    end
    if self._proxy:IsNpcDead(targetId) ~= dead then
        return false, "生死状态不符"
    end
    local kind = self._proxy:GetNpcKind(targetId)
    if kind ~= ENpcKind.NormalMonster and kind ~= ENpcKind.EliteMonster and kind ~= ENpcKind.BossMonster then
        return false, "NPC类型不符"
    end
    -- 7.0版本冲锋临时实现：保留关卡敌我关系和实体身份核对，等待语义等价的公开查询。
    local owner = self._proxy.Level:GetActor(self._uuid)
    local target = self._proxy.Level:GetActor(targetId)
    if not owner or not target then
        return false, "战斗实体不可读"
    end
    -- 临时运行时只读：代理没有双实体阵营关系判断，用当前正式工具函数，不以阵营不同冒充敌对。
    if not CS.StatusSyncFight.XNpcUtility.CheckTargetType(owner, target, CS.StatusSyncFight.ENpcTargetType.Enemy) then
        return false, "非敌对阵营"
    end
    return target
end

---@param stage number
---@param requireBroken boolean
---@return number
function XBuffScript7100523:FindGunFlashTarget(stage, requireBroken)
    local now = self:Now()
    if now >= self._scanAt + self.TargetScanInterval then
        self._scanIds = self._proxy:GetNpcList()
        self._scanAt = now
    end
    local center = self._proxy:GetNpcPosition(self._uuid)
    local centerX, centerY, centerZ = center.x, center.y, center.z
    local range = self.FirstPlayerTargetRange
    if stage == 2 then
        if self:GetGunFlashEnemy(self._targetIds[1], false) == self._targetActors[1] then
            local firstPosition = self._proxy:GetNpcPosition(self._targetIds[1])
            self._firstTargetPosition.x, self._firstTargetPosition.y, self._firstTargetPosition.z = firstPosition.x, firstPosition.y, firstPosition.z
        end
        centerX, centerY, centerZ = self._firstTargetPosition.x, self._firstTargetPosition.y, self._firstTargetPosition.z
        range = self.SecondTargetRange
    end
    local sourcePosition = stage == 1 and self._sourceDead and self._sourceDeathPosition or false
    local rangeSquared = range * range
    local sourceRangeSquared = self.SourceTargetRange * self.SourceTargetRange
    local bestId = 0
    local bestBroken = false
    local bestGauge = math.huge
    local bestDistance = math.huge
    local soleEnemyId = 0
    local aliveCount = 0
    for index = 1, #self._scanIds do
        local targetId = self._scanIds[index]
        if self:GetGunFlashEnemy(targetId, false) then
            aliveCount = aliveCount + 1
            soleEnemyId = targetId
            local position = self._proxy:GetNpcPosition(targetId)
            local dx, dy, dz = position.x - centerX, position.y - centerY, position.z - centerZ
            local distance = dx * dx + dy * dy + dz * dz
            local inRange = distance <= rangeSquared
            if sourcePosition and not inRange then
                local sx, sy, sz = position.x - sourcePosition.x, position.y - sourcePosition.y, position.z - sourcePosition.z
                inRange = sx * sx + sy * sy + sz * sz <= sourceRangeSquared
            end
            if inRange and (stage ~= 2 or targetId ~= self._targetIds[1]) then
                local broken = self._proxy:GetNpcInBrokenState(targetId)
                if not requireBroken or broken then
                    local gauge = self._proxy:GetNpcBreakGauge(targetId)
                    if bestId == 0 or broken and not bestBroken or broken == bestBroken and (gauge < bestGauge or gauge == bestGauge and (distance < bestDistance or distance == bestDistance and targetId < bestId)) then
                        bestId, bestBroken, bestGauge, bestDistance = targetId, broken, gauge, distance
                    end
                end
            end
        end
    end
    if bestId == 0 and stage == 2 and self.AllowRepeatOnlySoleEnemy and aliveCount == 1 and soleEnemyId == self._targetIds[1] then
        local position = self._proxy:GetNpcPosition(soleEnemyId)
        local dx, dy, dz = position.x - centerX, position.y - centerY, position.z - centerZ
        if dx * dx + dy * dy + dz * dz <= range * range and (not requireBroken or self._proxy:GetNpcInBrokenState(soleEnemyId)) then
            bestId = soleEnemyId
        end
    end
    return bestId
end

---@param stage number
---@param inputKey number 0预检或自动提交，1普攻，15蓝球，105处决
---@return boolean
function XBuffScript7100523:CanCastGunFlash(stage, inputKey)
    if not self:IsGunFlashEnabled() or stage ~= 1 and stage ~= 2 or self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.ForbidSkill) then
        return false
    end
    if stage == 1 and self._state ~= 1 or stage == 2 and self._state ~= 3 then
        return false
    end
    local buffId = stage == 1 and self.FirstQualificationBuff or self.SecondQualificationBuff
    if not self._proxy:CheckBuffByKind(self._uuid, buffId)
        or (stage == 1 or inputKey ~= 0) and self:Now() >= self._windowDeadline then
        return false
    end
    if stage == 1 and self._sourceAction > 0 and not self:IsGunSnipeSourceCurrent() then
        return false
    end
    if inputKey ~= 0 and inputKey ~= 1 and inputKey ~= 15 and inputKey ~= 105 then
        return false
    end
    if stage == 2 and inputKey == 105 and not self:HasGunFlashBrokenEnemy() then
        return false
    end
    -- 105额外检查可处决敌人存在，二枪目标仍使用该阶段的索敌规则。
    return self:FindGunFlashTarget(stage, stage == 1 and inputKey == 105) > 0
end

---@param stage number
---@param skill table
function XBuffScript7100523:BindGunFlashSkill(stage, skill)
    if stage == 1 or self:IsGunFlashSecondSelected(skill.SkillId) then
        self._skills[stage] = skill
        if stage == 2 then
            self.SecondAction = skill.GunFlashAction
        end
    end
end

---@param skillId number
---@return boolean
function XBuffScript7100523:IsGunFlashSecondSelected(skillId)
    return self.SecondSkill > 0 and skillId == self.SecondSkill
end

---@param skillId number
---@return boolean
function XBuffScript7100523:CanStartGunFlashSecond(skillId)
    return self._state == 6 and self._secondReadyToStart and self:IsGunFlashSecondSelected(skillId)
        and self:IsGunFlashEnabled() and self._proxy:CheckBuffByKind(self._uuid, self.SecondQualificationBuff)
end

---@param skillId number
---@param castId number 手动接枪的正式技能批次，超时自动接枪为0
---@param inputKey number
---@return boolean
function XBuffScript7100523:RequestGunFlashSecond(skillId, castId, inputKey)
    if not self:IsGunFlashSecondSelected(skillId) or not self:CanCastGunFlash(2, inputKey)
        or not self._proxy:CheckNpcCurrentAction(self._uuid, self.FirstAction)
        or self._proxy:GetNpcSkillActionCastId(self._uuid, self.FirstAction) ~= self._actionCastIds[1] then
        return false
    end
    self._state = 6
    self._skillCastIds[2] = castId
    self._secondInputKey = inputKey
    self._roundDeadline = self:Now() + self.ResultTimeoutSeconds
    -- 保留591供B/C/D的正式动作条件使用。按钮可用性由等待阶段控制。
    self._proxy:ChangeBuffTimeByTemplateIdOptimise(self.SecondQualificationBuff, self.SecondHandoffGraceSeconds, 0, 0)
    self:ReleaseGunFlashPose("已确认第二枪，首枪继续播放")
    if IsDebug then
        XLog.Debug("[枪一闪523] 接枪已确认，续播首枪等1.17秒换位，角色", self._uuid, "轮", self._round,
            "首枪动作", self.FirstAction, "首枪批次", self._actionCastIds[1], "技能", skillId, "技能批次", castId,
            "按键", inputKey, "首枪目标", self._targetIds[1])
    end
    return self._state == 6
end

---@param stage number
---@param castId number
---@param inputKey number
---@return number
function XBuffScript7100523:BeginGunFlash(stage, castId, inputKey)
    if castId <= 0 then
        return 0
    end
    local firstShot = stage == 1
    local ready
    if firstShot then
        ready = self:CanCastGunFlash(stage, inputKey)
    else
        ready = self:CanStartGunFlashSecond(self.SecondSkill) and inputKey == self._secondInputKey
            and (self._skillCastIds[2] == 0 or self._skillCastIds[2] == castId)
    end
    if not ready then
        if IsDebug then
            XLog.Warning("[枪一闪523] 起手拒绝，角色=" .. self._uuid .. "，阶段=" .. stage .. "，技能批次=" .. castId .. "，按键=" .. inputKey .. "，状态=" .. self._state)
        end
        return 0
    end
    local targetId = firstShot and self:FindGunFlashTarget(1, inputKey == 105) or self._targetIds[2]
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target or not firstShot and target ~= self._targetActors[2] then
        return 0
    end
    self._targetIds[stage] = targetId
    self._targetActors[stage] = target
    self._skillCastIds[stage] = castId
    self._actionCastIds[stage] = 0
    self._state = firstShot and 2 or 4
    self._secondReadyToStart = false
    self._roundDeadline = self:Now() + self.ResultTimeoutSeconds
    if firstShot then
        local position = self._proxy:GetNpcPosition(targetId)
        self._firstTargetPosition.x, self._firstTargetPosition.y, self._firstTargetPosition.z = position.x, position.y, position.z
    end
    -- 此处只锁定业务目标；阶段Buff保留到正式动作真正起手，避免释放条件在移除后失败。
    if IsDebug then
        XLog.Debug("[枪一闪523] 正式技能提交，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，技能=" .. (stage == 1 and self.FirstSkill or self.SecondSkill) .. "，批次=" .. castId .. "，目标=" .. targetId .. "，按键=" .. inputKey)
    end
    return targetId
end

---@param stage number
---@param castId number
---@param aborted boolean
---@param skillId number|nil 二枪共用脚本需提供实际技能编号
function XBuffScript7100523:OnGunFlashSkillFinish(stage, castId, aborted, skillId)
    if self._skillCastIds[stage] ~= castId or stage == 2 and skillId ~= self.SecondSkill then
        return
    end
    if aborted and not self._isTransitioning
        and (stage == 1 and self._state == 2 or stage == 2 and (self._state == 4 or self._state == 6)) then
        if stage == 2 and self._shotFired[2] then
            self:FinishGunFlashRecoil("第二枪开火后正式技能中断")
        else
            self:ResetGunFlash("正式技能起手失败或被中断，阶段=" .. stage)
        end
    end
end

---@param stage number
function XBuffScript7100523:GrantGunFlashQualification(stage)
    self._state = stage == 1 and 1 or 3
    self._windowDeadline = self:Now() + (stage == 1 and self.FirstWindowSeconds or self.SecondWaitSeconds)
    self._grantStage = stage
    self._proxy:ApplyMagic(self._uuid, self._uuid, stage == 1 and self.FirstQualificationBuff or self.SecondQualificationBuff, self._proxy:GetBuffLevel())
    self._grantStage = 0
    if IsDebug then
        XLog.Debug("[枪一闪523] 开放资格，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，Buff=" .. (stage == 1 and self.FirstQualificationBuff or self.SecondQualificationBuff)
            .. "，可操作=" .. (stage == 1 and self.FirstWindowSeconds or self.SecondWaitSeconds) .. "秒")
    end
end

---@param args userdata 正式Action主体结束事件，32002按本人投递
function XBuffScript7100523:HoldGunFlashFirstPose(args)
    if args.LauncherNpcUUID ~= self._uuid or not self:IsGunFlashEnabled() or args.IsAbort
        or self._state ~= 2 or args.SkillActionId ~= self.FirstAction
        or args.SkillActionCastId ~= self._actionCastIds[1] or args.SkillCastId ~= self._skillCastIds[1] then
        return
    end
    if not self._shotFired[1] then
        self:ResetGunFlash("首枪主体结束但未收到正式开火通知，禁止定格")
        return
    end
    if self._poseHoldRequested or self._poseHoldBuffUUID > 0 then
        return
    end
    -- 32002在开枪帧之后、首枪后摇开始时派发。放开首枪输出轨以受理接枪请求，保留当前动作继续播。
    if not self:HoldGunFlashPose(1) then
        if self._state == 2 then
            self:ResetGunFlash("首枪定格配置缺失或未能生效")
        end
        return
    end
    if self._skills[1] then
        self._skills[1]:ReleaseGunFlashCast(self._skillCastIds[1])
    end
    -- 把抽中的切片移到未使用区间的首位。正式起手前只交换位置，不推进已使用数量。
    local candidates = self.SecondSkillCandidates
    local nextIndex = self._secondSkillCycleCount + 1
    local selectedIndex = self._proxy:Random(nextIndex, #candidates)
    candidates[nextIndex], candidates[selectedIndex] = candidates[selectedIndex], candidates[nextIndex]
    self.SecondSkill = candidates[nextIndex]
    self:GrantGunFlashQualification(2)
    if IsDebug then
        XLog.Debug("[枪一闪523] 首枪到达0.60秒定格等输入，角色", self._uuid, "轮", self._round, "动作", self.FirstAction,
            "批次", self._actionCastIds[1], "目标", self._targetIds[1], "定格实例", self._poseHoldBuffUUID,
            "等待秒数", self.SecondWaitSeconds, "抽中第二枪技能", self.SecondSkill)
    end
end

---@param stage number
---@return boolean
function XBuffScript7100523:HoldGunFlashPose(stage)
    local state = self._state
    local activeRound = self._round
    self._poseHoldActionPending = true
    self._poseHoldRequested = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, self.PoseHoldBuff, 1)
    self._poseHoldRequested = false
    if self._state ~= state or self._round ~= activeRound then
        return false
    end
    if self._poseHoldBuffUUID <= 0 then
        XLog.Error("[枪一闪523] 定格Buff未取得，角色", self._uuid, "轮", self._round, "阶段", stage,
            "动作", stage == 1 and self.FirstAction or self.SecondAction, "批次", self._actionCastIds[stage],
            "目标", self._targetIds[stage], "Buff", self.PoseHoldBuff)
        return false
    end
    if stage == 2 and IsDebug then
        XLog.Debug("[枪一闪523] 第二枪末姿势已定格等待弹着，角色", self._uuid, "轮", self._round, "技能", self.SecondSkill,
            "动作", self.SecondAction, "批次", self._actionCastIds[2], "目标", self._targetIds[2],
            "定格实例", self._poseHoldBuffUUID, "弹着时刻", self._shotDueAt[2])
    end
    return true
end

---@param reason string
function XBuffScript7100523:ReleaseGunFlashPose(reason)
    local buffUUID = self._poseHoldBuffUUID
    self._poseHoldBuffUUID = 0
    self._poseHoldRequested = false
    self:RemoveGunFlashBuffInstance(self._uuid, buffUUID)
    if IsDebug and buffUUID > 0 then
        XLog.Debug("[枪一闪523] 解除本轮定格，角色", self._uuid, "轮", self._round, "首枪动作", self.FirstAction,
            "二枪动作", self.SecondAction, "目标1", self._targetIds[1], "目标2", self._targetIds[2],
            "Buff", self.PoseHoldBuff, "实例", buffUUID, "原因", reason)
    end
end

---@param eventType number
---@param args userdata
function XBuffScript7100523:HandleGunFlashAction(eventType, args)
    if args.LauncherId ~= self._uuid or not self:IsGunFlashEnabled() then
        return
    end
    local actionId = args.SkillActionId
    if eventType == EWorldEvent.NpcExitAction then
        if actionId == 7000039 or actionId == 7000040 or actionId == 7000041 or actionId == 7000050 or actionId == 7000053 or actionId == 7000056 or actionId == 7000059 then
            if self._proxy:CheckBuffByKind(self._uuid, 7000004) then
                self._aimExitTime = self:Now()
            end
        end
        if actionId == self._sourceAction and not self:IsGunSnipeSourceCurrent() then
            if self._state == 1 then
                self:ResetGunFlash(args.IsAbort and "来源后坐力被打断" or "来源后坐力播放结束")
            elseif self._state == 0 then
                if IsDebug and actionId == self.GunSnipeAction and self._sourceReady and not self._sourceDead then
                    XLog.Debug("[枪一闪523] 原生枪狙杀退出时未确认目标死亡，未发放词缀首枪资格，角色", self._uuid,
                        "动作", actionId, "批次", self._sourceCastId, "目标", self._sourceTarget, "资格", self.FirstQualificationBuff, "动作中断", args.IsAbort)
                end
                self:ClearGunSnipeSource()
            end
        end
        if actionId == self.FirstAction and (self._state == 3 or self._state == 6) then
            -- 退出事件没有动作批次字段；引擎正常退出会先清CurrentSkillAction再派发。
            -- 若当前仍是本轮首枪，说明并未真正退出，不能让迟到通知撤掉本轮定格资格。
            if self._proxy:CheckNpcCurrentAction(self._uuid, self.FirstAction)
                and self._proxy:GetNpcSkillActionCastId(self._uuid, self.FirstAction) == self._actionCastIds[1] then
                if IsDebug then
                    XLog.Warning("[枪一闪523] 忽略未退出当前首枪的旧通知，角色=" .. self._uuid .. "，轮=" .. self._round
                        .. "，动作=" .. self.FirstAction .. "，当前批次=" .. self._actionCastIds[1] .. "，目标=" .. self._targetIds[1])
                end
                return
            end
            self:ResetGunFlash(self._state == 3 and "首枪在定格等按键时退出或被打断" or "首枪在换位帧前退出或被打断")
        elseif actionId == self.FirstAction and self._state == 2 then
            if args.IsAbort and not self._isTransitioning then
                self:ResetGunFlash("第一枪动作被中断")
            elseif self._shotFired[1] then
                self:ResetGunFlash("首枪已退出但未收到主体结束定格事件，检查动作后摇与32002派发")
            else
                self:ResetGunFlash("第一枪结束但未收到正式开火通知")
            end
        elseif actionId == self.SecondAction and self._state == 4 and not self._isTransitioning then
            if self._proxy:CheckNpcCurrentAction(self._uuid, self.SecondAction)
                and self._proxy:GetNpcSkillActionCastId(self._uuid, self.SecondAction) == self._actionCastIds[2] then
                return
            end
            if self._shotFired[2] then
                self:FinishGunFlashRecoil("第二枪开火后动作提前退出")
            else
                self:ResetGunFlash("第二枪开火前动作退出")
            end
        elseif actionId == self.RecoilAction and self._state == 5 then
            self:FinishGunFlashRecoil(args.IsAbort and "97动作被中断" or "97动作播放结束")
        end
        return
    end
    if eventType == EWorldEvent.NpcCastActionBefore then
        if (actionId == 7000111 or actionId == 7000112) and self._state == 0 and self._aimExitTime == self:Now() and self._proxy:CheckBuffByKind(self._uuid, 7000004) then
            self._preparedSourceAction = actionId
            self._preparedSourceTarget = args.TargetId
            self._preparedSourceTime = self:Now()
        end
        return
    end
    if args.IsAbort then
        return
    end
    if actionId == self.RecoilAction and self._state == 5 then
        self._recoilActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    end
    if self._state == 0 and (actionId == self.GunSnipeAction or actionId == self._preparedSourceAction and self._preparedSourceTime == self:Now() and args.TargetId == self._preparedSourceTarget) then
        local target = self:GetGunFlashEnemy(args.TargetId, false)
        if target then
            self:ClearGunSnipeSource()
            self._sourceAction = actionId
            self._sourceTarget = args.TargetId
            self._sourceActor = target
            self._sourceCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
            self._sourceExpiresAt = self:Now() + self.SourceTimeoutSeconds
            if IsDebug then
                local startPosition = self._sourceStartPlayerPosition
                startPosition.x, startPosition.y, startPosition.z = self._proxy:GetNpcPositionOptimise(self._uuid)
                XLog.Debug("[枪一闪523] 枪狙杀来源起手，角色=" .. self._uuid .. "，动作=" .. actionId .. "，批次=" .. self._sourceCastId .. "，目标=" .. self._sourceTarget .. "；等待真实死亡和后摇节点")
            end
        end
    end
    local stage = actionId == self.FirstAction and 1 or actionId == self.SecondAction and 2 or 0
    if stage > 0 and self._state == (stage == 1 and 2 or 4) and self._actionCastIds[stage] == 0 then
        local hasAction, skillId, skillCastId, currentAction, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        if not hasAction or currentAction ~= actionId or skillCastId ~= self._skillCastIds[stage]
            or skillId ~= (stage == 1 and self.FirstSkill or self.SecondSkill) then
            return
        end
        if stage == 1 then
            self:ReleaseGunSnipeSlow("首枪动作真正开始")
            self:RemoveGunFlashCameraBuffs("首枪起手，转入动作越肩镜头", self.FirstWindowCameraBuffKinds)
        else
            self._poseHoldActionPending = false
        end
        self._actionCastIds[stage] = actionCastId
        self._isTransitioning = true
        self:RemoveGunFlashBuffInstance(self._uuid, self._stageBuffUUIDs[stage])
        self._stageBuffUUIDs[stage] = 0
        self._isTransitioning = false
        if not self:AcquireGunFlashLock(stage) then
            self:ResetGunFlash("本轮目标锁血未取得，禁止继续发弹，阶段=" .. stage)
            return
        end
        if stage == 1 then
            -- 正式起手和锁血均成立，现有0.20秒开火帧将读取换位后的坐标。
            self:TeleportGunFlash(1)
        else
            self:StartSecondGunFlashCamera()
            local count = self._secondSkillCycleCount + 1
            local total = #self.SecondSkillCandidates
            self._secondSkillCycleCount = count % total
            if IsDebug then
                XLog.Debug("[枪一闪523] 二枪切片计数，角色", self._uuid, "轮", self._round, "技能", skillId, "动作", actionId,
                    "动作批次", actionCastId, "目标", self._targetIds[2], "本组已触发", count, "本组总数", total)
            end
        end
        if IsDebug then
            XLog.Debug("[枪一闪523] 动作真正开始并消费资格，角色", self._uuid, "轮", self._round, "阶段", stage,
                "技能", skillId, "技能批次", skillCastId, "动作", actionId, "动作批次", actionCastId, "目标", self._targetIds[stage])
            if stage == 2 then
                local x, y, z = self._proxy:GetNpcPositionOptimise(self._uuid)
                XLog.Debug("[枪一闪523] 二枪起手位置，角色", self._uuid, "轮", self._round, "动作", actionId, "批次", actionCastId,
                    "二枪目标", self._targetIds[2], "坐标", x, y, z)
            end
        end
    end
end

---@param args userdata
function XBuffScript7100523:HandleGunFlashFrame(args)
    if args.LauncherUUID ~= self._uuid or not self:IsGunFlashEnabled() then
        return
    end
    if args.EventName == self.SourceReadyEventName and args.SkillActionId == self._sourceAction and args.SkillActionCastId == self._sourceCastId then
        if self._state ~= 0 or self._sourceReady then
            return
        end
        self._sourceReady = true
        if IsDebug then
            XLog.Debug("[枪一闪523] 来源后摇节点到达，角色=" .. self._uuid .. "，动作=" .. self._sourceAction .. "，帧事件=" .. args.KeyframeId .. "，目标=" .. self._sourceTarget .. "，真实死亡=" .. tostring(self._sourceDead))
        end
        self:TryOpenGunFlashFirstWindow()
        return
    end
    if args.EventName == self.FirstTeleportEventName then
        if self._state == 6 and not self._secondReadyToStart and args.SkillActionId == self.FirstAction
            and args.SkillActionCastId == self._actionCastIds[1] then
            self:SubmitGunFlashSecond()
        end
        return
    end
    if args.EventName == self.RecoilBlastEventName then
        if self._state == 5 and not self._recoilBlastReady and not self._recoilEnded and self._recoilActionCastId > 0
            and args.SkillActionId == self.RecoilAction and args.SkillActionCastId == self._recoilActionCastId then
            self._recoilBlastReady = true
            if IsDebug then
                XLog.Debug("[枪一闪523] 97到达正式爆炸帧，角色", self._uuid, "轮", self._round, "动作", args.SkillActionId,
                    "批次", args.SkillActionCastId, "帧事件", args.KeyframeId, "目标1", self._targetIds[1], "目标2", self._targetIds[2])
            end
        end
        return
    end
    local stage = args.EventName == self.FirstFireEventName and 1 or args.EventName == self.SecondFireEventName and 2 or 0
    if stage == 0 or self._state ~= (stage == 1 and 2 or 4) or args.SkillActionId ~= (stage == 1 and self.FirstAction or self.SecondAction) or args.SkillActionCastId ~= self._actionCastIds[stage] or self._shotFired[stage] then
        return
    end
    self._shotFired[stage] = true
    if not self:LaunchGunFlashVisualMissile(stage) then
        self:ResetGunFlash("正式开火节点未能创建固定终点表现弹，阶段=" .. stage)
    end
end

function XBuffScript7100523:StartGunFlashRecoil()
    -- 到达固定点的伤害已调用完。先切阶段并解除二枪定格，再提交97。
    self._state = 5
    self._isTransitioning = true
    self._poseHoldActionPending = false
    self:ReleaseSecondGunFlashCamera("第二枪弹着，准备播放97后坐力")
    self:ReleaseGunFlashPose("第二枪弹着，准备播放97后坐力")
    local skill = self._skills[2]
    local switched = false
    if skill then
        -- 使用二枪实际目标的当前位置。实体失效时，用二枪发弹时登记的终点维持后坐力方向。
        local lastShotPosition = self._shotTargetPositions[2]
        local targetX, targetY, targetZ = lastShotPosition.x, lastShotPosition.y, lastShotPosition.z
        local targetId = self._targetIds[2]
        local target = self:GetGunFlashEnemy(targetId, false)
        if target and target == self._targetActors[2] then
            targetX, targetY, targetZ = self._proxy:GetNpcPositionOptimise(targetId)
        end
        switched = skill:CastGunFlashRecoil(self._skillCastIds[2], targetX, targetY, targetZ)
    end
    self._isTransitioning = false
    if self._state ~= 5 then
        return
    end
    if not switched then
        XLog.Error("[枪一闪523] 第二枪抵达后97播放失败，角色", self._uuid, "轮", self._round, "技能", self.SecondSkill,
            "动作", self.RecoilAction, "目标", self._targetIds[2])
        self:FinishGunFlashRecoil("97提交失败，保留已发射结算")
    elseif IsDebug then
        XLog.Debug("[枪一闪523] 第二枪抵达后切入97，角色", self._uuid, "轮", self._round, "动作", self.RecoilAction,
            "批次", self._recoilActionCastId, "目标", self._targetIds[2], "有效命中", self._shotHit[2])
    end
end

---@param reason string
function XBuffScript7100523:FinishGunFlashRecoil(reason)
    -- 已发射的表现弹与伤害时间继续有效。后摇提前结束时，二段仍须等两发结算完成。
    self._state = 5
    self._recoilEnded = true
    self._poseHoldActionPending = false
    self:ReleaseSecondGunFlashCamera(reason)
    self:ReleaseGunFlashPose(reason)
    if self._skills[2] then
        self._skills[2]:ReleaseGunFlashCast(self._skillCastIds[2])
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 后坐力阶段结束，角色", self._uuid, "轮", self._round, "目标1", self._targetIds[1],
            "目标2", self._targetIds[2], "到达爆炸帧", self._recoilBlastReady, "原因", reason)
    end
end

---@param args userdata
function XBuffScript7100523:HandleGunFlashDamage(args)
    if args.LauncherId ~= self._uuid or not self:IsGunFlashEnabled() or self._isClearing then
        return
    end
    -- 本效果两个伤害Magic专用；ApplyMagic没有原子弹的动作上下文，以本轮正在结算的阶段精确认领。
    local stage = self._applyingStage
    if stage == 0 or args.MagicId ~= self._applyingMagic or args.TargetId ~= self._targetIds[stage]
        or self._targetActors[stage] ~= self._proxy.Level:GetActor(args.TargetId) then
        return
    end
    local damage = args.PhysicalDamage + args.ElementDamage
    local lifeBefore, shieldBefore
    if args.MagicId == self.ShotDamage then
        lifeBefore, shieldBefore = self._shotLifeBefore[stage], self._shotShieldBefore[stage]
        if damage > 0 or args.RealDamage > 0 then
            self:ConfirmGunFlashHit(stage, args.TargetId)
        end
    elseif args.MagicId == self.BlastDamage then
        lifeBefore, shieldBefore = self._blastLifeBefore[stage], self._blastShieldBefore[stage]
        self._blastHit[stage] = damage > 0 or args.RealDamage > 0 or self._blastHit[stage]
    else
        return
    end
    -- 护盾消耗按实际前后总值与正式变化事件计算：剔除Hurt配对的汇总Change，保留破盾回调增盾/移盾的变化。
    -- 不减全部护盾，也不把GetValueByType的完全相等判断冒充伤害时的按位匹配。
    local absorbed = math.max(0, shieldBefore + self._protectorChange - self._protectorHurtChange - self._proxy:GetNpcProtector(args.TargetId))
    local ownerStage = stage == 2 and args.TargetId == self._targetIds[1] and 1 or stage
    if damage > 0 and lifeBefore > 0 and damage - absorbed >= lifeBefore and self._lockUUIDs[ownerStage] > 0 then
        self._lethalMagic[ownerStage] = args.MagicId
        if IsDebug then
            XLog.Debug("[枪一闪523] 记录被本轮锁血延迟的致死伤害，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，目标=" .. args.TargetId
                .. "，Magic=" .. args.MagicId .. "，伤害=" .. damage .. "，扣前血量=" .. lifeBefore .. "，实际护盾吸收=" .. absorbed)
        end
    end
end

---@param args userdata
function XBuffScript7100523:HandleGunFlashBreak(args)
    if args.LauncherId ~= self._uuid or not self:IsGunFlashEnabled() or args.BreakValue <= 0 or self._isClearing then
        return
    end
    local stage = self._applyingStage
    if stage == 0 or args.MagicId ~= self._applyingMagic or args.TargetId ~= self._targetIds[stage]
        or self._targetActors[stage] ~= self._proxy.Level:GetActor(args.TargetId) then
        return
    end
    if args.MagicId == self.ShotDamage then
        self:ConfirmGunFlashHit(stage, args.TargetId)
    elseif args.MagicId == self.BlastDamage then
        self._blastHit[stage] = true
    end
end

---@param stage number
---@param targetId number
function XBuffScript7100523:ConfirmGunFlashHit(stage, targetId)
    if self._shotHit[stage] then
        return
    end
    self._shotHit[stage] = true
    if stage == 2 and targetId == self._targetIds[1] and self._freezeUUIDs[1] > 0 then
        return
    end
    if self:GetGunFlashEnemy(targetId, false) then
        self._freezeRequested[stage] = true
        self._proxy:ApplyMagic(self._uuid, targetId, self.FreezeBuff, self._proxy:GetBuffLevel())
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 有效伤害或削韧命中，角色=" .. self._uuid .. "，阶段=" .. stage .. "，动作=" .. (stage == 1 and self.FirstAction or self.SecondAction)
            .. "，批次=" .. self._actionCastIds[stage] .. "，目标=" .. targetId .. "，定身实例=" .. self._freezeUUIDs[stage])
    end
end

---@param args userdata
function XBuffScript7100523:HandleGunFlashDeath(args)
    if args.NpcId == self._uuid then
        self:ResetGunFlash("指挥官死亡")
        return
    end
    if self._secondCameraTarget > 0 and args.NpcId == self._secondCameraTarget then
        self:ReleaseSecondGunFlashCamera("二枪目标死亡")
    end
    if args.KillerUUID ~= self._uuid or not self:IsGunFlashEnabled() or not self:GetGunFlashEnemy(args.NpcId, true) then
        return
    end
    if self._state == 0 and not self._sourceDead and args.NpcId == self._sourceTarget
        and self._sourceActor == self._proxy.Level:GetActor(args.NpcId) and self:Now() <= self._sourceExpiresAt
        and (self._sourceAction == self.GunSnipeAction and args.MagicId == self.GunSnipeDamage
            or (self._sourceAction == 7000111 or self._sourceAction == 7000112) and args.MagicId == self.AdsorbExecutionDamage) then
        local position = self._proxy:GetNpcPosition(args.NpcId)
        self._sourceDeathPosition.x, self._sourceDeathPosition.y, self._sourceDeathPosition.z = position.x, position.y, position.z
        self._sourceDead = true
        if IsDebug then
            local deathPlayerPosition = self._sourceDeathPlayerPosition
            deathPlayerPosition.x, deathPlayerPosition.y, deathPlayerPosition.z = self._proxy:GetNpcPositionOptimise(self._uuid)
            XLog.Debug("[枪一闪523] 本人来源枪狙杀真实死亡，角色=" .. self._uuid .. "，动作=" .. self._sourceAction .. "，批次=" .. self._sourceCastId .. "，目标=" .. args.NpcId .. "，死亡Magic=" .. args.MagicId .. "，后摇已到=" .. tostring(self._sourceReady))
        end
        self:TryOpenGunFlashFirstWindow()
    end
    if args.MagicId == self.QuickSnipeDeathMagic then
        for stage = 1, 2 do
            if args.NpcId == self._targetIds[stage] and self._targetActors[stage] == self._proxy.Level:GetActor(args.NpcId) and self._deathRequested[stage] and not self._deathConfirmed[stage] then
                self._deathConfirmed[stage] = true
                self:PublishGunFlashExecution(stage)
                return
            end
        end
    end
end

function XBuffScript7100523:ProcessGunFlashBlasts()
    if not self._shotDamageCompleted[1] or not self._shotDamageCompleted[2] or not (self._recoilBlastReady or self._recoilEnded) then
        return
    end
    -- 两发完成且97到达爆炸帧，才在锁血保护内结算二段，再一起解除锁血和处理死亡。
    if not self._finalized then
        for stage = 1, 2 do
            local targetId = self._targetIds[stage]
            if (stage == 1 or targetId ~= self._targetIds[1]) and (self._shotHit[stage] or stage == 1 and targetId == self._targetIds[2] and self._shotHit[2]) and not self._blastRequested[stage]
                and self:GetGunFlashEnemy(targetId, false) == self._targetActors[stage] then
                self._blastRequested[stage] = true
                self._blastLifeBefore[stage] = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
                self._blastShieldBefore[stage] = self._proxy:GetNpcProtector(targetId)
                local blastPosition = self._proxy:GetNpcPosition(targetId)
                local blastX, blastY, blastZ = blastPosition.x, blastPosition.y + self.BlastEffectHeight, blastPosition.z
                self._protectorChange, self._protectorHurtChange = 0, 0
                self._applyingStage, self._applyingMagic = stage, self.BlastDamage
                self._proxy:ApplyMagic(self._uuid, targetId, self.BlastDamage, self._proxy:GetBuffLevel())
                self._applyingStage, self._applyingMagic = 0, 0
                if self._blastHit[stage] then
                    self._proxy:CreateCommonEffectOptimise(self.BlastEffect, blastX, blastY, blastZ, 0, 0, 0)
                end
                if IsDebug then
                    XLog.Debug("[枪一闪523] 请求独立二段伤害，角色", self._uuid, "轮", self._round, "阶段", stage,
                        "目标", targetId, "Magic", self.BlastDamage, "播放爆点", self._blastHit[stage])
                end
            end
        end
        self._finalized = true
        for stage = 1, 2 do
            self:RemoveGunFlashBuffInstance(self._targetIds[stage], self._lockUUIDs[stage])
            self._lockUUIDs[stage] = 0
        end
        if IsDebug then
            XLog.Debug("[枪一闪523] 两枪与二段结清，统一解除本人锁血，角色=" .. self._uuid .. "，轮=" .. self._round .. "，目标1=" .. self._targetIds[1] .. "，目标2=" .. self._targetIds[2])
        end
    end
    local allResolved = true
    for stage = 1, 2 do
        local targetId = self._targetIds[stage]
        if (stage == 1 or targetId ~= self._targetIds[1]) and self:GetGunFlashEnemy(targetId, false) == self._targetActors[stage] then
            local broken = self._blastHit[stage] and self._proxy:GetNpcInBrokenState(targetId)
            if not self._deathRequested[stage] and (broken or self._lethalMagic[stage] > 0) then
                if not self._proxy:CheckNpcFlag(targetId, ENpcFlag.LockLife) then
                    self._deathRequested[stage] = true
                    local magic = broken and self.QuickSnipeDeathMagic or self._lethalMagic[stage]
                    self._proxy:NpcDie(targetId, magic, self._uuid)
                    if IsDebug then
                        XLog.Debug("[枪一闪523] 两枪统一请求死亡，角色=" .. self._uuid .. "，目标=" .. targetId .. "，破韧斩杀=" .. tostring(broken) .. "，死亡Magic=" .. magic)
                    end
                end
                allResolved = false
            elseif self._deathRequested[stage] then
                allResolved = false
            end
        end
    end
    if allResolved and self._recoilEnded then
        self:ResetGunFlash("97后摇、两枪定时伤害和统一死亡结算完成")
    end
end

---@param stage number
function XBuffScript7100523:PublishGunFlashExecution(stage)
    if not self._deathConfirmed[stage] or self._executionPublished[stage] then
        return
    end
    -- 先登记，防止成功事件同步回调重复投放本轮奖励。
    self._executionPublished[stage] = true
    local targetId = self._targetIds[stage]
    self._proxy:FightRewardDropPercent(self._uuid, targetId, self.RewardDropPercent, self.RewardIndependentOfPool)
    if IsDebug then
        XLog.Debug("[枪一闪523] 真实快速狙杀请求额外UT掉包，角色=" .. self._uuid .. "，轮=" .. self._round .. "，目标=" .. targetId
            .. "，死亡Magic=" .. self.QuickSnipeDeathMagic .. "，比例=" .. self.RewardDropPercent .. "，独立奖励池=" .. tostring(self.RewardIndependentOfPool))
    end
    local payload = self._successPayload
    payload.LauncherUUID = self._uuid
    payload.TargetUUID = self._targetIds[stage]
    payload.SkillId = self.SecondSkill
    payload.SkillCastId = self._skillCastIds[2]
    payload.SkillActionId = self.RecoilAction
    payload.SkillActionCastId = self._recoilActionCastId
    payload.DeathMagicId = self.QuickSnipeDeathMagic
    self._proxy:DispatchLuaEvent(ELuaEventTarget.NpcAllScript, self.SuccessEvent, payload)
    if IsDebug then
        XLog.Debug("[枪一闪523] 快速狙杀成功通知，角色=" .. self._uuid .. "，目标=" .. targetId .. "，事件=" .. self.SuccessEvent)
    end
end

function XBuffScript7100523:StartSecondGunFlashCamera()
    if self._secondCameraTarget > 0 then
        return
    end
    local proxy = self._proxy
    local targetId = self._targetIds[2]
    self:RemoveGunFlashCameraBuffs("二枪起手，解除首枪自定义镜头")
    local previousTarget = proxy:GetNpcFocusTarget(self._uuid)
    -- 先结束手动拖镜，再建立聚焦。重置初始朝向时，用角色到二枪目标的方向抵消动作转角。
    proxy:SetCameraOpEnable(false)
    local x, _, z = proxy:GetNpcPositionOptimise(self._uuid)
    local targetX, _, targetZ = proxy:GetNpcPositionOptimise(targetId)
    local _, yaw = proxy:GetNpcRotationOptimise(self._uuid)
    local yawOffset = 0
    if targetX ~= x or targetZ ~= z then
        yawOffset = (math.deg(math.atan(targetX - x, targetZ - z)) - yaw + 180) % 360 - 180
    end
    proxy:ResetCameraOptimise(false, yawOffset, true, 0)
    if previousTarget ~= targetId and not proxy:SetNpcFocusTarget(self._uuid, targetId) then
        proxy:SetCameraOpEnable(true)
        XLog.Error("[枪一闪523] 二枪镜头锁定失败，角色", self._uuid, "轮", self._round, "技能", self.SecondSkill,
            "动作批次", self._actionCastIds[2], "目标", targetId)
        return
    end
    self._secondCameraTarget = targetId
    self._secondCameraPreviousTarget = previousTarget
    if IsDebug then
        XLog.Debug("[枪一闪523] 二枪镜头锁定实际射击目标，角色", self._uuid, "轮", self._round, "技能", self.SecondSkill,
            "动作批次", self._actionCastIds[2], "目标", targetId, "原镜头目标", previousTarget)
    end
end

function XBuffScript7100523:RefreshSecondGunFlashCamera()
    local proxy = self._proxy
    local targetId = self._secondCameraTarget
    local currentTarget = proxy:GetNpcFocusTarget(self._uuid)
    if currentTarget == targetId then
        return
    end
    -- 锁定系统会先刷新常规目标，再派发同一事件给Lua。退出演出时应交还给最新锁定。
    self._secondCameraPreviousTarget = currentTarget
    if not proxy:SetNpcFocusTarget(self._uuid, targetId) then
        self:ReleaseSecondGunFlashCamera("锁定刷新时二枪目标已失效")
    elseif IsDebug then
        XLog.Debug("[枪一闪523] 二枪保持镜头锁定，角色", self._uuid, "轮", self._round, "动作批次",
            self._actionCastIds[2], "射击目标", targetId, "更新后的常规镜头目标", currentTarget)
    end
end

---@param reason string
function XBuffScript7100523:ReleaseSecondGunFlashCamera(reason)
    local targetId = self._secondCameraTarget
    local previousTarget = self._secondCameraPreviousTarget
    self._secondCameraTarget = 0
    self._secondCameraPreviousTarget = 0
    self:RemoveGunFlashCameraBuffs(reason, self.SecondGunFlashCameraBuffKinds)
    if targetId == 0 then
        return
    end
    local proxy = self._proxy
    local restoredTarget = 0
    if proxy:CheckNpc(self._uuid) then
        local currentTarget = proxy:GetNpcFocusTarget(self._uuid)
        restoredTarget = currentTarget
        -- 若后续流程已经绑定别的目标，保留这一绑定。
        if currentTarget == targetId or currentTarget == 0 and not proxy:CheckNpc(targetId) then
            if previousTarget > 0 and not proxy:IsNpcDead(previousTarget)
                and (previousTarget == currentTarget or proxy:SetNpcFocusTarget(self._uuid, previousTarget))
            then
                restoredTarget = previousTarget
            else
                proxy:RemoveNpcFocusTarget(self._uuid)
                restoredTarget = 0
            end
        end
    end
    proxy:SetCameraOpEnable(true)
    if IsDebug then
        XLog.Debug("[枪一闪523] 二枪镜头恢复，角色", self._uuid, "轮", self._round, "技能", self.SecondSkill,
            "动作批次", self._actionCastIds[2], "射击目标", targetId, "恢复目标", restoredTarget, "原因", reason)
    end
end

---@param reason string
---@param buffKinds number[]|nil 缺省时解除A100动作越肩镜头
function XBuffScript7100523:RemoveGunFlashCameraBuffs(reason, buffKinds)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    local cameraKinds = buffKinds or self.GunFlashCameraBuffKinds
    local removed = false
    for i = 1, #cameraKinds do
        local kind = cameraKinds[i]
        if self._proxy:CheckBuffByKind(self._uuid, kind) then
            self._proxy:RemoveBuff(self._uuid, kind)
            removed = true
        end
    end
    if IsDebug and removed then
        XLog.Debug("[枪一闪523] 解除镜头Buff，角色", self._uuid, "轮", self._round, "来源动作", self._sourceAction, "来源批次", self._sourceCastId,
            "目标1", self._targetIds[1], "目标2", self._targetIds[2], "Buff", table.concat(cameraKinds, ","), "原因", reason)
    end
end

---@param npcIds number[] 本次换位时获取的战斗Npc编号
---@param x number 落点世界坐标
---@param y number 落点世界坐标
---@param z number 落点世界坐标
---@return number 落点安全范围内的活怪数量
function XBuffScript7100523:CountGunFlashLandingEnemies(npcIds, x, y, z)
    local proxy = self._proxy
    local clearanceSq = self.TeleportEnemyClearance ^ 2
    local count = 0
    for i = 1, #npcIds do
        local npcId = npcIds[i]
        if self:GetGunFlashEnemy(npcId, false) then
            local npcX, npcY, npcZ = proxy:GetNpcPositionOptimise(npcId)
            if (npcX - x) ^ 2 + (npcY - y) ^ 2 + (npcZ - z) ^ 2 < clearanceSq then
                count = count + 1
            end
        end
    end
    return count
end

---@param stage number 1首枪起手，2接二枪前
function XBuffScript7100523:TeleportGunFlash(stage)
    local proxy = self._proxy
    local uuid = self._uuid
    local firstTargetId = self._targetIds[1]
    local targetId = self._targetIds[stage]
    local center = self._firstTargetPosition
    local centerX, centerY, centerZ, centerYaw = center.x, center.y, center.z, self._firstTargetYaw
    local firstTarget = self:GetGunFlashEnemy(firstTargetId, false)
    if firstTarget and firstTarget == self._targetActors[1] then
        centerX, centerY, centerZ = proxy:GetNpcPositionOptimise(firstTargetId)
        local _, yaw = proxy:GetNpcRotationOptimise(firstTargetId)
        centerYaw = yaw
    end
    local originX, originY, originZ = proxy:GetNpcPositionOptimise(uuid)
    local targetX, targetY, targetZ = centerX, centerY, centerZ
    local previousX, previousZ = originX, originZ
    if stage == 2 then
        targetX, targetY, targetZ = proxy:GetNpcPositionOptimise(targetId)
        previousX, previousZ = self._firstFireX, self._firstFireZ
    end
    local yaw = math.rad(centerYaw)
    local rightX, rightZ = math.cos(yaw), -math.sin(yaw)
    local minMoveSq = self.MinSecondShotSeparation ^ 2
    local correctionToleranceSq = self.TeleportGroundHorizontalTolerance ^ 2
    -- 正式地面修正会检查地形、路径和重叠。拒绝水平被挤偏的结果，保持落在目标正侧边。
    local distances = self.TeleportSideDistances
    local npcIds = proxy:GetNpcList()
    local landing = self._landingPosition
    local bestSide, bestCount, bestRadiusError, bestSeparationSq = 0, math.huge, math.huge, 0
    for index = 1, #distances do
        local radius = distances[index]
        local radiusError = math.abs(radius - distances[1])
        for side = -1, 1, 2 do
            local x = centerX + side * rightX * radius
            local z = centerZ + side * rightZ * radius
            local ok, groundX, groundY, groundZ = proxy:FixGroundPosByNpcOptimise(originX, originY, originZ, x, centerY, z,
                uuid, self.TeleportGroundRayDistance, false)
            if ok and (groundX - x) ^ 2 + (groundZ - z) ^ 2 <= correctionToleranceSq then
                local separationSq = (groundX - previousX) ^ 2 + (groundZ - previousZ) ^ 2
                local moveSq = (groundX - originX) ^ 2 + (groundZ - originZ) ^ 2
                if separationSq >= minMoveSq and moveSq >= minMoveSq then
                    local count = self:CountGunFlashLandingEnemies(npcIds, groundX, groundY, groundZ)
                    if count < bestCount or count == bestCount and (radiusError < bestRadiusError
                        or radiusError == bestRadiusError and separationSq > bestSeparationSq) then
                        landing.x, landing.y, landing.z = groundX, groundY, groundZ
                        bestSide, bestCount, bestRadiusError, bestSeparationSq = side, count, radiusError, separationSq
                    end
                end
            end
        end
        if bestCount == 0 and bestRadiusError == 0 then
            break
        end
    end
    if bestSide == 0 or stage == 1 and bestCount > 0 then
        proxy:LookAtPositionImmediatelyOptimise(uuid, targetX, targetY, targetZ)
        if IsDebug then
            local reason = bestSide == 0 and "地形或距离无合格点" or "合格落点附近都存在活怪"
            XLog.Debug("[枪一闪523] 侧闪未换位，原地开枪，角色", uuid, "轮", self._round, "阶段", stage,
                "当前动作", self.FirstAction, "当前动作批次", self._actionCastIds[1], "目标", targetId, "原因", reason,
                "起点", originX, originY, originZ)
        end
        return
    end

    if stage == 1 then
        -- 先保留位移前机位，避免跟随相机在0.06秒越肩帧之前跳到落点。
        proxy:ApplyMagic(uuid, uuid, self.FirstFlashCameraHoldBuff, 1)
        if self._state ~= 2 then
            return
        end
    end
    proxy:SetNpcPositionOptimise(uuid, landing.x, landing.y, landing.z, false)
    local actualX, actualY, actualZ = proxy:GetNpcPositionOptimise(uuid)
    proxy:LookAtPositionImmediatelyOptimise(uuid, targetX, targetY, targetZ)
    local actualMoveSq = (actualX - originX) ^ 2 + (actualZ - originZ) ^ 2
    local actualSeparationSq = (actualX - previousX) ^ 2 + (actualZ - previousZ) ^ 2
    local reached = actualMoveSq >= minMoveSq and actualSeparationSq >= minMoveSq
    if reached then
        local effectYaw = math.deg(math.atan(targetX - actualX, targetZ - actualZ))
        proxy:CreateCommonEffectOptimise(self.TeleportDepartureEffect, originX, originY, originZ, 0, effectYaw, 0)
        proxy:CreateCommonEffectOptimise(self.TeleportArrivalEffect, actualX, actualY, actualZ, 0, effectYaw, 0)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 侧闪实际世界坐标，角色", uuid, "轮", self._round, "阶段", stage,
            "当前动作", self.FirstAction, "当前动作批次", self._actionCastIds[1], "首枪目标", firstTargetId, "本枪目标", targetId,
            "侧", bestSide == -1 and "左" or "右", "附近怪物", bestCount, "起点", originX, originY, originZ,
            "计划落点", landing.x, landing.y, landing.z, "实际落点", actualX, actualY, actualZ,
            "实际移动米数", math.sqrt(actualMoveSq), "距参考点米数", math.sqrt(actualSeparationSq), "距离达标", reached)
    end
end

---@param npcId number
---@param buffUUID number
function XBuffScript7100523:RemoveGunFlashBuffInstance(npcId, buffUUID)
    if buffUUID <= 0 or not self._proxy:CheckNpc(npcId) then
        return
    end
    local npc = self._proxy.Level:GetActor(npcId)
    if npc then
        -- 7.0版本冲锋临时实现：按本轮运行编号清理目标定身、锁血以及本人资格和定格，等待公开的实例移除接口。
        npc.BuffComponent:TryRemoveBuff(buffUUID, CS.StatusSyncFight.EBuffEndType.RemoveByTemplateId)
    end
end

---@return boolean
function XBuffScript7100523:IsGunSnipeSourceCurrent()
    return self._sourceAction > 0 and self._sourceCastId > 0
        and self._proxy:CheckNpcCurrentAction(self._uuid, self._sourceAction)
        and self._proxy:GetNpcSkillActionCastId(self._uuid, self._sourceAction) == self._sourceCastId
end

-- 首枪一次索敌失败后同步读取刚扫描的列表，按原判定顺序说明每个候选的结果。
function XBuffScript7100523:DiagnoseGunFlashFirstTargetFailure()
    local ids = self._scanIds
    local lines = self._firstTargetDiagnosticLines
    local start = self._sourceStartPlayerPosition
    local deathPlayer = self._sourceDeathPlayerPosition
    local death = self._sourceDeathPosition
    local playerX, playerY, playerZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    lines[1] = string.format("[枪一闪523][首枪索敌诊断] 双圆心无合法敌人，角色=%d 动作=%d 批次=%d 处决目标=%d 扫描NPC=%d 玩家半径=%.2f 死亡点半径=%.2f",
        self._uuid, self._sourceAction, self._sourceCastId, self._sourceTarget, #ids, self.FirstPlayerTargetRange, self.SourceTargetRange)
    lines[2] = string.format("玩家起手=(%.3f,%.3f,%.3f) 玩家死亡回调=(%.3f,%.3f,%.3f) 玩家索敌=(%.3f,%.3f,%.3f) 处决死亡点=(%.3f,%.3f,%.3f)",
        start.x, start.y, start.z, deathPlayer.x, deathPlayer.y, deathPlayer.z, playerX, playerY, playerZ, death.x, death.y, death.z)
    local playerRangeSquared = self.FirstPlayerTargetRange * self.FirstPlayerTargetRange
    local deathRangeSquared = self.SourceTargetRange * self.SourceTargetRange
    for index = 1, #ids do
        local id = ids[index]
        if id ~= self._uuid and id ~= self._sourceTarget then
            local _, reject = self:GetGunFlashEnemy(id, false)
            if self._proxy:CheckNpc(id) then
                local x, y, z = self._proxy:GetNpcPositionOptimise(id)
                local px, py, pz = x - playerX, y - playerY, z - playerZ
                local dx, dy, dz = x - death.x, y - death.y, z - death.z
                local sx, sz = x - start.x, z - start.z
                local playerXZSquared = px * px + pz * pz
                local playerXYZSquared = playerXZSquared + py * py
                local deathXZSquared = dx * dx + dz * dz
                local deathXYZSquared = deathXZSquared + dy * dy
                if not reject then
                    if playerXYZSquared > playerRangeSquared and deathXYZSquared > deathRangeSquared then
                        reject = "两个圈均超距"
                    else
                        reject = "至少一个圈通过，需核对原扫描数据"
                    end
                end
                lines[#lines + 1] = string.format("候选=%d 类型=%d 坐标=(%.3f,%.3f,%.3f) 距玩家XZ=%.3f XYZ=%.3f 距死亡点XZ=%.3f XYZ=%.3f 距起手XZ=%.3f 结果=%s",
                    id, self._proxy:GetNpcKind(id), x, y, z, math.sqrt(playerXZSquared), math.sqrt(playerXYZSquared), math.sqrt(deathXZSquared), math.sqrt(deathXYZSquared),
                    math.sqrt(sx * sx + sz * sz), reject)
            else
                lines[#lines + 1] = string.format("候选=%d 结果=%s", id, reject or "实体已离场")
            end
        end
    end
    XLog.Debug(table.concat(lines, "\n"))
    for index = #lines, 1, -1 do
        lines[index] = nil
    end
end

function XBuffScript7100523:TryOpenGunFlashFirstWindow()
    if self._isClearing or self._state ~= 0 or not self._sourceDead or not self._sourceReady then
        return
    end
    if self:Now() > self._sourceExpiresAt or not self:IsGunSnipeSourceCurrent() then
        self:ClearGunSnipeSource()
        return
    end
    self._scanAt = -1
    local targetId = self:FindGunFlashTarget(1, false)
    if targetId == 0 then
        if IsDebug then
            self:DiagnoseGunFlashFirstTargetFailure()
        end
        self:ClearGunSnipeSource()
        return
    end

    self._round = self._round + 1
    self:GrantGunFlashQualification(1)
    if self._state ~= 1 or not self._proxy:CheckBuffByKind(self._uuid, self.FirstQualificationBuff) then
        self:ResetGunFlash("首枪资格未实际生效")
        return
    end
    self._nextFirstTargetCheckAt = self:Now() + self.TargetScanInterval
    if IsDebug then
        XLog.Debug("[枪一闪523] 双圆心通过，开放来源后坐力按键窗口，角色", self._uuid, "动作", self._sourceAction,
            "批次", self._sourceCastId, "处决目标", self._sourceTarget, "候选目标", targetId, "资格", self.FirstQualificationBuff)
    end

    -- 等待特写只影响本地主控，资格实际生效后才施加。动作起手和窗口清理时统一回收。
    local cameraKinds = self.FirstWindowCameraBuffKinds
    local appliedCameraCount = 0
    for i = 1, #cameraKinds do
        local kind = cameraKinds[i]
        self._proxy:ApplyMagic(self._uuid, self._uuid, kind, 1)
        if self._proxy:CheckBuffByKind(self._uuid, kind) then
            appliedCameraCount = appliedCameraCount + 1
        else
            XLog.Error("[枪一闪523] 首枪等待镜头Buff施加失败，角色", self._uuid, "动作", self._sourceAction, "目标", targetId, "Buff", kind)
        end
    end
    if IsDebug and appliedCameraCount > 0 then
        XLog.Debug("[枪一闪523] 开启首枪等待特写，角色", self._uuid, "动作", self._sourceAction, "批次", self._sourceCastId,
            "处决目标", self._sourceTarget, "候选目标", targetId, "推镜", cameraKinds[1], "FOV", cameraKinds[2], "生效项数", appliedCameraCount)
    end

    -- 世界时缓是共享来源，只对单人精准枪处决启用。
    if self._sourceAction ~= self.GunSnipeAction or self._proxy:GetPlayerCount() ~= 1
        or self._proxy:CheckBuffByKind(self._uuid, self.GunSnipeSlowBuff) then
        return
    end
    self._sourceSlowActive = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, self.GunSnipeSlowBuff, 1)
    if not self._proxy:CheckBuffByKind(self._uuid, self.GunSnipeSlowBuff) then
        self._sourceSlowActive = false
        XLog.Error("[枪一闪523] 后坐力世界时缓Buff施加失败，角色", self._uuid, "动作", self._sourceAction, "批次", self._sourceCastId, "Buff", self.GunSnipeSlowBuff)
    elseif IsDebug then
        XLog.Debug("[枪一闪523] 开放后坐力世界时缓，角色", self._uuid, "动作", self._sourceAction, "批次", self._sourceCastId,
            "处决目标", self._sourceTarget, "候选目标", targetId, "Buff", self.GunSnipeSlowBuff)
    end
end

---@param reason string
function XBuffScript7100523:ReleaseGunSnipeSlow(reason)
    if not self._sourceSlowActive then
        return
    end
    self._sourceSlowActive = false
    if self._proxy:CheckNpc(self._uuid) and self._proxy:CheckBuffByKind(self._uuid, self.GunSnipeSlowBuff) then
        self._proxy:RemoveBuff(self._uuid, self.GunSnipeSlowBuff)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 结束后坐力世界时缓，角色", self._uuid, "动作", self._sourceAction, "批次", self._sourceCastId,
            "处决目标", self._sourceTarget, "Buff", self.GunSnipeSlowBuff, "原因", reason)
    end
end

function XBuffScript7100523:ClearGunSnipeSource()
    self._sourceAction = 0
    self._sourceCastId = 0
    self._sourceTarget = 0
    self._sourceActor = false
    self._sourceExpiresAt = 0
    self._sourceDead = false
    self._sourceReady = false
    self._nextFirstTargetCheckAt = 0
    self._preparedSourceAction = 0
    self._preparedSourceTarget = 0
    self._preparedSourceTime = 0
end

---@param reason string
function XBuffScript7100523:ResetGunFlash(reason)
    if self._isClearing then
        return
    end
    self._isClearing = true
    local oldState = self._state
    local abortHeldAction = false
    if self._poseHoldActionPending and self._proxy:CheckNpc(self._uuid) then
        local hasAction, skillId, skillCastId, actionId, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        abortHeldAction = hasAction and (actionId == self.FirstAction and skillId == self.FirstSkill
            and skillCastId == self._skillCastIds[1] and actionCastId == self._actionCastIds[1]
            or actionId == self.SecondAction and skillId == self.SecondSkill and skillCastId == self._skillCastIds[2]
            and actionCastId == self._actionCastIds[2])
    end
    self._state = 0
    self:ReleaseGunSnipeSlow(reason)
    self:RemoveGunFlashCameraBuffs(reason, self.FirstWindowCameraBuffKinds)
    self:RemoveGunFlashCameraBuffs(reason)
    self:ReleaseSecondGunFlashCamera(reason)
    self._poseHoldActionPending = false
    self:ReleaseGunFlashPose(reason)
    if abortHeldAction then
        -- 只退出已经核对归属的本轮受控动作。
        self._proxy:AbortAction(self._uuid, true)
    end
    self._isTransitioning = false
    self._grantStage = 0
    self._applyingStage, self._applyingMagic = 0, 0
    self._protectorChange, self._protectorHurtChange = 0, 0
    for stage = 1, 2 do
        local targetId = self._targetIds[stage]
        if targetId > 0 and self._targetActors[stage] == self._proxy.Level:GetActor(targetId) then
            self:RemoveGunFlashBuffInstance(targetId, self._lockUUIDs[stage])
            self._lockUUIDs[stage] = 0
            if (stage == 1 or targetId ~= self._targetIds[1]) and self._lethalMagic[stage] > 0 and not self._deathRequested[stage]
                and self:GetGunFlashEnemy(targetId, false) and not self._proxy:CheckNpcFlag(targetId, ENpcFlag.LockLife) then
                self._deathRequested[stage] = true
                self._proxy:NpcDie(targetId, self._lethalMagic[stage], self._uuid)
                if IsDebug then
                    XLog.Debug("[枪一闪523] 中断收尾结清已发生致死伤害，角色=" .. self._uuid .. "，目标=" .. targetId .. "，Magic=" .. self._lethalMagic[stage] .. "，原因=" .. reason)
                end
            end
        end
    end
    for stage = 1, 2 do
        if self._missileIds[stage] > 0 and not self._shotFinished[stage] then
            self._proxy:DestroyMissileByUUID(self._missileIds[stage])
        end
        if self._skills[stage] and self._skillCastIds[stage] > 0 then
            self._skills[stage]:ReleaseGunFlashCast(self._skillCastIds[stage])
        end
        self:RemoveGunFlashBuffInstance(self._uuid, self._stageBuffUUIDs[stage])
        self:RemoveGunFlashBuffInstance(self._targetIds[stage], self._freezeUUIDs[stage])
        self._stageBuffUUIDs[stage] = 0
        self._freezeUUIDs[stage] = 0
        self._skillCastIds[stage] = 0
        self._actionCastIds[stage] = 0
        self._targetIds[stage] = 0
        self._targetActors[stage] = false
        self._missileIds[stage] = 0
        self._shotFired[stage] = false
        self._shotHit[stage] = false
        self._shotFinished[stage] = false
        self._freezeRequested[stage] = false
        self._lockRequested[stage] = false
        self._lockUUIDs[stage] = 0
        self._shotDueAt[stage] = 0
        self._shotDamageRequested[stage] = false
        self._shotDamageCompleted[stage] = false
        self._shotLifeBefore[stage] = 0
        self._shotShieldBefore[stage] = 0
        self._blastLifeBefore[stage] = 0
        self._blastShieldBefore[stage] = 0
        self._lethalMagic[stage] = 0
        self._blastRequested[stage] = false
        self._blastHit[stage] = false
        self._deathRequested[stage] = false
        self._deathConfirmed[stage] = false
        self._executionPublished[stage] = false
    end
    self._windowDeadline = 0
    self._roundDeadline = 0
    self._secondInputKey = 0
    self._secondReadyToStart = false
    self.SecondSkill, self.SecondAction = 0, 0
    self._skills[2] = false
    self._finalized = false
    self._recoilEnded = false
    self._recoilBlastReady = false
    self._firstFireX, self._firstFireZ, self._firstTargetYaw = 0, 0, 0
    self._recoilActionCastId = 0
    self._scanAt = -1
    self:ClearGunSnipeSource()
    self._isClearing = false
    if IsDebug and oldState > 0 then
        XLog.Debug("[枪一闪523] 流程清理，角色=" .. self._uuid .. "，轮=" .. self._round .. "，旧阶段=" .. oldState .. "，原因=" .. reason .. "；保留523和普通射击库存")
    end
end

function XBuffScript7100523:SubmitGunFlashSecond()
    -- 只有A的同批次换位帧可以提交。目标可能在定格或续播期间离开，此时重新按正式规则索敌。
    local targetId = self:FindGunFlashTarget(2, false)
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target then
        self:ResetGunFlash("首枪到达换位帧，二枪范围内已无合法目标")
        return
    end
    local selectedSkill = self.SecondSkill
    local castId = self._skillCastIds[2]
    if castId == 0 then
        -- 7.0版本冲锋临时实现：超时接枪暂查运行时Skill实例，候选仍由本轮抽取结果决定。
        local npc = self._proxy.Level:GetActor(self._uuid)
        local found, runtimeSkill = npc.SkillComponentNew:TryGetSkill(selectedSkill)
        if not found or not runtimeSkill then
            XLog.Error("[枪一闪523] 自动接枪缺少正式技能实例，角色", self._uuid, "轮", self._round, "技能", selectedSkill, "目标", targetId)
            self:ResetGunFlash("自动接枪缺少正式技能")
            return
        end
        -- 7.0版本冲锋临时实现：自动二枪通过引擎运行时绑定本轮候选，等待公开的指定Skill提交接口。
        runtimeSkill:IsReady(nil)
    end
    local skill = self._skills[2]
    if not skill or skill.SkillId ~= selectedSkill then
        XLog.Error("[枪一闪523] 二枪缺少选中技能的Lua实例，角色", self._uuid, "轮", self._round, "技能", selectedSkill,
            "批次", castId, "目标", targetId)
        self:ResetGunFlash("未登记本轮选中的第二枪")
        return
    end

    self._targetIds[2], self._targetActors[2] = targetId, target
    if IsDebug then
        XLog.Debug("[枪一闪523] A到达1.17秒换位并接二枪，角色", self._uuid, "轮", self._round,
            "首枪动作", self.FirstAction, "首枪批次", self._actionCastIds[1], "目标", targetId,
            "第二枪技能", selectedSkill, "第二枪动作", self.SecondAction, "按键", self._secondInputKey)
    end
    self:TeleportGunFlash(2)
    if self._state ~= 6 then
        return
    end
    self._secondReadyToStart = true
    if not self:CanStartGunFlashSecond(selectedSkill) then
        self:ResetGunFlash("换位后第二枪资格失效")
        return
    end
    local started
    if castId > 0 then
        started = skill:StartReservedGunFlashSecond(castId, self._secondInputKey)
    else
        started = skill:TryCastGunFlashAutomatic()
    end
    if not started and (self._state == 6 or self._state == 4) then
        self:ResetGunFlash("换位后第二枪正式动作提交失败")
    end
end

---@param stage number
---@return boolean
function XBuffScript7100523:LaunchGunFlashVisualMissile(stage)
    local targetId = self._targetIds[stage]
    if self:GetGunFlashEnemy(targetId, false) ~= self._targetActors[stage] then
        return false
    end
    local origin = self._proxy:GetNpcPosition(self._uuid)
    local destination = self._proxy:GetNpcPosition(targetId)
    if stage == 1 then
        self._firstFireX, self._firstFireZ = origin.x, origin.z
        local firstTargetPosition = self._firstTargetPosition
        firstTargetPosition.x, firstTargetPosition.y, firstTargetPosition.z = destination.x, destination.y, destination.z
        local _, yaw = self._proxy:GetNpcRotationOptimise(targetId)
        self._firstTargetYaw = yaw
    end
    local dx, dz = destination.x - origin.x, destination.z - origin.z
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance < 0.001 then
        dx, dz, distance = 0, 1, 1
    end
    local launch, target = self._launchPosition, self._shotTargetPositions[stage]
    launch.x, launch.y, launch.z = origin.x + dx / distance * self.MuzzleForward, origin.y + self.MuzzleHeight, origin.z + dz / distance * self.MuzzleForward
    target.x, target.y, target.z = destination.x, destination.y + self.ShotTargetHeight, destination.z
    local templateId = stage == 1 and self.FirstMissile or self.SecondMissile
    -- 正式固定点代理内部建立XTargetPosition，既不跟随NPC，也不带旧碰撞伤害；实际Skill批次由本Buff保留。
    local launched, missileUUID = self._proxy:LaunchMissileFromPosToPos(self._uuid, templateId, templateId, launch, target, self._proxy:GetBuffLevel())
    if not launched or missileUUID <= 0 then
        return false
    end
    self._missileIds[stage] = missileUUID
    local hasTemplate, actualTemplate = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not hasTemplate or actualTemplate ~= templateId then
        return false
    end
    -- 固定点代理返回本次发弹UUID。飞行时间按两颗表现弹的共同配置，终点取本次发弹参数。
    local duration = self.ShotFlightSeconds
    self._shotDueAt[stage] = self:Now() + duration
    if IsDebug then
        XLog.Debug("[枪一闪523] 开火世界坐标，角色", self._uuid, "轮", self._round, "阶段", stage,
            "动作", stage == 1 and self.FirstAction or self.SecondAction, "动作批次", self._actionCastIds[stage],
            "目标", targetId, "角色坐标", origin.x, origin.y, origin.z, "发弹点", launch.x, launch.y, launch.z)
        XLog.Debug("[枪一闪523] 固定点发弹并登记伤害时刻，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，子弹实例=" .. missileUUID
            .. "，动作=" .. (stage == 1 and self.FirstAction or self.SecondAction) .. "，批次=" .. self._actionCastIds[stage] .. "，目标=" .. targetId .. "，飞行秒数=" .. duration .. "，伤害时刻=" .. self._shotDueAt[stage])
    end
    return true
end

---@return boolean
function XBuffScript7100523:HasGunFlashBrokenEnemy()
    if self:GetGunFlashEnemy(self._targetIds[1], false) == self._targetActors[1] and self._targetActors[1]
        and self._proxy:GetNpcInBrokenState(self._targetIds[1]) then
        local position = self._proxy:GetNpcPosition(self._targetIds[1])
        local center = self._proxy:GetNpcPosition(self._uuid)
        local dx, dy, dz = position.x - center.x, position.y - center.y, position.z - center.z
        if dx * dx + dy * dy + dz * dz <= self.SecondTargetRange * self.SecondTargetRange then
            return true
        end
    end
    return self:FindGunFlashTarget(2, true) > 0
end

---@param stage number
---@return boolean
function XBuffScript7100523:AcquireGunFlashLock(stage)
    local targetId = self._targetIds[stage]
    if stage == 2 and targetId == self._targetIds[1] then
        return self._lockUUIDs[1] > 0
    end
    if self:GetGunFlashEnemy(targetId, false) ~= self._targetActors[stage] then
        return false
    end
    self._lockRequested[stage] = true
    self._proxy:ApplyMagic(self._uuid, targetId, self.LockLifeBuff, self._proxy:GetBuffLevel())
    if IsDebug then
        XLog.Debug("[枪一闪523] 取得本轮锁血，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，目标=" .. targetId
            .. "，Buff=" .. self.LockLifeBuff .. "，实例=" .. self._lockUUIDs[stage])
    end
    return self._lockUUIDs[stage] > 0
end

function XBuffScript7100523:ProcessGunFlashShots()
    local now = self:Now()
    for stage = 1, 2 do
        -- 表现弹提前消失只影响表现，已登记的伤害到点照常结算。
        if self._shotFired[stage] and not self._shotDamageRequested[stage] and self._shotDueAt[stage] > 0 and now >= self._shotDueAt[stage] then
            self._shotDamageRequested[stage] = true
            local targetId = self._targetIds[stage]
            local ownerStage = stage == 2 and targetId == self._targetIds[1] and 1 or stage
            if self:GetGunFlashEnemy(targetId, false) == self._targetActors[stage] and self._lockUUIDs[ownerStage] > 0 then
                self._shotLifeBefore[stage] = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
                self._shotShieldBefore[stage] = self._proxy:GetNpcProtector(targetId)
                self._protectorChange, self._protectorHurtChange = 0, 0
                self._applyingStage, self._applyingMagic = stage, self.ShotDamage
                self._proxy:ApplyMagic(self._uuid, targetId, self.ShotDamage, self._proxy:GetBuffLevel())
                self._applyingStage, self._applyingMagic = 0, 0
                if IsDebug then
                    XLog.Debug("[枪一闪523] 抵达固定点请求单目标伤害，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，目标=" .. targetId
                        .. "，Magic=" .. self.ShotDamage .. "，预定=" .. self._shotDueAt[stage] .. "，实际=" .. now .. "，有效命中=" .. tostring(self._shotHit[stage]))
                end
            elseif IsDebug then
                XLog.Warning("[枪一闪523] 定时伤害取消，角色=" .. self._uuid .. "，阶段=" .. stage .. "，目标=" .. targetId .. "已失效或本轮锁血不存在")
            end
            self._shotDamageCompleted[stage] = true
            if not self._shotFinished[stage] then
                local missileId = self._missileIds[stage]
                local target = self._shotTargetPositions[stage]
                -- 先贴合本发登记的固定终点，再由正式销毁链播放到点爆点。
                local exists = self._proxy:TryGetMissilePositionByUUIDOptimise(missileId)
                if exists then
                    self._proxy:SetMissilePositionOptimise(missileId, target.x, target.y, target.z)
                    self._proxy:DestroyMissileByUUID(missileId)
                end
            end
            if stage == 1 then
                self:RemoveGunFlashCameraBuffs("首枪到点结算")
            end
        end
    end
    if self._state == 4 and self._shotDamageCompleted[2] then
        self:StartGunFlashRecoil()
    end
end

return XBuffScript7100523
