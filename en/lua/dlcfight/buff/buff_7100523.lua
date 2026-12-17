--v35
-- 20261211_523查询与补清理修正：查询失败不消耗移除请求次数；缺失身份核实本轮Buff后补齐；处决与97查询失败继续流程。
-- 20261211_523容错补全：Buff待移除编号独立保留并按事件确认；查询各自回退，展示按目标隔离，清理完整复位。
-- 20261211_523单项失败继续：镜头、受击弹和反馈独立保护；伤害异常不重发、不伪造结果；两目标分别结算，清理复位。
-- 20261210_523枪斩杀释放死亡兼容：7000041同目标同批次的Magic0释放结算使生命归零后，以真实死亡开放原首枪资格；退出清理标记。
-- 20261210_523同目标二枪重新受击：仅撤本轮首枪定身和爆点，保留禁移禁法、锁血锁韧；二枪开火重新计0.26秒定身，表现只认本枪实例。
-- 20261210_523资格前镜头准备：先原生锁定首枪候选，等待0.2战斗秒再发524和时缓；保留完整5秒资格和原输入链。
-- 20261210_523最终爆炸受击：97统一爆炸解除定身后生成700012602小范围无伤害受击弹，复用700012501发射器；原两枪、伤害和后摇不变。
-- 20261209_523固定第二枪开关：FixedSecondSkill为0沿用B/C/D轮换，填对应技能编号只播放该动作；默认C，手动及超时接枪共用。
-- 20261209_523复用529硬锁：按本枪目标取得有效搜索部位UID；预提交和正式起手各设锁一次，完整演出仍关闭。
-- 20261209_523锁定观测：仅在设锁后、真实起手和开火记录本地角色、锁定目标及相机聚焦；不改变玩法。
-- 20261209_523起手接口修复：端判断使用7.0原生XMain.IsClient；旧实例锁韧登记缺失时安全清理。
-- 20261209_523目标即时受击：请求每枪伤害时发射目标位置无伤害受击弹，蓝色检测和0.26秒定身保持。
-- 20261209_523锁韧恢复：两枪起手施加专用7100667，目标维持破韧至97判定结束；同目标共用实例，结束只清本轮持有。
-- 20261209_523原生三层命中：开火直接施加493/495/496，按实际添加确认并有限补发；0.26秒后怪物和特效一起冻结，97先解冻再引爆。
-- 20261209_523起手原生硬锁：两枪起手对本枪目标硬锁一次；取消仅锁定模式的聚焦追锁和结束恢复，镜头仍关闭。
-- 20261209_523原生爆炸：两枪开火及97到点直接施加7100495，不等待伤害回包；即时伤害、震屏与0.26秒定身保持。
-- 正常切二枪、精准枪处决表现和97保留每枪计时；蓝色检测弹、索敌和真实伤害归属保持。
-- 本轮结果与死亡保留至完成或既有超时；不增加请求编号或延迟伤害匹配，迟到回包认领仍待正式接口。
-- 20261208_523延后绑定：初始化只安排待绑定；首次Update确认角色脚本与三个访问接口后登记，失控、卸载及主Buff移除取消等待。
-- 20261204_枪斩杀起点适配：7000041真实起手已越过0.15秒来源通知时，登记本批次节点已到；仍以同目标真实枪狙杀死亡发524。
-- 20261204_枪斩杀资格独立窗口：原生枪斩杀成功发出524后，后摇退出或时缓结束只回收来源时缓；首枪仍按普攻/蓝球和原资格时长启动。
-- 20261204_跳过后摇爆炸同步：97正式起手已越过0.25秒爆炸节点时立即开放本轮二段结算；两枪命中、去重和锁血清理保持。
-- 20261204_加速枪一闪流程：第二枪开火前1倍，开火后651按2.65倍完整播完；取消二枪596、656及本人652顿帧。
-- 首枪保持起手位置，由A100现有转向和瞄准帧控制角色动作。
-- 20261202_追加精准枪处决纯表现：二枪主体结束→7000136（Attack119，0.43到2.63秒）→原7000126（Attack97）；伤害、死亡、奖励及子弹逻辑不变。
-- 523完整镜头关闭；两枪起手仅原生硬锁一次，7000136的官方帧事件镜头由A100独立负责。
-- 20261202_正式特效：四枪枪焰及对应残影由A100绑定，成功位移落点复用新闪现资源。
-- 20261202_镜头开关：默认关闭523越肩、后拉、特写、回弹及622机位锁；656仍随二枪真正起手施加并在开火时回收，两枪输入、动作、伤害和震屏保持。
-- 20261202_原地枪一闪：两枪不再侧闪或瞬间转头；A100帧事件负责0到0.10秒平滑瞄准，BCD保留原枪口角度。两枪开火、输入窗口、镜头、伤害及97结算时间保持。
-- 20261129_二枪闪现机位过渡_v49：二枪安全落点确定后用已有622保留闪前机位；真实起手先设置第二目标、跳过瞬间重置，再解除本轮622并进入原620/621。无换位或锁机位失败沿用原镜头；动作、发弹、295及97爆炸时序不变。
-- 20261129_二枪持镜至97_v48：二枪0.12秒开火保留620/621及655震屏；确认97正式起手后再退特写、施加646/647回弹，97结束或中断沿用清理，不改变发弹、伤害与动作接续。
-- 20261129_二枪拉近过渡：620/621以0.09战斗秒渐入；二枪特写成功后单人施加656的0.3倍世界时缓，0.09战斗秒自然到期，开火/退镜按正式Buff接口清理，不作为发弹及97门禁。
-- 20261129_二枪特写回弹：真实二枪起手进入特写，0.12秒开火先退特写再回弹并触发7100655；镜头失败只退镜，发弹、伤害与97接续沿用现状。
-- 20261127_范围选点与射击通道：两枪改为本枪目标侧区范围采样，复用正式导航和角色容纳修正；二枪首目标挡路硬淘汰，全部失败才原地继续原流程。
-- 20261127_正式枪口发弹：两枪通过公开LaunchMissile指定本轮NPC目标，复用发射器枪口挂点；保持飞行表现弹、伤害与接枪流程。
-- 20261127_锁血兜底放宽：523锁血安全上限改为6秒，先保证523自身97后摇完整；与7100529的实际冲突以实机日志为准再处理。
-- 20261127_锁血安全余量：正常最长约3.70秒（首枪0.12+二枪窗口0.20+自动等待2.00+二枪动作1.133333+97爆炸0.25），锁血上限取4.5秒，兼顾正常后摇和7100529的5秒等待。
-- 20261127_97爆炸帧余量：锁血安全上限从4.0秒调到4.8秒，仍短于7100529的5秒等待，保证97起手后0.25秒爆炸帧能结算。
-- 20261127_97后摇保护：爆炸结清释放7100594时同步清锁血计时，避免4秒安全超时误中断97后摇。
-- 20261126_镜头阶段收敛：资格窗口保持原镜头，首枪越肩与后拉，二枪越肩与推进，97真正起手统一退镜；玩法与伤害流程保持v33。
--[[
枪一闪词缀：7100523常驻主效果，7100524首枪5秒资格，7100591第二枪资格。
整体流程：本人枪狙杀死亡与同批次后坐力通知到齐→双圆心选敌→原生锁定并等待0.2战斗秒→首枪资格524→正式技能7000129→首枪开火0.2秒后开放591→蓝球或普攻打断接枪，或两秒自动接二枪和97；伤害与动作独立推进。
共存规则：523只认蓝球15、普攻1；处决200及旧105不启动首枪或手动接二枪。不读取或清理529的527/528资格。
首枪候选位于死亡点或指挥官任一方的20米范围内即可。精准枪处决7000041的按键窗口跟随后坐力，期间单人启用世界时缓7100616。
首枪资格前留0.2战斗秒给原生锁定过渡；两枪起手仍复核射击目标，结束交回原生系统，不额外重置机位或施加镜头Buff。7000136的镜头表现仍由A100复制的官方帧事件负责。
四个正式动作依次为Attack11701/02/03/04，长度均为1.133333秒，统一在动作0.12秒开火。
首枪起手到末姿势仍使用D100的7100596自身时缓；第二枪不申请596和656，0.12动作秒开火后由651加速2.65倍，完整播完1.133333动作秒再接136。二枪命中只顿住目标，不给本人652。
UseInPlaceFlash=true时不走旧6米侧闪；首枪原地起手。A100帧事件仍负责平滑瞄准，BCD的0.10秒枪口偏角及0.12秒开火时间不变。
旧侧闪选点仅在UseInPlaceFlash=false时执行；原地模式保留二枪622至620/621的机位过渡与现有97回弹，不发传送消失/到达特效。
FixedSecondSkill为0时，首枪开火0.2秒后从本组尚未使用的B（7000125）、C（7000127）、D（7000128）等概率抽一个；填对应技能编号时固定该切片，再发7100591。
二枪正式起手时计数。原轮换模式每三个有效二枪各播一次B、C、D；固定模式始终播放同一切片，起手前取消的轮次不消耗切片。普攻键1、蓝球键15可开启首枪和接续二枪。等满2个战斗秒也会自动接枪，解除定格并直接接二枪。
首枪开火0.2秒后玩家点击或等待两秒后解除首枪时缓及已有定格，在玩家10米与首枪目标10米的并集内按529索敌规则重新确认二枪目标并接B/C/D。二枪存活目标使用正式NPC动作目标，失效目标仍按最后记录点完成动作。
首枪保留650原动作冲量；二枪650添加/移除同时停用，651在0.12秒加、主体结束移除。
B/C/D播放Attack11702/03/04完整动作。开火前目标已定住，弹到点后保留短暂命中展示，动作主体结束即向同一二枪目标播放7000136纯表现，演出结束接原7000126（Attack97），命中、展示不阻断接续；目标失效或演出提交失败跳过演出接97。
两枪的动作、伤害与原生锁定使用同一本枪目标；97起手及中断沿用已有退出路径恢复原锁定。越肩、后拉、二枪特写和回弹保持关闭，7000136官方镜头帧独立。
侧闪复用Char_1061的FindReachableNavMeshNearPointOptimise：先收回空气墙内并查询导航落点，再由FixGroundPosByNpcOptimise检查地面及角色容纳。
导航水平范围2米、高度范围3米，地面水平修正最多1.2米；修正后重新核对范围和6米位移。侧区12点都失败才在玩家周围6到8米范围内再试6点。
第二目标与首目标不同且首目标仍有效时，首目标侵入最终落点到第二目标的射击通道就直接淘汰；通道以保守占位半径判断，兜底也不能绕过此规则。全部不合格则原地开枪，不阻断接续。
两枪伤害节点生成700012401/700012501无伤害受击弹；每枪施加7100493/495/496并在0.26秒后定住目标及特效，伤害仍由Lua唯一结算。
取消、中断、死亡、失控或主Buff移除都按实例回收定格，不改变世界或其他目标的速率。
97的帧事件700012601控制爆炸时机，届时对本轮已请求枪伤害且仍有效的目标统一请求7100593；第二枪或97在开火后被中断仍补结算。
7100594为专用锁血：发弹前取得本人实例，首枪目标保留到第二枪和二段都完成；解除本轮锁血后统一死亡。
同一个目标两枪只二段一次。正式伤害扣血前后的证据记录致死结果，不把1血或显示资格当作斩杀成功。
二段后实际破韧才请求7100137枪狙杀；纯血量致死保留原伤害Magic归因，不派发快速狙杀事件。
第二枪已开火后，97动作结束或被打断均保留两枪与二段结算；死亡、失控、主Buff移除仍完整回收本轮状态。

配置编号与可调参数集中在Ctor开头，不在文件作用域存放业务变量。
两个技能脚本负责正式输入/输出轨，Buff负责资格、索敌、定向表现弹到点的单次伤害、开火前定身与生命周期；接枪和后摇不以这些结果为门禁。
A100以枪闪技能自身的禁止打断表，保护动作和预约期间的输出轨，防止原生松键、长按或连按技能抢掉这一轮。
角色只使用既有AttachGunFlash523/GetGunFlash523/DetachGunFlash523实例桥，不改原生处决流程或公共UI。
首枪开火0.2秒后，第二枪的普攻、蓝球可请求提前接续，不再额外要求破韧或重新索敌成功；无活目标沿用首枪记录点。

7.0版本冲锋临时实现：自动二枪提交、敌我与目标实例核对、按运行编号移除Buff暂沿用内部入口，等对应公开代理后替换。
仅创建无表现、无伤害的蓝色破防检测弹，不以其碰撞结果控制流程；按子弹配置Duration=0.35秒到点结算，请求伤害后由Lua唯一播放目标爆点，本轮目标身份和死亡仍由正式接口核对。不能给表现弹配置7100581，否则会重复伤害。
伤害结算复用正式Magic，保留目标无敌和外部锁血；本人锁血只回收本轮运行编号，不移除其他系统的状态。
新增资源须连同源JSON、DTO、bytes及独立碰撞导出上传，594须源表/运行导出/依赖登记齐全。
当前四个正式动画为Attack11701/02/03/04，实机需确认各节点姿势和镜头取景。
真实快速狙杀死亡后调用正式FightRewardDropPercent，按目标初始奖励总额100%额外掉包；目标关卡须已有UT战斗奖励与帧掉落配置。
]]

--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100523 : XBuffBase
---@field _character XCharSir|boolean
---@field _characterBindPending boolean 角色脚本未就绪时保留等待，成功或结束后停止查询
---@field _active boolean
---@field _terminated boolean
---@field _state number 0空闲，1首枪资格，2首枪动作，3第二枪等待，4第二枪动作，5后摇结算，6二枪提交，7精准枪处决纯表现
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
---@field _sourceReleaseDeathReady boolean 本次7000041的Magic0释放结算已使来源目标生命归零
---@field _sourceReady boolean
---@field _sourceSlowActive boolean 本轮持有世界时缓
---@field _firstWindowDetachedFromSource boolean 已发出的首枪资格是否已脱离来源后摇，防止重复退出日志和清理
---@field _nextFirstTargetCheckAt number 首枪窗口下次目标检验时点
---@field _firstQualificationReadyAt number 镜头准备结束的战斗时刻，0表示没有待发资格
---@field _firstQualificationTargetId number 镜头准备选定的首枪候选NPC
---@field _firstQualificationTargetActor userdata|boolean 候选实体，防止同编号替换
---@field _preparedSourceAction number
---@field _preparedSourceTarget number
---@field _preparedSourceTime number
---@field _aimExitTime number
---@field _windowDeadline number
---@field _roundDeadline number
---@field _secondSkillCycleCount number 本组已经成功起手的切片数，满组归零
---@field _secondInputKey number 接枪请求来源，0自动，1普攻，15蓝球
---@field _secondReadyToStart boolean 首枪等待结束且本轮第二枪已可提交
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
---@field BreakRecoveryLockBuff number 523专用禁止韧性恢复Buff及AddBuff Magic
---@field _breakRecoveryLockUUIDs table<number,number> 两枪锁韧实例，同目标共用一份
---@field _blueDetectMissileIds table<number,number> 两枪独立的无伤害蓝色状态检测弹实例
---@field BlueDetectMissile number 蓝色破防检测弹模板和发射器编号
---@field ShotHitMissiles table<number,number> 两枪无伤害受击弹模板及发射器
---@field _missileIds table<number,number>
---@field _hitPresentationStarted table<number,boolean> 每枪开火原生爆点与震屏去重
---@field BlastHitMissile number 最终爆炸小范围无伤害受击弹
---@field BlastHitLaunch number 复用二枪目标位置发射器
---@field ShotHitEffectMagic number 97节点直接施加的原生爆炸Magic7100495
---@field ShotHitEffectMagics table<number,number> 三层原生命中Magic，数组顺序493/495/496
---@field ShotEffectRetrySeconds number 未确认命中特效的补发间隔，单位秒
---@field ShotEffectMaxAttempts number 每枪命中特效的最大请求轮数，包含首次
---@field _shotEffectUUIDs table<number,table<number,number>> 两枪三层特效的已确认实例
---@field _shotEffectAttempts table<number,number> 每枪命中特效已请求轮数
---@field _shotEffectRetryAt table<number,number> 每枪下次确认及补发时刻
---@field _shotEffectClosed table<number,boolean> 每枪特效是否已结束接收
---@field _shotEffectRequestStage number 同步添加事件对应的本枪阶段
---@field _shotEffectRequestId number 同步添加事件对应的效果编号
---@field _shotFired table<number,boolean>
---@field _shotHit table<number,boolean>
---@field _shotFinished table<number,boolean>
---@field _freezeRequested table<number,boolean>
---@field _controlMoveRequested table<number,boolean>
---@field _controlSkillRequested table<number,boolean>
---@field _lockRequested table<number,boolean>
---@field _controlMoveUUIDs table<number,number>
---@field _controlSkillUUIDs table<number,number>
---@field _lockUUIDs table<number,number> 本轮锁血Buff实例
---@field _lockStartedAt table<number,number> 本轮锁血取得时刻
---@field _launchPosition table<string,number> 本轮发弹起点复用坐标
---@field _shotTargetPositions table<number,table<string,number>> 两发登记目标点，二枪失效时用于后摇朝向
---@field SecondInputDelaySeconds number 首枪开火到开放二枪输入的战斗秒数
---@field _secondWindowOpensAt number 首枪开火后的二枪资格开放时刻
---@field HitDisplaySeconds number 开火后目标短顿帧结束至定身的战斗秒数
---@field MuzzleHeight number
---@field MuzzleForward number
---@field ShotTargetHeight number
---@field _shotDamageRequested table<number,boolean>
---@field _shotDamageCompleted table<number,boolean> 本枪请求处理已结束，不代表真实伤害返回
---@field _shotResultReceived table<number,boolean> 现有同步窗口已认领枪伤害或削韧结果
---@field _blastResultReceived table<number,boolean> 现有同步窗口已认领二段伤害或削韧结果
---@field _shotTargetPositionValid table<number,boolean> 是否记录过本枪有效目标坐标
---@field _blastEffectPlayed table<number,boolean> 每个唯一目标的97爆点请求去重
---@field _processingBlasts boolean 97结算的同步重入保护
---@field _resultWaitStarted boolean 97动作结束后是否已回收目标控制并记录结果等待
---@field BlastFallbackEffect string 目标已消失时使用的同资源坐标爆点
---@field _freezeDueAt table<number,number> 每枪开火后0.26秒的定身时刻
---@field _freezeApplied table<number,boolean> 本轮开火前是否已经控制目标
---@field _displayCompleted table<number,boolean> 该阶段目标受击和定住展示是否完成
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
---@field UseInPlaceFlash boolean true首枪保持起手位置，false保留旧侧闪选点；转向方式由A100动作配置决定
---@field _shotStartPositions table<number,table<string,number>> 两枪实际动作起手坐标，仅用于离散调试日志
---@field FirstQualificationBuff number
---@field SecondQualificationBuff number
---@field FreezeBuff number
---@field ControlMoveBuff number 禁止移动，不改变动画速率
---@field ControlSkillBuff number 禁止施法，不改变动画速率
---@field LockLifeBuff number
---@field PoseHoldBuff number 只定格本人的零速率Buff
---@field ShotSlowBuff number 两枪开火前的专用自身时缓
---@field TeleportCameraHoldBuff number 二枪闪现前保留机位的已有622
---@field _teleportCameraHoldUUID number 仅登记本轮施加的622运行编号
---@field _teleportCameraHoldRequested boolean 本轮是否正在请求622
---@field _shotSlowActive boolean 本轮是否持有开火前时缓
---@field _secondBodyEnded boolean 本轮第二枪主体已完成，弹着不得提前切97
---@field TeleportWallRayHeight number 正式可到达导航接口的射线起点高度，单位米
---@field TeleportWallInset number 正式可到达导航接口的墙内退让距离，单位米
---@field TeleportNavMeshRangeXZ number 导航落点局部搜索水平范围，单位米
---@field TeleportNavMeshRangeY number 导航落点局部搜索高度范围，单位米
---@field FirstSkill number
---@field FixedSecondSkill number 固定第二枪：0为原轮换，7000125为B，7000127为C，7000128为D
---@field SecondSkillCandidates number[] 本次模式的正式技能数组，已使用的切片放在本组数组前部
---@field SecondSkill number 本轮选中的第二枪技能，0表示未抽取
---@field FirstAction number
---@field SecondAction number
---@field RecoilAction number
---@field ExecutionPresentationAction number 二枪后的纯表现动作7000136
---@field ExecutionPresentationExtraSeconds number 本轮真实进入演出后额外保护秒数
---@field _executionPresentationRequested boolean 本轮已提交演出，禁止重复提交
---@field _executionPresentationStarted boolean 本轮演出已确认正式起手
---@field _executionPresentationEnded boolean 本轮演出已结束或已跳过
---@field _executionPresentationActionCastId number 本轮7000136正式动作批次
---@field _executionPresentationBudgetSeconds number 本轮已生效的额外保护秒数，清理后归零
---@field ShotDamage number
---@field BlastDamage number
---@field GunSnipeDamage number
---@field AdsorbExecutionDamage number
---@field QuickSnipeDeathMagic number
---@field SuccessEvent number
---@field RewardDropPercent number 目标初始奖励比例，1为100%
---@field RewardIndependentOfPool boolean 词缀额外投放，不消耗普通死亡奖励池
---@field FirstWindowSeconds number
---@field FirstCameraPrepareSeconds number 首枪资格前原生镜头准备时长，单位战斗秒
---@field SecondWaitSeconds number
---@field SecondHandoffGraceSeconds number 接枪确认后延长正式动作条件的安全余量
---@field SourceTimeoutSeconds number
---@field ResultTimeoutSeconds number
---@field FirstPlayerTargetRange number 首枪候选距指挥官的上限，单位米
---@field SourceTargetRange number 首枪候选距死亡点的上限，单位米
---@field GunSnipeAction number 精准枪处决动作
---@field GunSnipeSlowBuff number 世界时缓Buff及同号添加Magic
---@field SecondTargetRange number
---@field TeleportSideAngleMin number 本枪目标左右侧区最小夹角，单位度
---@field TeleportSideAngleMax number 本枪目标左右侧区最大夹角，单位度
---@field TeleportSideDistanceMin number 本枪目标侧区内半径，单位米
---@field TeleportSideDistanceMax number 本枪目标侧区外半径，单位米
---@field TeleportPreferredDistance number 合格点排序时优先的目标距离，单位米
---@field TeleportCandidateAttempts number 目标两侧总采样次数
---@field TeleportFallbackAttempts number 目标侧区全失败后玩家周围总采样次数
---@field TeleportFallbackDistanceMin number 玩家周围兜底范围内半径，单位米
---@field TeleportFallbackDistanceMax number 玩家周围兜底范围外半径，单位米
---@field TeleportChannelNpcRadius number 首枪目标的保守水平占位半径，非精确碰撞体半径，单位米
---@field TeleportChannelPadding number 射击通道附加半宽，单位米
---@field TeleportChannelInset number 射击通道两端收缩距离，单位米
---@field MinSecondShotSeparation number 侧闪最小水平位移，二枪同时要求离首枪开火点至少该距离，单位米
---@field TeleportEnemyClearance number 落点周围需要优先避开的怪物范围，单位米
---@field TeleportEnemyNearClearance number 2米内无怪点不存在时优先避开的近身范围，单位米
---@field TeleportGroundRayDistance number 闪现地面检查距离，单位米
---@field TeleportGroundHorizontalTolerance number 允许的落地修正水平误差，单位米
---@field TeleportGroundVerticalTolerance number 允许的落地修正高度误差，单位米
---@field TargetScanInterval number
---@field ResultPollInterval number
---@field AllowExternalQualification boolean
---@field AllowRepeatWhenNoSecondTarget boolean 目标1附近没有其他候选时允许连续攻击目标1
---@field SourceReadyEventName string
---@field SourceReadyAnimationTime number 700004190在7000041原始动画上的秒数，用于识别被起点跳过的来源通知
---@field FirstFireEventName string
---@field SecondFireEventName string
---@field FirstHoldEventName string 首枪动画末姿势通知，须早于Action主体结束
---@field RecoilBlastEventName string
---@field RecoilBlastAnimationTime number 700012601在97原始动画上的秒数，用于识别被起点跳过的爆炸节点
---@field TeleportDepartureEffect string
---@field TeleportArrivalEffect string
---@field EnableGunFlashCamera boolean 是否启用523完整镜头演出，不影响两枪流程、时缓及震屏
---@field EnableGunFlashHardLock boolean 每枪起手对本枪目标原生硬锁一次，不持续追锁
---@field FirstShotCameraBuffKinds number[] A100首枪越肩位置、旋转和FOV
---@field FirstShotPullBackCameraBuffKinds number[] A100首枪开火后的后拉效果
---@field SecondShotCameraBuffKinds number[] A100二枪起手至97起手的特写偏移和FOV
---@field SecondShotPushCameraBuffKinds number[] A100确认97起手后的回弹和FOV
---@field SecondCameraSlowBuff number 二枪镜头拉近期间的短世界时缓
---@field _secondCameraSlowActive boolean 本轮是否施加了专用镜头时缓
---@field SecondFireShakeMagic number D100二枪0.12秒开火的一次性短震屏Magic
---@field GunFlashCameraAllBuffKinds number[] 523本轮可能施加的全部镜头效果
---@field _cameraPhase number 0未接管，1首枪越肩，2首枪后拉，3二枪提交，4二枪持镜特写，5后摇起手回弹
---@field _cameraTarget number 当前镜头显示的实际射击目标
---@field _cameraOriginalTarget number 本轮接管前的原生聚焦目标
---@field _cameraSettingTarget boolean 正在设置镜头目标，用于忽略自身引发的锁定变化
local XBuffScript7100523 = XDlcScriptManager.RegBuffScript(7100523, "XBuffScript7100523", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug
local ENpcCampType = ENpcCampType

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100523:Ctor()
    -- 以下均为本效果的可调参数，时间单位秒、距离单位米；三级不改变固定两枪流程。
    self.MainBuff = 7100523
    self.UseInPlaceFlash = true -- 原地模式：首枪不换位，跳过坐标传送、瞬间转头及闪现特效；转向由A100正式转向帧控制。
    self.FirstQualificationBuff = 7100524
    self.SecondQualificationBuff = 7100591
    self.FreezeBuff = 7100592
    self.ControlMoveBuff = 7100604
    self.ControlSkillBuff = 7100606
    self.LockLifeBuff = 7100594 -- 表内添加Npc状态43，10秒安全寿命，流程结束按本人实例移除。
    self.PoseHoldBuff = 7100595 -- D100：修改速率Buff，倍率0、安全寿命3秒；只定格本人，不跟随本人速率计时。
    self.ShotSlowBuff = 7100596 -- D100：仅首枪自身倍率0.25、安全寿命8秒；首枪到末姿势时移除。
    self.FirstSkill = 7000129
    self.FixedSecondSkill = 0 -- 调试开关：0恢复原轮换；7000125固定B，7000127固定C，7000128固定D。
    self.SecondSkillCandidates = self.FixedSecondSkill == 0 and {7000125, 7000127, 7000128} or {self.FixedSecondSkill}
    self.SecondSkill = 0
    self.FirstAction = 7000129
    self.SecondAction = 0
    self.RecoilAction = 7000126
    self.ExecutionPresentationAction = 7000136
    self.ExecutionPresentationExtraSeconds = 4.0 -- 只在本轮7000136真实起手后延长锁血与总截止时间。
    self._executionPresentationRequested = false
    self._executionPresentationStarted = false
    self._executionPresentationEnded = false
    self._executionPresentationActionCastId = 0
    self._executionPresentationBudgetSeconds = 0
    self.ShotHitMissiles = {700012401, 700012501} -- 两枪目标位置受击弹，只触发怪物动作，不承担伤害与特效。
    self.BlastHitMissile = 700012602 -- 最终爆炸只补正式受击，范围内旁怪不追加伤害。
    self.BlastHitLaunch = 700012501 -- 复用已有目标位置发射器，不新增发射器配置。
    self.BlueDetectMissile = 700012601 -- 只检测蓝色状态，伤害与表现仍由原流程唯一结算。
    self.ShotHitEffectMagic = 7100495 -- 97原生爆点，不等待伤害结果。
    self.ShotHitEffectMagics = {7100493, 7100495, 7100496} -- 两枪三层原生命中反馈，保持资源随怪物时间倍率冻结。
    self.ShotEffectRetrySeconds = 0.08 -- 只在短窗口内确认或补发，不重复请求伤害。
    self.ShotEffectMaxAttempts = 3 -- 首次加最多两轮补发，超限只报告一次，不阻塞技能。
    self.ShotHitEffect = "FxZhihuiguanPoren02" -- 目标失效时保留最后记录坐标的同资源兜底。
    self.SecondInputDelaySeconds = 1 -- 从首枪正式开火帧计时，到点开放蓝球和普攻，允许打断未播完的首枪。
    self._secondWindowOpensAt = 0
    self.ShotSelfPauseMagic = 7100652 -- D100：首枪有效伤害确认后触发本人短顿帧。
    self.ShotTargetPauseMagic = 7100653 -- D100：命中目标短顿帧。
    self.ShotHitShakeMagic = 7100654 -- D100：弹着小震屏；97沿用原处决震屏。
    self.SecondFireShakeMagic = 7100655 -- D100：上下短震屏，只在二枪正式开火事件去重后触发一次。
    self.ShotTargetPauseSeconds = 0.06 -- 与D100目标顿帧保持一致，不占用原受击展示时间。
    self.HitDisplaySeconds = 0.20 -- 与0.06秒短顿帧合计：开火后0.26战斗秒定身，不等待伤害回包。
    self.LockLifeMaxHoldSeconds = 6.0 -- 先保证523自身97后摇完整；与7100529的实际冲突以实机日志为准。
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
    self.FirstWindowSeconds = 5 -- 首枪资格安全上限，单位战斗秒；原生枪斩杀后摇退出不再提前撤销已发出的资格。
    self.FirstCameraPrepareSeconds = 0.75 -- 先让原生镜头转向候选，再发524；准备期间不申请世界时缓。
    self.SecondWaitSeconds = 0.45 -- 自动接续时点须早于7100591与7100595的安全寿命。
    self.SecondHandoffGraceSeconds = 0.45 -- 只延长本轮专用资格，起手或取消即按实例移除。
    self.SourceTimeoutSeconds = 12
    self.ResultTimeoutSeconds = 8
    self.FirstPlayerTargetRange = 20
    self.SourceTargetRange = 20
    self.SecondTargetRange = 10
    self.TeleportSideAngleMin = 60 -- 左右侧各以90度为中心，范围采样而非固定角度。
    self.TeleportSideAngleMax = 120
    self.TeleportSideDistanceMin = 6.5 -- 目标侧区内、外半径，单位米。
    self.TeleportSideDistanceMax = 9.5
    self.TeleportPreferredDistance = 8 -- 只参与合格点排序，不限制采样距离。
    self.TeleportCandidateAttempts = 12 -- 两侧各6次；在角度、半径分区内取随机点，不创建候选表。
    self.TeleportFallbackAttempts = 6 -- 仅在目标侧区无合格点时启用。
    self.TeleportFallbackDistanceMin = 6
    self.TeleportFallbackDistanceMax = 8
    self.TeleportChannelNpcRadius = 0.8 -- 公开代理暂不提供目标胶囊尺寸，使用保守占位值，不读取私有组件。
    self.TeleportChannelPadding = 0.2
    self.TeleportChannelInset = 0.3 -- 只判断两端内缩后的通道，避免把终点外的怪算成途中遮挡。
    self.MinSecondShotSeparation = 6 -- 首枪距起手点至少6米，二枪距当前点和首枪开火点都至少6米。
    self.TeleportEnemyClearance = 2 -- 优先选2米内没有活怪的落点。
    self.TeleportEnemyNearClearance = 1 -- 无2米空点时，优先1米内无怪，再比怪物数量。
    self.TeleportGroundRayDistance = 4
    self.TeleportGroundHorizontalTolerance = 1.2 -- 允许正式接口小幅裁剪或挤出，最终落点仍须通过范围和最小位移检查。
    self.TeleportGroundVerticalTolerance = 0.3 -- 独立限制导航面吸附实际地面的高度修正，不替代水平容差。
    self.TeleportWallRayHeight = 1 -- 复用Char_1061的正式可到达导航接口起点高度。
    self.TeleportWallInset = 1 -- 复用Char_1061：命中空气墙后由正式接口向墙内退让1米。
    self.TeleportNavMeshRangeXZ = 2 -- 扩大局部搜索范围；最终位置仍经正式路径裁剪与角色容纳检查。
    self.TeleportNavMeshRangeY = 3 -- 复用Char_7013的局部搜索高度，仍须核对最终地面高度。
    -- 临时枪口与目标点偏移，单位米；原发射器是本人(0,1.5,1.5)、目标高度2。
    -- 以下枪口参数用于诊断发弹坐标，实际枪口和飞行方向由两枪对应的飞行表现弹Launch配置决定。
    self.MuzzleHeight = 1.5
    self.MuzzleForward = 1.5
    self.ShotTargetHeight = 1.0 -- 无部位骨骼时的目标根节点高度回退；命中弹需要落在目标受击体范围内。
    self.TargetScanInterval = 0.2
    self.ResultPollInterval = 0.05
    self.AllowExternalQualification = true
    self.AllowRepeatWhenNoSecondTarget = true
    self.SourceReadyEventName = "GunSnipeRecoilReady"
    self.SourceReadyAnimationTime = 0.15 -- 与A100的700004190通知帧保持一致，仅适配7000041的非零动画起点。
    self.FirstFireEventName = "GunFlash1Fire"
    self.SecondFireEventName = "GunFlash2Fire"
    self.FirstHoldEventName = "GunFlash1Hold" -- A100：700012909，首枪动画末姿势通知。
    self.RecoilBlastEventName = "GunFlashRecoilBlast" -- A100帧事件700012601。
    self.RecoilBlastAnimationTime = 0.25 -- 原始动画时间，须与700012601的D列保持一致；起点已越过时在97正式起手开放结算。
    self.TeleportDepartureEffect = ""
    self.TeleportArrivalEffect = "FxZhihuiguanAtk117shanxian"
    self.EnableGunFlashCamera = false -- 完整演出开关：越肩、后拉、特写、回弹及622机位锁。
    self.BreakRecoveryLockBuff = 7100667
    self._breakRecoveryLockUUIDs = {0, 0}
    self.EnableGunFlashHardLock = true -- 复用529的一次原生硬锁节奏；完整镜头及7000136官方帧事件镜头独立。
    self.FirstShotCameraBuffKinds = {7100597, 7100598, 7100599}
    self.FirstShotPullBackCameraBuffKinds = {7100645}
    self.SecondCameraSlowBuff = 7100656 -- A100：0.3倍世界时缓，寿命0.09战斗秒；正常1倍基准下实际约0.3秒，与620/621渐入同步。
    self._secondCameraSlowActive = false
    self.SecondShotCameraBuffKinds = {7100620, 7100621}
    self.TeleportCameraHoldBuff = 7100622 -- 原表寿命0.25秒，解除后机位过渡0.18秒，不增加动作等待。
    self._teleportCameraHoldUUID = 0
    self._teleportCameraHoldRequested = false
    self.SecondShotPushCameraBuffKinds = {7100646, 7100647}
    self.GunFlashCameraAllBuffKinds = {7100597, 7100598, 7100599, 7100620, 7100621, 7100645, 7100646, 7100647}
    self._cameraPhase = 0
    self._cameraTarget = 0
    self._cameraOriginalTarget = 0
    self._cameraSettingTarget = false
    -- 表中实际伤害和弱点倍率可单独调，不在这里重复放大正式伤害。
    self._character = false
    self._characterBindPending = false
    self.CharacterBindRetrySeconds = 0.25 -- 角色脚本等待绑定的查询间隔，单位：Buff更新秒。
    self._characterBindRetryLeft = 0
    self._characterBindAttempts = 0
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
    self._sourceReleaseDeathReady = false
    self._sourceReady = false
    self._firstWindowDetachedFromSource = false
    self._preparedSourceAction = 0
    self._preparedSourceTarget = 0
    self._preparedSourceTime = 0
    self._aimExitTime = -1
    self._sourceSlowActive = false
    self._nextFirstTargetCheckAt = 0
    self._firstQualificationReadyAt = 0
    self._firstQualificationTargetId = 0
    self._firstQualificationTargetActor = false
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
    self._blueDetectMissileIds = { 0, 0 } -- 仅登记本轮检测弹生命周期。
    self._hitPresentationStarted = { false, false }
    self._shotEffectUUIDs = {{0, 0, 0}, {0, 0, 0}}
    self._shotEffectAttempts = {0, 0}
    self._shotEffectRetryAt = {0, 0}
    self._shotEffectClosed = {false, false}
    self._shotEffectRequestStage = 0
    self._shotEffectRequestId = 0
    self._shotFired = { false, false }
    self._shotHit = { false, false }
    self._shotFinished = { false, false }
    self._freezeRequested = { false, false }
    self._controlMoveRequested = { false, false }
    self._controlSkillRequested = { false, false }
    self._lockRequested = { false, false }
    self._controlMoveUUIDs = { 0, 0 }
    self._controlSkillUUIDs = { 0, 0 }
    self._lockUUIDs = { 0, 0 }
    self._lockStartedAt = { 0, 0 }
    self._launchPosition = { x = 0, y = 0, z = 0 }
    self._shotTargetPositions = { { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 } }
    self._shotStartPositions = { { x = 0, y = 0, z = 0 }, { x = 0, y = 0, z = 0 } }
    self._shotDamageRequested = { false, false }
    self._shotDamageCompleted = { false, false }
    self._shotResultReceived = { false, false }
    self._blastResultReceived = { false, false }
    self._shotTargetPositionValid = { false, false }
    self._blastEffectPlayed = { false, false }
    self._processingBlasts = false
    self.CleanupRetrySeconds = 0.2 -- 仅有未确认Buff时限频补清理。
    self.CleanupMaxAttempts = 3 -- 含首次请求，超限保留编号但停止自动重试。
    self._cleanupNpcIds = {} ---@type table<string, number> NPC编号:Buff实例编号到所属NPC编号。
    self._cleanupBuffUUIDs = {} ---@type table<string, number> 组合键到原Buff实例编号，移除接口仍使用原编号。
    self._cleanupActors = {} ---@type table<string, userdata|boolean> 按组合键保留原目标身份，避免同编号替换。
    self._cleanupAttempts = {} ---@type table<string, number> 每个NPC的Buff实例已请求的移除次数。
    self.CleanupMaxQueryFailures = 10 -- 查询失败单独限次，不占用3次移除请求预算。
    self._cleanupQueryFailures = {} ---@type table<string, number> 每个NPC的Buff实例累计查询失败次数。
    self._cleanupRetryArmed = false
    self._cleanupRetryLeft = 0
    self._gunFlashFailureRounds = {} ---@type table<string, number> 本轮同原因异常只记录一次。
    self._shotRequestFailed = {false, false}
    self._blastRequestFailed = {false, false}
    self._deathRequestFailed = {false, false}
    self._resultWaitStarted = false
    self.BlastFallbackEffect = "FxZhihuiguanPoren02"
    self._freezeDueAt = { 0, 0 }
    self._freezeApplied = { false, false }
    self._displayCompleted = { false, false }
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
    self._shotSlowActive = false
    self._secondBodyEnded = false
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
    if self.EnableGunFlashCamera then
        self._proxy:RegisterEvent(EWorldEvent.LockTargetChanged)
    end
    -- 源表兼有本人和广播范围；同时订阅，回调仍核对本人、动作、批次并按每枪去重。
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillActionKeyframeSendEvent)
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
    self._active = false
    self._terminated = false
    self._character = false
    self._characterBindPending = true
    self._characterBindRetryLeft = 0
    self._characterBindAttempts = 0
    -- 出生Magic早于角色脚本登记；首次更新开始静默等待，初始化链中不施加新增Buff。
    if IsDebug then
        XLog.Debug("[枪一闪523] 初始化20261211_523清理组合键_v35，等待角色脚本，角色", self._uuid, "实例", self._buffUUID,
            "绑定重试间隔", self.CharacterBindRetrySeconds,
            "原地模式", self.UseInPlaceFlash, "完整镜头", self.EnableGunFlashCamera,
            "起手原生硬锁", self.EnableGunFlashHardLock, "首枪", self.FirstSkill,
            "首枪等待秒数", self.FirstWindowSeconds, "镜头准备秒数", self.FirstCameraPrepareSeconds, "固定二枪技能", self.FixedSecondSkill,
            "二枪候选", table.concat(self.SecondSkillCandidates, ","),
            "二枪等待秒数", self.SecondWaitSeconds, "落点特效", self.TeleportArrivalEffect,
            "二枪纯表现动作", self.ExecutionPresentationAction, "后摇动作", self.RecoilAction,
            "首枪原地起手", true, "二枪加速Buff", 7100651, "两枪索敌仅阵营2_v35")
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
    if buffId == self.BreakRecoveryLockBuff and casterUUID == self._uuid then
        if self._active and not self._isClearing and self._state >= 2 then
            for stage = 1, 2 do
                if self._targetIds[stage] == npcUUID and self._targetActors[stage] == self._proxy.Level:GetActor(npcUUID) then
                    self._breakRecoveryLockUUIDs[stage] = buffUUID
                    if self._targetIds[1] == self._targetIds[2] then
                        self._breakRecoveryLockUUIDs[1], self._breakRecoveryLockUUIDs[2] = buffUUID, buffUUID
                    end
                    if IsDebug then
                        XLog.Debug("[枪一闪523] 目标锁韧Buff实际添加，角色", self._uuid, "轮", self._round, "阶段", stage,
                            "目标", npcUUID, "Buff", buffId, "实例", buffUUID)
                    end
                    return
                end
            end
        end
        -- 已结束或原实体失效后的迟到添加，只移除本次确认的专用实例。
        self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, npcUUID, buffUUID)
        return
    end
    if not self._active or casterUUID ~= self._uuid then
        return
    end
    if npcUUID == self._uuid then
        if buffId == self.TeleportCameraHoldBuff and self._teleportCameraHoldRequested and self._teleportCameraHoldUUID == 0 then
            self._teleportCameraHoldUUID = buffUUID
        end
        if buffId == self.ShotSlowBuff and (self._state == 2 or self._state == 4) then
            self._shotSlowActive = true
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
    elseif buffId == self.ShotHitEffectMagics[1] or buffId == self.ShotHitEffectMagics[2] or buffId == self.ShotHitEffectMagics[3] then
        local effectIndex = buffId == self.ShotHitEffectMagics[1] and 1 or buffId == self.ShotHitEffectMagics[2] and 2 or 3
        local stage = self._shotEffectRequestStage
        if stage == 0 or self._shotEffectRequestId ~= buffId or self._targetIds[stage] ~= npcUUID then
            stage = 0
            -- 两枪同目标时优先认领最近开火、仍等待该效果的阶段。
            for index = 2, 1, -1 do
                if self._targetIds[index] == npcUUID and self._hitPresentationStarted[index] and not self._shotEffectClosed[index]
                    and self._shotEffectAttempts[index] > 0 and self._shotEffectUUIDs[index][effectIndex] == 0 then
                    stage = index
                    break
                end
            end
        end
        if stage > 0 and not self._isClearing and not self._shotEffectClosed[stage]
            and self._targetActors[stage] == self._proxy.Level:GetActor(npcUUID) and self._shotEffectUUIDs[stage][effectIndex] == 0 then
            self._shotEffectUUIDs[stage][effectIndex] = buffUUID
            if IsDebug then
                XLog.Debug("[枪一闪523] 原生命中特效实际添加，角色", self._uuid, "轮", self._round, "阶段", stage,
                    "目标", npcUUID, "Buff", buffId, "实例", buffUUID, "请求轮数", self._shotEffectAttempts[stage])
            end
        end
    elseif buffId == self.FreezeBuff or buffId == self.LockLifeBuff or buffId == self.ControlMoveBuff or buffId == self.ControlSkillBuff then
        for stage = 1, 2 do
            if self._targetIds[stage] == npcUUID then
                if buffId == self.FreezeBuff and self._freezeRequested[stage] and self._freezeUUIDs[stage] == 0 then
                    self._freezeUUIDs[stage] = buffUUID
                    break
                elseif buffId == self.LockLifeBuff and self._lockRequested[stage] and self._lockUUIDs[stage] == 0 then
                    self._lockUUIDs[stage] = buffUUID
                    break
                elseif buffId == self.ControlMoveBuff and self._controlMoveRequested[stage] and self._controlMoveUUIDs[stage] == 0 then
                    self._controlMoveUUIDs[stage] = buffUUID
                    break
                elseif buffId == self.ControlSkillBuff and self._controlSkillRequested[stage] and self._controlSkillUUIDs[stage] == 0 then
                    self._controlSkillUUIDs[stage] = buffUUID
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
    self:ConfirmGunFlashCleanup(npcUUID, buffUUID)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID ~= self._uuid then
        if buffId == self.BreakRecoveryLockBuff and self._breakRecoveryLockUUIDs then
            for stage = 1, 2 do
                if self._targetIds[stage] == npcUUID and self._breakRecoveryLockUUIDs[stage] == buffUUID then
                    self._breakRecoveryLockUUIDs[stage] = 0
                end
            end
        end
        for stage = 1, 2 do
            if self._targetIds[stage] == npcUUID then
                for effectIndex = 1, #self.ShotHitEffectMagics do
                    if self._shotEffectUUIDs[stage][effectIndex] == buffUUID then
                        self._shotEffectUUIDs[stage][effectIndex] = 0
                    end
                end
            end
        end
        for stage = 1, 2 do
            if buffId == self.FreezeBuff and self._targetIds[stage] == npcUUID and self._freezeUUIDs[stage] == buffUUID then
                self._freezeUUIDs[stage] = 0
            elseif buffId == self.ControlMoveBuff and self._targetIds[stage] == npcUUID and self._controlMoveUUIDs[stage] == buffUUID then
                self._controlMoveUUIDs[stage] = 0
            elseif buffId == self.ControlSkillBuff and self._targetIds[stage] == npcUUID and self._controlSkillUUIDs[stage] == buffUUID then
                self._controlSkillUUIDs[stage] = 0
            elseif buffId == self.LockLifeBuff and self._targetIds[stage] == npcUUID and self._lockUUIDs[stage] == buffUUID then
                self._lockUUIDs[stage] = 0
                if not self._isClearing and not self._finalized and IsDebug then
                    XLog.Warning("[枪一闪523] 本轮锁血提前失效，保留两枪后摇，角色", self._uuid, "轮", self._round,
                        "阶段", stage, "目标", npcUUID, "Buff实例", buffUUID)
                end
            end
        end
        return
    end
    if buffId == self.MainBuff and buffUUID == self._buffUUID then
        self._characterBindPending = false
        self:ResetGunFlash("主Buff移除")
        self._active = false
    elseif buffId == self.TeleportCameraHoldBuff and buffUUID == self._teleportCameraHoldUUID then
        self._teleportCameraHoldUUID = 0
        if IsDebug then
            XLog.Debug("[枪一闪523] 二枪闪前机位锁到期或被移除，角色", self._uuid, "轮", self._round,
                "动作", self.SecondAction, "目标", self._targetIds[2], "Buff", buffId, "实例", buffUUID)
        end
    elseif buffId == self.GunSnipeSlowBuff and casterUUID == self._uuid and self._sourceSlowActive then
        self._sourceSlowActive = false
        if not self._isClearing and self._state == 1 then
            self:DetachGunFlashFirstWindowFromSource("来源世界时缓到期或被移除")
        end
    elseif buffId == self.SecondCameraSlowBuff and casterUUID == self._uuid and self._secondCameraSlowActive then
        self._secondCameraSlowActive = false
        if IsDebug then
            XLog.Debug("[枪一闪523] 二枪拉近世界时缓到期或被移除，角色", self._uuid, "轮", self._round,
                "动作", self.SecondAction, "动作批次", self._actionCastIds[2], "目标", self._cameraTarget, "Buff", buffId, "Buff实例", buffUUID)
        end
    elseif buffId == self.ShotSlowBuff and casterUUID == self._uuid then
        self._shotSlowActive = false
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
            if self._state == 2 and args.LauncherNpcUUID == self._uuid and not args.IsAbort
                and args.SkillActionCastId == self._actionCastIds[1] and args.SkillCastId == self._skillCastIds[1] then
                self._poseHoldActionPending = false
                self:OpenGunFlashSecondWindow()
                XLog.Warning("[枪一闪523] 首枪主体结束未取得末姿势，继续二枪窗口，角色", self._uuid, "轮", self._round)
            end
        elseif self._state == 4 and args.SkillActionId == self.SecondAction
            and args.LauncherNpcUUID == self._uuid and not args.IsAbort
            and args.SkillId == self.SecondSkill and args.SkillActionCastId == self._actionCastIds[2]
            and args.SkillCastId == self._skillCastIds[2] then
            self._secondBodyEnded = true
            if IsDebug then
                XLog.Debug("[枪一闪523] 第二枪正式动作主体完整播放结束，角色", self._uuid, "轮", self._round,
                    "技能", self.SecondSkill, "动作", self.SecondAction, "批次", self._actionCastIds[2],
                    "目标", self._targetIds[2], "弹着结算完成", self._shotDamageCompleted[2])
            end
            if not self._shotFired[2] then
                self:FinishGunFlashShotWithoutResult(2, "第二枪主体结束未收到开火帧，仍接97")
            end
            -- 在主体结束回调内承接纯表现，保留正式Skill归属；命中结果不决定承接。
            self:ProcessGunFlashShots()
        elseif self._state == 7 and args.LauncherNpcUUID == self._uuid
            and args.SkillId == self.SecondSkill and args.SkillCastId == self._skillCastIds[2]
            and args.SkillActionId == self.ExecutionPresentationAction then
            self:ConfirmGunFlashExecutionPresentation()
            if self._executionPresentationStarted and args.SkillActionCastId == self._executionPresentationActionCastId then
                self:FinishGunFlashExecutionPresentation(args.IsAbort and "纯表现主体被中断" or "纯表现主体完整播放结束")
            end
        end
    elseif eventType == EWorldEvent.LockTargetChanged then
        if self.EnableGunFlashCamera and self._cameraPhase > 0 and self:IsGunFlashEnabled() then
            self:RefreshCameraTarget()
        end
    elseif eventType == EWorldEvent.NpcDie then
        self:HandleGunFlashDeath(args)
    elseif eventType == EWorldEvent.NpcRevive then
        if args.NpcId == self._uuid or args.NpcId == self._targetIds[1] or args.NpcId == self._targetIds[2] or args.NpcId == self._sourceTarget then
            self:ResetGunFlash("关联实体复活，不沿用上一条生命")
        end
    elseif eventType == EWorldEvent.MissileDead then
        for stage = 1, 2 do
            if args.MissileUUID == self._blueDetectMissileIds[stage] and args.MissileUUID > 0 then
                self._blueDetectMissileIds[stage] = 0
                if IsDebug then
                    XLog.Debug("[枪一闪523] 蓝色检测弹结束，角色", self._uuid, "轮", self._round, "阶段", stage, "子弹实例", args.MissileUUID)
                end
            end
        end
        for stage = 1, 2 do
            if self._missileIds[stage] > 0 and args.MissileUUID == self._missileIds[stage] then
                self._shotFinished[stage] = true
                -- 即时受击弹消失只记录生命周期，伤害和0.26秒定身任务不受影响。
                if IsDebug then
                    XLog.Debug("[枪一闪523] 子弹消失，角色=" .. self._uuid .. "，阶段=" .. stage
                        .. "，子弹实例=" .. args.MissileUUID .. "，伤害已结算=" .. tostring(self._shotDamageCompleted[stage]) .. "，坐标爆点已提交=" .. tostring(self._hitPresentationStarted[stage]))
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
    if self._terminated then
        return
    end
    if self._cleanupRetryArmed then
        self._cleanupRetryLeft = math.max(0, self._cleanupRetryLeft - math.max(0, dt))
        if self._cleanupRetryLeft == 0 then self:ProcessGunFlashCleanup() end
    end
    if self._characterBindPending then
        -- 未就绪不撤销等待；间隔内只更新本实例计时，绑定成功后不再查询。
        self._characterBindRetryLeft = math.max(0, self._characterBindRetryLeft - math.max(0, dt))
        if self._characterBindRetryLeft > 0 then
            return
        end
        self._characterBindRetryLeft = self.CharacterBindRetrySeconds
        if not self:TryBindGunFlashCharacter() then
            return
        end
    end
    if not self._active then
        return
    end
    if not self:IsGunFlashEnabled() then
        if self._state > 0 or self._sourceAction > 0 then
            self:ResetGunFlash("角色死亡、非主控或当前主Buff实例失效")
        end
        return
    end
    local now = self:Now()
    -- 只在本轮有待发资格时检查截止时刻，不缓存按键或占用Skill批次。
    if self._firstQualificationReadyAt > 0 and now >= self._firstQualificationReadyAt then
        self:FinishGunFlashFirstCameraPreparation()
    end
    if self._state >= 2 then
        self:ProcessGunFlashShots()
        self:ProcessGunFlashHitPresentation()
        for stage = 1, 2 do
            if self._lockStartedAt[stage] > 0 and now - self._lockStartedAt[stage] >= self.LockLifeMaxHoldSeconds + self._executionPresentationBudgetSeconds then
                self:ResetGunFlash("锁血持有超过7100529安全上限")
                return
            end
        end
    end
    if self._state == 2 and self._secondWindowOpensAt > 0 and now >= self._secondWindowOpensAt then
        self:OpenGunFlashSecondWindow()
    end
    if self._state == 3 and now >= self._windowDeadline
        and not self:RequestGunFlashSecond(self.SecondSkill, 0, 0) then
        self:ResetGunFlash("第二枪等待到期，无法预约接枪")
    end
    if now < self._nextPollAt then
        return
    end
    self._nextPollAt = now + self.ResultPollInterval
    if self._state == 7 and self._executionPresentationStarted then
        local targetOk, target = self:TryGunFlashCall("处决表现期间目标查询", self.GetGunFlashEnemy,
            self, self._targetIds[2], false)
        -- 查询报错只跳过本次目标检查，仍执行本帧总超时；确认失效才提前接97。
        if targetOk and (not target or target ~= self._targetActors[2]) then
            self:TryGunFlashCall("处决失效接97", self.FinishGunFlashExecutionPresentation,
                self, "演出期间二枪目标失效，沿记录点接原97")
        end
    end
    if self._cameraPhase > 0 and not self._proxy:CheckNpc(self._cameraTarget) then
        self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "镜头目标已移除")
    end
    if self._sourceAction > 0 and self._state == 0 and now > self._sourceExpiresAt then
        self:ClearGunSnipeSource()
    end
    if self._state == 1 then
        if now >= self._windowDeadline then
            self:ResetGunFlash("首枪窗口超过安全上限")
        elseif self._sourceAction > 0 and now >= self._nextFirstTargetCheckAt then
            self._nextFirstTargetCheckAt = now + self.TargetScanInterval
            if not self._firstWindowDetachedFromSource and not self:IsGunSnipeSourceCurrent() then
                self:DetachGunFlashFirstWindowFromSource("轮询确认来源后坐力已退出，资格继续计时")
            end
            if self:FindGunFlashTarget(1, false) == 0 then
                self:ResetGunFlash("双圆心内已无合法敌人")
            elseif self._sourceSlowActive and self._proxy:GetPlayerCount() > 1 then
                self:TryGunFlashCall("ReleaseGunSnipeSlow", self.ReleaseGunSnipeSlow, self, "战斗加入其他玩家")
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
    self._characterBindPending = false
    self:ResetGunFlash("失去控制权")
    self._active = false
    self._skills[1] = false
    self._skills[2] = false
    if self._character then
        self:TryGunFlashCall("解除角色绑定", self._character.DetachGunFlash523, self._character, self, self._buffUUID)
    end
    self._character = false
    Base.CancelControl(self)
end

function XBuffScript7100523:Terminate()
    self._characterBindPending = false
    self:ResetGunFlash("脚本卸载")
    self._active = false
    self._terminated = true
    self._skills[1] = false
    self._skills[2] = false
    if self._character then
        self:TryGunFlashCall("解除角色绑定", self._character.DetachGunFlash523, self._character, self, self._buffUUID)
    end
    self._character = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean 是否已绑定当前角色脚本
function XBuffScript7100523:TryBindGunFlashCharacter()
    self._characterBindAttempts = self._characterBindAttempts + 1
    -- 7.0版本冲锋临时实现：沿用Buff_8032072的静默查询入口。
    -- 待程序提供公开的静默脚本查询代理后替换；不修改脚本字典，也不缓存Npc或组件。
    local level = self._proxy.Level
    if not level then
        return false
    end
    local found, npc = level:TryGetActor(self._uuid)
    if not found or not npc then
        return false
    end
    local scriptId = npc.Template.ScriptId
    local levelTemplate = npc.LevelInstTemplate
    if levelTemplate and levelTemplate.ScriptId > 0 then
        scriptId = levelTemplate.ScriptId
    end
    if scriptId ~= 7000 then
        self._characterBindPending = false
        XLog.Error("[枪一闪523] 角色脚本配置错误，角色", self._uuid, "实例", self._buffUUID,
            "实际脚本", scriptId, "需要脚本", 7000)
        return false
    end
    local hasScript, scriptProxy = npc.ScriptComponent:TryGetScript(EScriptType.Npc, 7000)
    if not hasScript or not scriptProxy or not scriptProxy.Script then
        return false
    end
    local character = scriptProxy.Script
    if not character.AttachGunFlash523 or not character.GetGunFlash523 or not character.DetachGunFlash523 then
        self._characterBindPending = false
        XLog.Error("[枪一闪523] 角色脚本绑定失败，523访问接口不齐，角色", self._uuid, "实例", self._buffUUID,
            "角色脚本", 7000, "Attach接口", not not character.AttachGunFlash523,
            "Get接口", not not character.GetGunFlash523, "Detach接口", not not character.DetachGunFlash523)
        return false
    end
    self._character = character
    character:AttachGunFlash523(self, self._buffUUID)
    self._characterBindPending = false
    self._active = true
    if IsDebug then
        XLog.Debug("[枪一闪523] 角色脚本绑定成功，角色", self._uuid, "实例", self._buffUUID,
            "角色脚本", 7000, "查询次数", self._characterBindAttempts)
    end
    return true
end

-- 单项外部调用失败只影响本项，不包住整段Update，不自动重发伤害。
function XBuffScript7100523:TryGunFlashCall(reason, operation, ...)
    local ok, result, second, third, fourth, fifth, sixth = pcall(operation, ...)
    if not ok then
        local failures = self._gunFlashFailureRounds
        if not failures or failures[reason] ~= self._round then
            if failures then failures[reason] = self._round end
            XLog.Error("[枪一闪523] 单项执行异常，继续后续流程，角色", self._uuid, "轮", self._round,
                "阶段", self._state, "步骤", reason, "目标1", self._targetIds[1], "目标2", self._targetIds[2], "异常", tostring(result))
        end
        return false
    end
    return true, result, second, third, fourth, fifth, sixth
end

function XBuffScript7100523:ApplyGunFlashMagic(launcherId, targetId, magicId, level)
    return self:TryGunFlashCall("施加效果" .. magicId .. "目标" .. targetId,
        self._proxy.ApplyMagic, self._proxy, launcherId, targetId, magicId, level)
end

function XBuffScript7100523:GetGunFlashActor(npcId)
    local level = self._proxy.Level
    if not level then return nil end
    local ok, actor = self:TryGunFlashCall("读取实体" .. npcId, level.GetActor, level, npcId)
    return ok and actor or nil
end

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
---@param requireCamp2 boolean|nil 两枪选目标时要求阵营2
---@return userdata|boolean
---@return string|nil 被筛掉时的原因，用于首枪索敌诊断
function XBuffScript7100523:GetGunFlashEnemy(targetId, dead, requireCamp2)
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
    if requireCamp2 and self._proxy:GetNpcCamp(targetId) ~= ENpcCampType.Camp2 then
        return false, "非阵营2"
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

    if stage == 2 then
        local firstTargetId = self._targetIds[1]
        local firstTarget = self:GetGunFlashEnemy(firstTargetId, false)
        if firstTarget == self._targetActors[1] then
            local firstPosition = self._proxy:GetNpcPosition(firstTargetId)
            self._firstTargetPosition.x, self._firstTargetPosition.y, self._firstTargetPosition.z = firstPosition.x, firstPosition.y, firstPosition.z
        end

        local range = self.SecondTargetRange
        local bestId = 0
        local bestBroken = false
        local bestGauge = math.huge
        local bestDistance = math.huge
        -- 二枪按玩家10米与首目标10米的并集选敌，排序规则与529一致。
        for index = 1, #self._scanIds do
            local targetId = self._scanIds[index]
            local target = self:GetGunFlashEnemy(targetId, false, true)
            if target and targetId ~= firstTargetId and self._proxy:GetNpcAttribValueOptimise(targetId, 0) > 0 then
                local playerDistance = self._proxy:GetNpcDistance(self._uuid, targetId, true)
                local firstTargetDistance = self._proxy:GetNpcDistance(firstTargetId, targetId, true)
                if playerDistance <= range or firstTargetDistance <= range then
                    local broken = self._proxy:GetNpcInBrokenState(targetId)
                    if not requireBroken or broken then
                        local gauge = self._proxy:GetNpcBreakGauge(targetId)
                        local isBetter = bestId == 0
                        if not isBetter then
                            if broken ~= bestBroken then
                                isBetter = broken
                            elseif gauge ~= bestGauge then
                                isBetter = gauge < bestGauge
                            elseif playerDistance ~= bestDistance then
                                isBetter = playerDistance < bestDistance
                            else
                                isBetter = targetId < bestId
                            end
                        end
                        if isBetter then
                            bestId = targetId
                            bestBroken = broken
                            bestGauge = gauge
                            bestDistance = playerDistance
                        end
                    end
                end
            end
        end

        if bestId == 0 and self.AllowRepeatWhenNoSecondTarget and firstTarget and firstTarget == self._targetActors[1]
            and self._proxy:GetNpcCamp(firstTargetId) == ENpcCampType.Camp2
            and self._proxy:GetNpcAttribValueOptimise(firstTargetId, 0) > 0
            and (not requireBroken or self._proxy:GetNpcInBrokenState(firstTargetId)) then
            bestId = firstTargetId
        end
        return bestId
    end

    local center = self._proxy:GetNpcPosition(self._uuid)
    local centerX, centerY, centerZ = center.x, center.y, center.z
    local range = self.FirstPlayerTargetRange
    local sourcePosition = stage == 1 and self._sourceDead and self._sourceDeathPosition or false
    local rangeSquared = range * range
    local sourceRangeSquared = self.SourceTargetRange * self.SourceTargetRange
    local bestId = 0
    local bestBroken = false
    local bestGauge = math.huge
    local bestDistance = math.huge
    for index = 1, #self._scanIds do
        local targetId = self._scanIds[index]
        if self:GetGunFlashEnemy(targetId, false, true) then
            local position = self._proxy:GetNpcPosition(targetId)
            local dx, dy, dz = position.x - centerX, position.y - centerY, position.z - centerZ
            local distance = dx * dx + dy * dy + dz * dz
            local inRange = distance <= rangeSquared
            if sourcePosition and not inRange then
                local sx, sy, sz = position.x - sourcePosition.x, position.y - sourcePosition.y, position.z - sourcePosition.z
                inRange = sx * sx + sy * sy + sz * sz <= sourceRangeSquared
            end
            if inRange then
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
    return bestId
end

---@param stage number
---@param inputKey number 0预检或自动提交二枪，1普攻，15蓝球
---@return boolean
function XBuffScript7100523:CanCastGunFlash(stage, inputKey)
    if not self:IsGunFlashEnabled() or stage ~= 1 and stage ~= 2 then
        return false
    end
    if stage == 1 and self._state ~= 1 or stage == 2 and self._state ~= 3 then
        return false
    end
    if inputKey ~= 0 and inputKey ~= 1 and inputKey ~= 15 then
        return false
    end
    if stage == 2 then
        -- 首枪开火0.2秒后即允许蓝球或普攻打断接枪，不检查敌人、破韧、命中或首枪动作是否结束。
        return self._actionCastIds[1] > 0 and self.SecondSkill > 0
    end
    if self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.ForbidSkill) then
        return false
    end
    local buffId = self.FirstQualificationBuff
    if not self._proxy:CheckBuffByKind(self._uuid, buffId)
        or (stage == 1 or inputKey ~= 0) and self:Now() >= self._windowDeadline then
        return false
    end
    -- 首枪资格已由本人真实枪斩杀授予，不再依赖来源后摇仍在播放；正式动作条件和输出轨继续校验。
    return self:FindGunFlashTarget(stage, false) > 0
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
    local selected = self:IsGunFlashSecondSelected(skillId)
    local canCast = selected and self:CanCastGunFlash(2, inputKey)
    local currentAction = self._proxy:CheckNpcCurrentAction(self._uuid, self.FirstAction)
    local currentActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, self.FirstAction)
    if not selected or not canCast then
        if IsDebug then
            XLog.Debug("[枪一闪523] 接枪预检失败，角色", self._uuid, "轮", self._round, "阶段", self._state,
                "技能", skillId, "技能已选中", selected, "可施放", canCast, "首枪仍在当前动作", currentAction,
                "当前动作批次", currentActionCastId, "首枪批次", self._actionCastIds[1],
                "资格591", self._proxy:CheckBuffByKind(self._uuid, self.SecondQualificationBuff),
                "禁止技能标记", self._proxy:CheckNpcFlag(self._uuid, ENpcFlag.ForbidSkill),
                "二枪候选", self:FindGunFlashTarget(2, false))
        end
        return false
    end
    self._state = 6
    self._skillCastIds[2] = castId
    self._secondInputKey = inputKey
    self._roundDeadline = self:Now() + self.ResultTimeoutSeconds
    -- 保留591供B/C/D的正式动作条件使用。按钮可用性由等待阶段控制。
    self:TryGunFlashCall("二枪资格接续时间", self._proxy.ChangeBuffTimeByTemplateIdOptimise,
        self._proxy, self.SecondQualificationBuff, self.SecondHandoffGraceSeconds, 0, 0)
    self:TryGunFlashCall("ReleaseGunFlashPerformance", self.ReleaseGunFlashPerformance, self, "确认第二枪")
    self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, "已确认第二枪，解除首枪减速以接续新动作")
    self:TryGunFlashCall("ReleaseGunFlashPose", self.ReleaseGunFlashPose, self, "已确认第二枪，解除首枪已有末姿势定格")
    self:SubmitGunFlashSecond()
    local accepted = self._state == 4 or self._actionCastIds[2] > 0
    if accepted and IsDebug then
        XLog.Debug("[枪一闪523] 接枪已确认并直接提交第二枪，角色", self._uuid, "轮", self._round,
            "首枪动作", self.FirstAction, "首枪批次", self._actionCastIds[1], "二枪技能", skillId, "技能批次", castId,
            "二枪动作", self.SecondAction, "动作批次", self._actionCastIds[2], "按键", inputKey, "首枪目标", self._targetIds[1])
    end
    return accepted
end

---@param stage number
---@param castId number
---@param inputKey number
---@return number
function XBuffScript7100523:BeginGunFlash(stage, castId, inputKey)
    if castId <= 0 or stage == 1 and inputKey ~= 1 and inputKey ~= 15 then
        if IsDebug then
            XLog.Debug("[枪一闪523] 拒绝非蓝球/普攻的首枪或无效批次，角色", self._uuid, "阶段", stage, "技能批次", castId, "按键", inputKey)
        end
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
    local targetId = firstShot and self:FindGunFlashTarget(1, false) or self._targetIds[2]
    local target = self:GetGunFlashEnemy(targetId, false)
    if firstShot and not target then
        return 0
    end
    -- 第二枪没有活目标也保留记录点完成动作；有效命中的归属另行核对。
    self._targetIds[stage] = targetId
    self._targetActors[stage] = target or false
    self._skillCastIds[stage] = castId
    self._actionCastIds[stage] = 0
    self._state = firstShot and 2 or 4
    self._secondReadyToStart = false
    self._roundDeadline = self:Now() + self.ResultTimeoutSeconds
    if firstShot then
        local position = self._proxy:GetNpcPosition(targetId)
        self._firstTargetPosition.x, self._firstTargetPosition.y, self._firstTargetPosition.z = position.x, position.y, position.z
    end
    -- 和529一样在起手硬锁一次；后续动作、爆点与伤害沿用本枪目标，不持续追锁。
    if target then
        self:TryGunFlashCall("AcquireGunFlashBreakRecoveryLock", self.AcquireGunFlashBreakRecoveryLock, self, stage)
        self:TryGunFlashCall("LockGunFlashTarget", self.LockGunFlashTarget, self, stage, targetId)
        if self.EnableGunFlashCamera then
            self:TryGunFlashCall("EnterCameraPhase", self.EnterCameraPhase, self, firstShot and 1 or 4, targetId, "本枪技能起手")
        end
    end
    -- 阶段Buff仍保留到正式动作真正起手，锁定失败不阻断技能。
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
        and (stage == 1 and self._state == 2 or stage == 2 and (self._state == 4 or self._state == 6 or self._state == 7)) then
        if stage == 2 and self._state == 7 then
            self:FinishGunFlashExecutionPresentation("纯表现期间正式Skill失效，接原后摇收尾")
        elseif stage == 2 and self._shotFired[2] then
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
    self:ApplyGunFlashMagic(self._uuid, self._uuid, stage == 1 and self.FirstQualificationBuff or self.SecondQualificationBuff, self._proxy:GetBuffLevel())
    self._grantStage = 0
    if IsDebug then
        XLog.Debug("[枪一闪523] 开放资格，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，Buff=" .. (stage == 1 and self.FirstQualificationBuff or self.SecondQualificationBuff)
            .. "，可操作=" .. (stage == 1 and self.FirstWindowSeconds or self.SecondWaitSeconds) .. "秒")
    end
end

---@param args userdata 正式Action主体结束事件，32002按本人投递
function XBuffScript7100523:HoldGunFlashFirstPose(args)
    local launcherId = args.LauncherNpcUUID or args.LauncherUUID
    if launcherId ~= self._uuid or not self:IsGunFlashEnabled() or args.IsAbort
        or self._state ~= 2 and self._state ~= 3 or args.SkillActionId ~= self.FirstAction
        or args.SkillActionCastId ~= self._actionCastIds[1] or args.SkillId ~= self.FirstSkill then
        return
    end
    if not self._shotFired[1] then
        self:FinishGunFlashShotWithoutResult(1, "首枪未收到开火通知，继续接二枪")
    end
    if self._poseHoldRequested or self._poseHoldBuffUUID > 0 then
        return
    end
    -- 二枪资格已提前开放。若玩家尚未点击而首枪播到末姿势，就定格当前Action，不重置两秒等待。
    local poseOk, poseReady = self:TryGunFlashCall("首枪末姿势定格", self.HoldGunFlashPose, self, 1)
    self:TryGunFlashCall("首枪末姿势解除时缓", self.ReleaseGunFlashShotSlow, self, "首枪末姿势成功或失败均结束596")
    if not poseOk or not poseReady then
        self._poseHoldRequested = false
        self._poseHoldActionPending = false
        if self._state == 2 then self:OpenGunFlashSecondWindow() end
        XLog.Warning("[枪一闪523] 首枪末姿势未定格，保留二枪资格继续，角色", self._uuid, "轮", self._round)
        return
    end
    if self._state == 2 then
        self:OpenGunFlashSecondWindow()
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 首枪末姿势已定格，沿用提前开放的二枪窗口，角色", self._uuid, "轮", self._round,
            "动作", self.FirstAction, "批次", self._actionCastIds[1], "目标", self._targetIds[1], "定格实例", self._poseHoldBuffUUID,
            "二枪技能", self.SecondSkill, "剩余等待秒数", math.max(0, self._windowDeadline - self:Now()))
    end
end

function XBuffScript7100523:OpenGunFlashSecondWindow()
    if self._state ~= 2 or self._actionCastIds[1] <= 0 then
        return
    end
    self._secondWindowOpensAt = 0
    -- 只结束首枪自身输出占用，不退出Action；蓝球和普攻可经正式特许打断切入本轮B/C/D。
    if self._skills[1] then
        self:TryGunFlashCall("释放技能占用", self._skills[1].ReleaseGunFlashCast, self._skills[1], self._skillCastIds[1])
    end
    if self._state ~= 2 then
        return
    end
    local candidates = self.SecondSkillCandidates
    local nextIndex = self._secondSkillCycleCount + 1
    local selectedIndex = self._proxy:Random(nextIndex, #candidates)
    candidates[nextIndex], candidates[selectedIndex] = candidates[selectedIndex], candidates[nextIndex]
    self.SecondSkill = candidates[nextIndex]
    self:GrantGunFlashQualification(2)
    if IsDebug then
        XLog.Debug("[枪一闪523] 首枪开火后提前开放二枪，蓝球或普攻可打断首枪，角色", self._uuid, "轮", self._round,
            "首枪动作", self.FirstAction, "首枪批次", self._actionCastIds[1], "目标", self._targetIds[1],
            "Buff", self.SecondQualificationBuff, "开火后秒数", self.SecondInputDelaySeconds, "二枪技能", self.SecondSkill,
            "自动接枪等待秒数", self.SecondWaitSeconds)
    end
end

---@param stage number
---@return boolean
function XBuffScript7100523:HoldGunFlashPose(stage)
    local state = self._state
    local activeRound = self._round
    self._poseHoldActionPending = true
    self._poseHoldRequested = true
    self:ApplyGunFlashMagic(self._uuid, self._uuid, self.PoseHoldBuff, 1)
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
        XLog.Debug("[枪一闪523] 第二枪末姿势已定格，开火反馈独立推进，角色", self._uuid, "轮", self._round, "技能", self.SecondSkill,
            "动作", self.SecondAction, "批次", self._actionCastIds[2], "目标", self._targetIds[2],
            "定格实例", self._poseHoldBuffUUID, "定身时刻", self._freezeDueAt[2])
    end
    return true
end

---@param reason string
function XBuffScript7100523:ReleaseGunFlashPose(reason)
    local buffUUID = self._poseHoldBuffUUID
    self._poseHoldBuffUUID = 0
    self._poseHoldRequested = false
    self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, self._uuid, buffUUID)
    if IsDebug and buffUUID > 0 then
        XLog.Debug("[枪一闪523] 解除本轮定格，角色", self._uuid, "轮", self._round, "首枪动作", self.FirstAction,
            "二枪动作", self.SecondAction, "目标1", self._targetIds[1], "目标2", self._targetIds[2],
            "Buff", self.PoseHoldBuff, "实例", buffUUID, "原因", reason)
    end
end

---@param stage number 1首枪，2第二枪
---@return boolean
function XBuffScript7100523:StartGunFlashShotSlow(stage)
    -- 第二枪不再申请减速Buff。先核对状态，清掉本轮残留首枪减速，沿正式动作帧进入651加速。
    if stage == 2 then
        if self._state ~= 4 then
            XLog.Error("[枪一闪523] 二枪提速起手阶段无效，角色", self._uuid, "轮", self._round,
                "动作", self.SecondAction, "目标", self._targetIds[2], "阶段", self._state)
            return false
        end
        self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, "二枪起手，结束本人首枪减速")
        self:TryGunFlashCall("ReleaseSecondCameraSlow", self.ReleaseSecondCameraSlow, self, "二枪起手，不再申请656世界时缓")
        XLog.Debug("[枪一闪523] 二枪完整动作提速开始，角色", self._uuid, "轮", self._round,
            "技能", self.SecondSkill, "动作", self.SecondAction, "动作批次", self._actionCastIds[2],
            "目标", self._targetIds[2], "开火动作秒", 0.12, "开火后倍率Buff", 7100651,
            "配置预期倍率", 2.65, "主体结束动作秒", 1.133333)
        return true
    end
    -- 596仅保留首枪原有减速；不接管公共速率。
    if not self._proxy:CheckBuffByKind(self._uuid, self.ShotSlowBuff) then
        self:ApplyGunFlashMagic(self._uuid, self._uuid, self.ShotSlowBuff, 1)
    end
    local expectedState = stage == 1 and 2 or 4
    if self._state ~= expectedState or not self._proxy:CheckBuffByKind(self._uuid, self.ShotSlowBuff) then
        XLog.Error("[枪一闪523] 开火前时缓未取得，角色", self._uuid, "轮", self._round, "阶段", stage,
            "动作", stage == 1 and self.FirstAction or self.SecondAction, "目标", self._targetIds[stage], "Buff", self.ShotSlowBuff)
        return false
    end
    self._shotSlowActive = true
    if IsDebug then
        XLog.Debug("[枪一闪523] 两枪开火前自身时缓开始，角色", self._uuid, "轮", self._round, "阶段", stage,
            "动作", stage == 1 and self.FirstAction or self.SecondAction, "批次", self._actionCastIds[stage],
            "目标", self._targetIds[stage], "Buff", self.ShotSlowBuff, "开火动作时间", 0.12)
    end
    return true
end

---@param reason string
function XBuffScript7100523:ReleaseGunFlashPerformance(reason)
    -- 宿主已离场时不再调用需要有效Npc的倍率查询接口。
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    -- 新增专用动作倍率只用正式Kind接口；不增加私有Buff组件访问。
    local hasPulse = self._proxy:CheckBuffByKind(self._uuid, 7100650)
    local hasFollow = self._proxy:CheckBuffByKind(self._uuid, 7100651)
    if hasPulse then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 7100650, 0)
    end
    if hasFollow then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 7100651, 0)
    end
    if hasPulse or hasFollow then
        XLog.Debug("[枪一闪523] 专用动作倍率结束，角色", self._uuid, "轮", self._round,
            "冲量Buff", 7100650, "枪后Buff", 7100651, "原因", reason)
    end
end

---@param reason string
function XBuffScript7100523:ReleaseGunFlashShotSlow(reason)
    if not self._shotSlowActive then
        return
    end
    -- 596仅由本词缀两枪使用。通过正式Kind清理本专用时缓，不新增内部Buff组件访问。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, self.ShotSlowBuff, 0)
    self._shotSlowActive = false
    if IsDebug then
        XLog.Debug("[枪一闪523] 开火前自身时缓结束，角色", self._uuid, "轮", self._round,
            "首枪动作", self.FirstAction, "二枪动作", self.SecondAction, "Buff", self.ShotSlowBuff, "原因", reason)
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
                self:DetachGunFlashFirstWindowFromSource(args.IsAbort and "来源后坐力被打断，已发首枪资格保留" or "来源后坐力播放结束，已发首枪资格保留")
            elseif self._state == 0 then
                if IsDebug and actionId == self.GunSnipeAction and self._sourceReady and not self._sourceDead then
                    XLog.Debug("[枪一闪523] 原生枪狙杀退出时未确认目标死亡，未发放词缀首枪资格，角色", self._uuid,
                        "动作", actionId, "批次", self._sourceCastId, "目标", self._sourceTarget, "资格", self.FirstQualificationBuff, "动作中断", args.IsAbort)
                end
                self:ClearGunSnipeSource()
            end
        end
        if actionId == self.FirstAction and self._state == 6 then
            -- 正式接二枪会退出首枪Action；保留首枪0.26秒定身任务，不把接续误判为整轮取消。
            if IsDebug then
                XLog.Debug("[枪一闪523] 首枪退出正在接二枪，保留开火反馈与定身计时，角色", self._uuid, "轮", self._round,
                    "首枪动作", actionId, "首枪批次", self._actionCastIds[1], "首枪目标", self._targetIds[1], "二枪技能", self.SecondSkill)
            end
            return
        elseif actionId == self.FirstAction and self._state == 3 then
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
            if args.IsAbort and not self._isTransitioning then
                self:ResetGunFlash("首枪等待接枪时被外部中断")
            elseif IsDebug then
                XLog.Debug("[枪一闪523] 首枪正常退出保留二枪资格和定身计时，角色", self._uuid, "轮", self._round, "动作", actionId, "目标", self._targetIds[1])
            end
        elseif actionId == self.FirstAction and self._state == 2 then
            if args.IsAbort and not self._isTransitioning then
                self:ResetGunFlash("第一枪动作被中断")
            elseif self._shotFired[1] then
                -- 正常退出不依赖末姿势通知；已开火就继续二枪资格，计时不随Action退出丢失。
                self:OpenGunFlashSecondWindow()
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
        elseif actionId == self.ExecutionPresentationAction and self._state == 7 and self._executionPresentationStarted then
            -- 退出通知没有批次；当前仍是本轮演出说明是旧通知，不能截断新动作。
            local hasAction, skillId, skillCastId, currentAction, actionCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
            if hasAction and skillId == self.SecondSkill and skillCastId == self._skillCastIds[2]
                and currentAction == actionId and actionCastId == self._executionPresentationActionCastId then
                return
            end
            self:FinishGunFlashExecutionPresentation(args.IsAbort and "纯表现动作被中断" or "纯表现动作退出，接原97")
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
        if actionId == self.RecoilAction and self._state == 5 then
            self._recoilActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
            -- 起手前只保留原有动作批次登记；等正式起手成功通知后再切镜，不提前撤掉620/621。
        end
        return
    end
    if args.IsAbort then
        return
    end
    if actionId == self.ExecutionPresentationAction and self._state == 7 then
        self:ConfirmGunFlashExecutionPresentation()
        return
    end
    if actionId == self.RecoilAction and self._state == 5 then
        self._recoilActionCastId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
        -- 从非零动画起点播放会跳过此前帧事件。仅在97真实起手后补开放，不在提交前结算，也不提前结束后摇。
        if not self._recoilBlastReady and not self._recoilEnded then
            local recoilTemplate = self._proxy:GetSkillActionTemplate(actionId)
            if recoilTemplate and recoilTemplate.StartTime >= self.RecoilBlastAnimationTime then
                self._recoilBlastReady = true
                if IsDebug then
                    XLog.Debug("[枪一闪523] 97起点越过爆炸帧，开放本轮结算，角色", self._uuid, "轮", self._round, "动作", actionId,
                        "动作批次", self._recoilActionCastId, "动画起点", recoilTemplate.StartTime, "爆炸动画时点", self.RecoilBlastAnimationTime,
                        "帧事件", 700012601, "目标1", self._targetIds[1], "目标2", self._targetIds[2], "伤害Magic", self.BlastDamage)
                end
            end
        end
        -- 仅在本轮二枪镜头仍被接管时退出目标对准或切回弹；重复通知不重新抢镜。
        if self._cameraPhase == 4 then
            local cameraOk, cameraReady = self:TryGunFlashCall("97起手镜头", self.EnterCameraPhase,
                self, 5, self._targetIds[2], "97后摇确认起手，结束二枪特写")
            if IsDebug then
                XLog.Debug("[枪一闪523] 97确认起手后切换镜头，角色", self._uuid, "轮", self._round,
                    "动作", actionId, "动作批次", self._recoilActionCastId, "目标", self._targetIds[2],
                    "镜头阶段成功", cameraReady, "镜头方式",
                    self.EnableGunFlashCamera and "回弹" or "解除目标对准")
            end
        end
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
            -- 原生枪斩杀可从Attack119的非零起点播放；被跳过的来源通知只在本Buff登记，不补发公共帧事件。
            if actionId == self.GunSnipeAction then
                local sourceTemplate = self._proxy:GetSkillActionTemplate(actionId)
                if sourceTemplate and sourceTemplate.StartTime >= self.SourceReadyAnimationTime then
                    self._sourceReady = true
                    if IsDebug then
                        XLog.Debug("[枪一闪523] 枪斩杀起点越过来源通知，登记本批次节点已到，角色", self._uuid, "动作", actionId,
                            "动作批次", self._sourceCastId, "目标", self._sourceTarget, "动画起点", sourceTemplate.StartTime,
                            "通知动画时点", self.SourceReadyAnimationTime, "帧事件", 700004190, "仍等待真实死亡", true)
                    end
                end
            end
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
            self:TryGunFlashCall("ReleaseGunSnipeSlow", self.ReleaseGunSnipeSlow, self, "首枪动作真正开始")
        else
            self._poseHoldActionPending = false
        end
        self._actionCastIds[stage] = actionCastId
        if IsDebug then
            local startPosition = self._shotStartPositions[stage]
            startPosition.x, startPosition.y, startPosition.z = self._proxy:GetNpcPositionOptimise(self._uuid)
        end
        if stage == 2 then
            self._secondBodyEnded = false
        end
        local slowOk, slowReady = self:TryGunFlashCall("起手自身时缓", self.StartGunFlashShotSlow, self, stage)
        if not slowOk or not slowReady then
            XLog.Warning("[枪一闪523] 起手时缓未取得，按原动作速度继续，角色", self._uuid, "轮", self._round, "阶段", stage)
        end
        self._isTransitioning = true
        self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, self._uuid, self._stageBuffUUIDs[stage])
        self._stageBuffUUIDs[stage] = 0
        self._isTransitioning = false
        -- 正式动作起手只禁止移动和施法，保留正常idle与受击动画；7100592在受击弹命中后延迟施加。
        local controlOk, controlReady = self:TryGunFlashCall("起手目标控制" .. stage, self.AcquireGunFlashControl, self, stage)
        if (not controlOk or not controlReady) and IsDebug then
            XLog.Warning("[枪一闪523] 开火前目标禁移禁法未取得，发弹前再次核对，角色", self._uuid, "轮", self._round,
                "阶段", stage, "目标", self._targetIds[stage], "动作", actionId,
                "禁移Buff", self.ControlMoveBuff, "禁法Buff", self.ControlSkillBuff)
        end
        local lockOk, lockReady = self:TryGunFlashCall("起手锁血" .. stage, self.AcquireGunFlashLock, self, stage)
        if (not lockOk or not lockReady) and IsDebug then
            XLog.Warning("[枪一闪523] 本轮目标锁血未取得，保留两枪和后摇动作，角色", self._uuid, "轮", self._round,
                "阶段", stage, "目标", self._targetIds[stage], "动作", actionId)
        end
        if stage == 1 then
            -- 原地模式跳过换位及立即转向；保留同一入口和0.12秒开火时序，A100帧事件负责本枪瞄准。
            self:TryGunFlashCall("TeleportGunFlash", self.TeleportGunFlash, self, 1)
            self:TryGunFlashCall("EnterCameraPhase", self.EnterCameraPhase, self, 1, self._targetIds[1], "首枪正式起手")
        else
            self:TryGunFlashCall("EnterCameraPhase", self.EnterCameraPhase, self, 4, self._targetIds[2], "二枪正式起手")
            -- 第二枪不申请656，开火后651负责整体提速；136沿自己的表现帧播放。
            local count = self._secondSkillCycleCount + 1
            local total = #self.SecondSkillCandidates
            self._secondSkillCycleCount = count % total
            if IsDebug then
                XLog.Debug("[枪一闪523] 二枪切片计数，角色", self._uuid, "轮", self._round, "技能", skillId, "动作", actionId,
                    "动作批次", actionCastId, "目标", self._targetIds[2], "本组已触发", count, "本组总数", total)
            end
        end
        -- 与529一致：正式起手后再次提交本枪硬锁，覆盖起手阶段的原生锁定变化。
        self:TryGunFlashCall("LockGunFlashTarget", self.LockGunFlashTarget, self, stage, self._targetIds[stage])
        self:TryGunFlashCall("TraceGunFlashLock", self.TraceGunFlashLock, self, stage, "动作真正开始")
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
    if args.EventName == self.FirstHoldEventName then
        self:HoldGunFlashFirstPose(args)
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
    self:TryGunFlashCall("TraceGunFlashLock", self.TraceGunFlashLock, self, stage, "正式开火帧")
    if IsDebug then
        XLog.Debug("[枪一闪523] 收到正式开火帧，角色", self._uuid, "轮", self._round, "阶段", stage,
            "事件", args.EventName, "帧事件", args.KeyframeId, "动作", args.SkillActionId, "批次", args.SkillActionCastId)
    end
    if stage == 1 then
        self._secondWindowOpensAt = self:Now() + self.SecondInputDelaySeconds
    end
    if stage == 2 then
        self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, "第二枪正式0.12秒开火帧，恢复动作速度")
    end
    if stage == 1 then
        self:TryGunFlashCall("EnterCameraPhase", self.EnterCameraPhase, self, 2, self._targetIds[stage], "首枪开火")
    else
        -- 世界时缓只覆盖拉近过程；开火保留620/621，直到97确认起手才转入回弹阶段。
        self:TryGunFlashCall("ReleaseSecondCameraSlow", self.ReleaseSecondCameraSlow, self, "第二枪开火，保留特写并结束拉近时缓")
    end
    -- 先提交独立于子弹和伤害回包的开火反馈；蓝色检测弹失败不能掐掉本枪表现。
    local round = self._round
    self:TryGunFlashCall("开火准备" .. stage, self.PrepareGunFlashFire, self, stage)
    if self._round == round and self._state >= 2 and not self._terminated and not self._isClearing then
        self:TryGunFlashCall("蓝色检测入口" .. stage, self.LaunchGunFlashBlueDetectMissile, self, stage)
    end
end

---@return boolean 是否已核实本轮纯表现起手并加入一次保护预算
function XBuffScript7100523:ConfirmGunFlashExecutionPresentation()
    local skill = self._skills[2]
    if self._state ~= 7 or not self._executionPresentationRequested or not skill then
        return false
    end
    local confirmed, actionCastId = skill:ConfirmGunFlashExecutionPresentation(self._skillCastIds[2])
    if not confirmed then
        return false
    end
    if self._executionPresentationStarted then
        return actionCastId == self._executionPresentationActionCastId
    end
    self._executionPresentationStarted = true
    self._executionPresentationActionCastId = actionCastId
    self._executionPresentationBudgetSeconds = self.ExecutionPresentationExtraSeconds
    if self._roundDeadline > 0 then
        self._roundDeadline = self._roundDeadline + self._executionPresentationBudgetSeconds
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 精准枪处决纯表现确认起手，本轮增加保护，角色", self._uuid, "轮", self._round,
            "技能", self.SecondSkill, "技能批次", self._skillCastIds[2], "动作", self.ExecutionPresentationAction,
            "动作批次", actionCastId, "目标", self._targetIds[2], "额外秒数", self._executionPresentationBudgetSeconds,
            "截止时刻", self._roundDeadline, "Buff", self.MainBuff)
    end
    return true
end

function XBuffScript7100523:StartGunFlashExecutionPresentation()
    if self._state ~= 4 or not self._secondBodyEnded or self._executionPresentationRequested then
        return
    end
    -- 先改阶段再提交；替换B/C/D的同步退出通知不能把本轮误判为中断。
    self._state = 7
    self._executionPresentationRequested = true
    self._isTransitioning = true
    local round = self._round
    local castId = self._skillCastIds[2]
    self:TryGunFlashCall("ReleaseGunFlashPerformance", self.ReleaseGunFlashPerformance, self, "二枪主体结束，接精准枪处决纯表现")
    self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, "新增演出前恢复本人动作速率")
    self._poseHoldActionPending = false
    self:TryGunFlashCall("ReleaseGunFlashPose", self.ReleaseGunFlashPose, self, "新增演出前解除本人定格")
    local skill = self._skills[2]
    local switched = false
    if skill then
        local ok, accepted = self:TryGunFlashCall("精准枪处决表现提交", skill.CastGunFlashExecutionPresentation,
            skill, castId, self._targetIds[2])
        switched = ok and accepted or false
    end
    if self._round ~= round or self._skillCastIds[2] ~= castId then
        return
    end
    self._isTransitioning = false
    if self._state ~= 7 then
        return
    end
    local confirmedOk, confirmed = self:TryGunFlashCall("确认精准枪处决表现", self.ConfirmGunFlashExecutionPresentation, self)
    if not switched or not confirmedOk or not confirmed then
        self:FinishGunFlashExecutionPresentation("纯表现未真实起手，跳过演出接原97")
    end
end

---@param reason string 演出正常结束、失败或中断的原因
function XBuffScript7100523:FinishGunFlashExecutionPresentation(reason)
    if self._state ~= 7 or self._executionPresentationEnded then
        return
    end
    self._executionPresentationEnded = true
    if IsDebug then
        XLog.Debug("[枪一闪523] 精准枪处决纯表现结束或跳过，接原97，角色", self._uuid, "轮", self._round,
            "技能", self.SecondSkill, "技能批次", self._skillCastIds[2], "动作", self.ExecutionPresentationAction,
            "动作批次", self._executionPresentationActionCastId, "目标", self._targetIds[2],
            "真实起手", self._executionPresentationStarted, "原因", reason, "Buff", self.MainBuff)
    end
    self:StartGunFlashRecoil()
end

function XBuffScript7100523:StartGunFlashRecoil()
    if not self._secondBodyEnded or self._state ~= 7 or not self._executionPresentationEnded then
        return
    end
    self:TryGunFlashCall("ReleaseGunFlashPerformance", self.ReleaseGunFlashPerformance, self, "二枪主体结束接97")
    -- 纯表现结束或跳过后接原97；伤害与展示结果独立推进，不作为后摇门禁。
    self._state = 5
    self._isTransitioning = true
    self._poseHoldActionPending = false
    self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, "第二枪完整播放后接97")
    self:TryGunFlashCall("ReleaseGunFlashPose", self.ReleaseGunFlashPose, self, "第二枪完整播放且弹着完成，准备播放97后坐力")
    local skill = self._skills[2]
    local switched = false
    if skill then
        -- 使用二枪实际目标的当前位置。实体失效时，用二枪发弹时登记的终点维持后坐力方向。
        local lastShotPosition = self._shotTargetPositions[2]
        local targetX, targetY, targetZ = lastShotPosition.x, lastShotPosition.y, lastShotPosition.z
        local targetId = self._targetIds[2]
        local targetOk, target = self:TryGunFlashCall("97目标查询", self.GetGunFlashEnemy, self, targetId, false)
        if targetOk and target and target == self._targetActors[2] then
            local ok, x, y, z = self:TryGunFlashCall("97目标位置", self._proxy.GetNpcPositionOptimise, self._proxy, targetId)
            if ok then targetX, targetY, targetZ = x, y, z end
        end
        local ok, accepted = self:TryGunFlashCall("97动作提交", skill.CastGunFlashRecoil,
            skill, self._skillCastIds[2], targetX, targetY, targetZ)
        switched = ok and accepted or false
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
        XLog.Debug("[枪一闪523] 第二枪完整播放后必接97，角色", self._uuid, "轮", self._round, "动作", self.RecoilAction,
            "批次", self._recoilActionCastId, "目标", self._targetIds[2], "有效命中", self._shotHit[2])
    end
end

---@param reason string
function XBuffScript7100523:FinishGunFlashRecoil(reason)
    -- 已发射子弹与已经发生的受击结算继续有效。后摇提前结束时，二段补齐已开火枪的伤害请求，不等待展示或真实结果。
    self._state = 5
    self._recoilEnded = true
    self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, reason)
    self._poseHoldActionPending = false
    self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, reason)
    self:TryGunFlashCall("ReleaseGunFlashPose", self.ReleaseGunFlashPose, self, reason)
    if self._skills[2] then
        self:TryGunFlashCall("释放技能占用", self._skills[2].ReleaseGunFlashCast, self._skills[2], self._skillCastIds[2])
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
    -- 原生枪斩杀释放补伤害的Magic为0；先核对本次动作、批次和目标，生命归零后仍等待真实死亡。
    if self._state == 0 and not self._sourceDead and not self._sourceReleaseDeathReady
        and self._sourceAction == self.GunSnipeAction and args.MagicId == 0 and args.RealDamage > 0
        and args.SkillActionId == self._sourceAction and args.SkillActionCastId == self._sourceCastId
        and args.TargetId == self._sourceTarget and self._sourceActor == self._proxy.Level:GetActor(args.TargetId)
        and self:Now() <= self._sourceExpiresAt and self:IsGunSnipeSourceCurrent()
        and self._proxy:GetNpcAttribValueOptimise(args.TargetId, 0) <= 0 then
        self._sourceReleaseDeathReady = true
        if IsDebug then
            XLog.Debug("[枪一闪523] 枪斩杀释放收尾致死结算已登记，等待真实死亡，角色", self._uuid,
                "动作", self._sourceAction, "动作批次", self._sourceCastId, "目标", self._sourceTarget,
                "伤害Magic", args.MagicId, "释放伤害", args.RealDamage, "资格Buff", self.FirstQualificationBuff)
        end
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
        self._shotResultReceived[stage] = true
        lifeBefore, shieldBefore = self._shotLifeBefore[stage], self._shotShieldBefore[stage]
        if damage > 0 or args.RealDamage > 0 then
            self._shotHit[stage] = true
        end
    elseif args.MagicId == self.BlastDamage then
        self._blastResultReceived[stage] = true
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
        self._shotResultReceived[stage] = true
        self._shotHit[stage] = true
    elseif args.MagicId == self.BlastDamage then
        self._blastResultReceived[stage] = true
        self._blastHit[stage] = true
    end
end

---@param stage number
---@param reason string
function XBuffScript7100523:FinishGunFlashShotWithoutResult(stage, reason)
    self._shotDamageCompleted[stage] = true
    self._displayCompleted[stage] = true
    self._freezeDueAt[stage] = 0
    -- 原目标失效只结束实体伤害与控制；已提交的坐标爆点、震屏和蓝色检测弹沿既有流程回收。
    if IsDebug then
        XLog.Debug("[枪一闪523] 本枪结果结束，动作继续，角色", self._uuid, "轮", self._round, "阶段", stage,
            "目标", self._targetIds[stage], "有效伤害命中", self._shotHit[stage], "原因", reason)
    end
end

---@param stage number 本轮枪阶段
function XBuffScript7100523:LaunchGunFlashHitMissile(stage)
    local targetId = self._targetIds[stage]
    local missileId = self.ShotHitMissiles[stage]
    local ok, launched, missileUUID = self:TryGunFlashCall("两枪受击弹" .. stage, self._proxy.LaunchMissile,
        self._proxy, self._uuid, targetId, missileId, missileId, self._proxy:GetBuffLevel())
    if launched and missileUUID and missileUUID > 0 then
        self._missileIds[stage] = missileUUID
        if IsDebug then
            XLog.Debug("[枪一闪523] 伤害节点生成目标位置受击弹，角色", self._uuid, "轮", self._round,
                "阶段", stage, "目标", targetId, "伤害Magic", self.ShotDamage, "子弹", missileId, "实例", missileUUID)
        end
    else
        XLog.Error("[枪一闪523] 目标位置受击弹发射失败，保留伤害与表现，角色", self._uuid, "轮", self._round,
            "阶段", stage, "目标", targetId, "子弹", missileId, "伤害Magic", self.ShotDamage)
    end
end

---@param stage number
function XBuffScript7100523:ApplyGunFlashShotDamage(stage)
    if self._shotDamageCompleted[stage] or self._shotDamageRequested[stage] or not self._shotFired[stage]
        or self._terminated or self._isClearing or self._state < 2 then
        return
    end
    local targetId = self._targetIds[stage]
    local actor = self:GetGunFlashEnemy(targetId, false)
    if not actor or actor ~= self._targetActors[stage] then
        self:FinishGunFlashShotWithoutResult(stage, "开火时原目标失效，不请求实体伤害；保留坐标爆点和震屏")
        return
    end
    local round = self._round
    local position = self._shotTargetPositions[stage]
    local hitOk, x, y, z = self:TryGunFlashCall("当前命中位置" .. stage, self.GetGunFlashHitPosition, self, stage)
    if hitOk then position.x, position.y, position.z = x, y, z end
    self._shotTargetPositionValid[stage] = true
    self._shotLifeBefore[stage] = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
    self._shotShieldBefore[stage] = self._proxy:GetNpcProtector(targetId)
    self._shotDamageRequested[stage] = true
    -- 与正式伤害请求同一节点生成受击弹，不等回包、不追加飞行延迟。
    self:TryGunFlashCall("两枪受击入口" .. stage, self.LaunchGunFlashHitMissile, self, stage)
    if self._terminated or self._isClearing or self._state < 2 or self._round ~= round then
        return
    end
    self._protectorChange, self._protectorHurtChange = 0, 0
    self._applyingStage, self._applyingMagic = stage, self.ShotDamage
    local requested = self:ApplyGunFlashMagic(self._uuid, targetId, self.ShotDamage, self._proxy:GetBuffLevel())
    self._applyingStage, self._applyingMagic = 0, 0
    -- 回调可同步结束本轮；开火表现已独立提交，不把伤害请求冒充真实命中。
    if self._terminated or self._isClearing or self._state < 2 or self._round ~= round
        or self._targetIds[stage] ~= targetId or self._targetActors[stage] ~= actor then
        return
    end
    self._shotRequestFailed[stage] = not requested
    self._shotDamageCompleted[stage] = true
    if IsDebug then
        XLog.Debug("[枪一闪523] 开火即时请求伤害，爆点和震屏已独立提交，角色", self._uuid, "轮", round, "阶段", stage,
            "目标", targetId, "Magic", self.ShotDamage, "结果已返回", self._shotResultReceived[stage], "真实命中", self._shotHit[stage])
    end
end

---@param stage number
function XBuffScript7100523:PlayGunFlashFireExplosion(stage)
    if self._hitPresentationStarted[stage] or self._terminated or self._isClearing or self._state < 2 then
        return
    end
    local targetId = self._targetIds[stage]
    local actorOk, actor = self:TryGunFlashCall("爆点目标查询" .. stage, self.GetGunFlashEnemy, self, targetId, false)
    if not actorOk then actor = false end
    local targetValid = not not actor and actor == self._targetActors[stage]
    local position = self._shotTargetPositions[stage]
    if targetValid then
        local hitOk, x, y, z = self:TryGunFlashCall("当前命中位置" .. stage, self.GetGunFlashHitPosition, self, stage)
        if hitOk then position.x, position.y, position.z = x, y, z end
        self._shotTargetPositionValid[stage] = true
    end
    -- 先登记去重和定身时刻；正常切动作不清理这些实例内记录。
    self._hitPresentationStarted[stage] = true
    self._displayCompleted[stage] = not targetValid
    self._freezeDueAt[stage] = targetValid and self:Now() + self.ShotTargetPauseSeconds + self.HitDisplaySeconds or 0
    local round = self._round
    if targetValid then
        if stage == 2 and targetId == self._targetIds[1] and actor == self._targetActors[1] then
            -- 同目标二枪重新展示：首枪旧计时不能在二枪受击期间补定身。
            self._freezeDueAt[1] = 0
            self._displayCompleted[1] = true
            self:TryGunFlashCall("ReleaseGunFlashHitEffects", self.ReleaseGunFlashHitEffects, self, 1)
            if self._round ~= round or self._state < 2 or self._terminated or self._isClearing or self._finalized then
                return
            end
            local freezeUUID = self._freezeUUIDs[1]
            self._freezeUUIDs[1] = 0
            self._freezeApplied[1], self._freezeApplied[2] = false, false
            -- 仅撤本轮7100592；7100604禁止移动、禁法、锁血和锁韧实例继续保留。
            self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, freezeUUID)
            if self._round ~= round or self._state < 2 or self._terminated or self._isClearing or self._finalized then
                return
            end
            if IsDebug then
                XLog.Debug("[枪一闪523] 同目标二枪重开受击窗口，角色", self._uuid, "轮", round, "目标", targetId,
                    "技能", self.SecondSkill, "动作", self.SecondAction, "撤销定身实例", freezeUUID,
                    "禁移Buff", self.ControlMoveBuff, "保留禁移实例", self._controlMoveUUIDs[1], "禁移仍存在", self._proxy:CheckBuffByKind(targetId, self.ControlMoveBuff),
                    "二枪定身时刻", self._freezeDueAt[stage])
            end
        end
        -- 原生入口负责目标挂点及渲染初始化，先播放爆点再请求本枪伤害。
        self:RequestGunFlashHitEffects(stage)
    elseif self._shotTargetPositionValid[stage] then
        -- 目标已失效时沿用坐标兜底，不给替换后的实体施加爆点。
        self:TryGunFlashCall("坐标特效", self._proxy.CreateCommonEffectOptimise, self._proxy, self.ShotHitEffect, position.x, position.y, position.z, 0, 0, 0)
    else
        XLog.Error("[枪一闪523] 开火缺少记录命中坐标，保留震屏和动作，角色", self._uuid, "轮", round, "阶段", stage, "目标", targetId, "特效", self.ShotHitEffect)
    end
    if self._state < 2 or self._round ~= round or self._terminated or self._isClearing then
        return
    end
    -- 本人反馈只认本枪开火；实体目标失效或伤害结果未返回都不能屏蔽震屏。
    self:ApplyGunFlashMagic(self._uuid, self._uuid, self.ShotHitShakeMagic, 1)
    if stage == 1 then
        self:ApplyGunFlashMagic(self._uuid, self._uuid, self.ShotSelfPauseMagic, 1)
    else
        self:ApplyGunFlashMagic(self._uuid, self._uuid, self.SecondFireShakeMagic, 1)
    end
    if targetValid and self:GetGunFlashEnemy(targetId, false) == actor then
        self:ApplyGunFlashMagic(self._uuid, targetId, self.ShotTargetPauseMagic, 1)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 开火即时爆点和震屏已提交，角色", self._uuid, "轮", round, "阶段", stage,
            "目标", targetId, "动作批次", self._actionCastIds[stage], "爆炸Magic", targetValid and self.ShotHitEffectMagic or 0, "特效", self.ShotHitEffect, "坐标", position.x, position.y, position.z,
            "震屏Magic", self.ShotHitShakeMagic, "二枪震屏Magic", stage == 2 and self.SecondFireShakeMagic or 0,
            "目标仍有效", targetValid, "定身施加时刻", self._freezeDueAt[stage], "不等待伤害回包", true)
    end
end

---@param stage number
function XBuffScript7100523:RequestGunFlashHitEffects(stage)
    local targetId = self._targetIds[stage]
    if self._terminated or self._isClearing or self._finalized or self._state < 2 or self._shotEffectClosed[stage]
        or self:GetGunFlashEnemy(targetId, false) ~= self._targetActors[stage] or not self._targetActors[stage] then
        self._shotEffectRetryAt[stage] = 0
        return
    end
    self._shotEffectAttempts[stage] = self._shotEffectAttempts[stage] + 1
    local attempt = self._shotEffectAttempts[stage]
    self._shotEffectRetryAt[stage] = self:Now() + self.ShotEffectRetrySeconds
    local round = self._round
    for effectIndex = 1, #self.ShotHitEffectMagics do
        local magic = self.ShotHitEffectMagics[effectIndex]
        -- 补发只认本枪实际添加的实例，首枪残留或其他来源的同Kind不能代替本枪。
        if self._shotEffectUUIDs[stage][effectIndex] == 0 then
            self._shotEffectRequestStage, self._shotEffectRequestId = stage, magic
            self:ApplyGunFlashMagic(self._uuid, targetId, magic, 1)
            self._shotEffectRequestStage, self._shotEffectRequestId = 0, 0
            if self._terminated or self._isClearing or self._round ~= round or self._state < 2 or self._shotEffectClosed[stage] then
                return
            end
            if IsDebug then
                XLog.Debug("[枪一闪523] 请求原生命中特效，角色", self._uuid, "轮", round, "阶段", stage, "目标", targetId,
                    "Magic", magic, "请求轮数", attempt, "实际添加实例", self._shotEffectUUIDs[stage][effectIndex])
            end
        end
    end
end

---@param stage number
function XBuffScript7100523:ConfirmGunFlashHitEffects(stage)
    local targetId = self._targetIds[stage]
    if self._shotEffectClosed[stage] or not self._targetActors[stage] or self:GetGunFlashEnemy(targetId, false) ~= self._targetActors[stage] then
        self._shotEffectRetryAt[stage] = 0
        return
    end
    local complete = true
    for effectIndex = 1, #self.ShotHitEffectMagics do
        if self._shotEffectUUIDs[stage][effectIndex] == 0 then
            complete = false
        end
    end
    if complete then
        self._shotEffectRetryAt[stage] = 0
        if IsDebug then
            XLog.Debug("[枪一闪523] 三层命中特效确认结束，角色", self._uuid, "轮", self._round, "阶段", stage,
                "目标", targetId, "493实例", self._shotEffectUUIDs[stage][1], "495实例", self._shotEffectUUIDs[stage][2], "496实例", self._shotEffectUUIDs[stage][3])
        end
    elseif self._shotEffectAttempts[stage] < self.ShotEffectMaxAttempts then
        self:RequestGunFlashHitEffects(stage)
    else
        self._shotEffectRetryAt[stage] = 0
        XLog.Error("[枪一闪523] 三层命中特效补发结束仍有缺失，继续定住与97，角色", self._uuid, "轮", self._round,
            "阶段", stage, "目标", targetId, "请求轮数", self._shotEffectAttempts[stage], "493实例", self._shotEffectUUIDs[stage][1],
            "495实例", self._shotEffectUUIDs[stage][2], "496实例", self._shotEffectUUIDs[stage][3])
    end
end

---@param stage number
function XBuffScript7100523:ReleaseGunFlashHitEffects(stage)
    self._shotEffectClosed[stage] = true
    self._shotEffectRetryAt[stage] = 0
    local targetId = self._targetIds[stage]
    local targetMatches = self._targetActors[stage] and self._targetActors[stage] == self:GetGunFlashActor(targetId)
    for effectIndex = 1, #self.ShotHitEffectMagics do
        local buffUUID = self._shotEffectUUIDs[stage][effectIndex]
        self._shotEffectUUIDs[stage][effectIndex] = 0
        if buffUUID > 0 and targetMatches then
            self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, buffUUID)
        end
    end
end

function XBuffScript7100523:ProcessGunFlashHitTarget(stage, now)
    if self._shotEffectRetryAt[stage] > 0 and now >= self._shotEffectRetryAt[stage] then
        self:TryGunFlashCall("确认命中表现" .. stage, self.ConfirmGunFlashHitEffects, self, stage)
        if self._state < 2 or self._terminated or self._isClearing or self._finalized then
            return
        end
    end
    if self._hitPresentationStarted[stage] and not self._displayCompleted[stage] and self._freezeDueAt[stage] > 0
        and now >= self._freezeDueAt[stage] then
        local targetId = self._targetIds[stage]
        local target = self:GetGunFlashEnemy(targetId, false)
        if target and target == self._targetActors[stage] then
            local freezeOk, freezeReady = self:TryGunFlashCall("目标定身" .. stage, self.AcquireGunFlashFreeze, self, stage)
            if not freezeOk or not freezeReady then
                XLog.Error("[枪一闪523] 受击展示结束但7100592施加失败，跳过本枪定身并继续97，角色", self._uuid,
                    "轮", self._round, "阶段", stage, "目标", targetId)
            end
        elseif IsDebug then
            XLog.Debug("[枪一闪523] 命中表现结束时目标已死亡或失效，跳过7100592，角色", self._uuid, "轮", self._round,
                "阶段", stage, "目标", targetId)
        end
        self._displayCompleted[stage] = true
        self._freezeDueAt[stage] = 0
        if IsDebug then
            XLog.Debug("[枪一闪523] 受击展示完成，角色", self._uuid, "轮", self._round, "阶段", stage,
                "目标", targetId, "定身实例", self._freezeUUIDs[stage])
        end
    end
end

function XBuffScript7100523:ProcessGunFlashHitPresentation()
    if self._state < 2 or self._finalized then return end
    local now = self:Now()
    local round = self._round
    for stage = 1, 2 do
        local ok = self:TryGunFlashCall("本枪展示" .. stage, self.ProcessGunFlashHitTarget, self, stage, now)
        if not ok then
            self._shotEffectRetryAt[stage] = 0
            self._freezeDueAt[stage] = 0
            self._displayCompleted[stage] = true
        end
        if self._round ~= round or self._state < 2 or self._isClearing or self._finalized then return end
    end
end

function XBuffScript7100523:HandleGunFlashDeath(args)
    if args.NpcId == self._uuid then
        self:ResetGunFlash("指挥官死亡")
        return
    end
    if self._cameraPhase > 0 and args.NpcId == self._cameraTarget then
        self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "镜头目标死亡")
    end
    if args.KillerUUID ~= self._uuid or not self:IsGunFlashEnabled() or not self:GetGunFlashEnemy(args.NpcId, true) then
        return
    end
    if self._state == 0 and not self._sourceDead and args.NpcId == self._sourceTarget
        and self._sourceActor == self._proxy.Level:GetActor(args.NpcId) and self:Now() <= self._sourceExpiresAt
        and (self._sourceAction == self.GunSnipeAction
            and (args.MagicId == self.GunSnipeDamage or args.MagicId == 0 and self._sourceReleaseDeathReady and self:IsGunSnipeSourceCurrent())
            or (self._sourceAction == 7000111 or self._sourceAction == 7000112) and args.MagicId == self.AdsorbExecutionDamage) then
        local position = self._proxy:GetNpcPosition(args.NpcId)
        self._sourceDeathPosition.x, self._sourceDeathPosition.y, self._sourceDeathPosition.z = position.x, position.y, position.z
        self._sourceDead = true
        self._sourceReleaseDeathReady = false
        if IsDebug then
            local deathPlayerPosition = self._sourceDeathPlayerPosition
            deathPlayerPosition.x, deathPlayerPosition.y, deathPlayerPosition.z = self._proxy:GetNpcPositionOptimise(self._uuid)
            XLog.Debug("[枪一闪523] 本人来源枪狙杀真实死亡，角色=" .. self._uuid .. "，动作=" .. self._sourceAction .. "，批次=" .. self._sourceCastId .. "，目标=" .. args.NpcId .. "，死亡Magic=" .. args.MagicId .. "，后摇已到=" .. tostring(self._sourceReady))
        end
        self:TryOpenGunFlashFirstWindow()
    end
    for stage = 1, 2 do
        if args.NpcId == self._targetIds[stage] and self._targetActors[stage] == self._proxy.Level:GetActor(args.NpcId)
            and self._deathRequested[stage] and not self._deathConfirmed[stage]
            and (args.MagicId == self.QuickSnipeDeathMagic or args.MagicId == self._lethalMagic[stage]) then
            self._deathConfirmed[stage] = true
            if args.MagicId == self.QuickSnipeDeathMagic then
                self:PublishGunFlashExecution(stage)
            end
            return
        end
    end
end

function XBuffScript7100523:ProcessGunFlashBlastTarget(stage)
    local targetId = self._targetIds[stage]
    local shotWasFired = self._shotFired[stage]
        or stage == 1 and targetId == self._targetIds[2] and self._shotFired[2]
    if not (stage == 1 or targetId ~= self._targetIds[1]) or not shotWasFired then return end
    local round = self._round
    self:TryGunFlashCall("最终爆点" .. stage, self.PlayGunFlashBlastEffect, self, stage)
    if self._state ~= 5 or self._round ~= round or self._isClearing then return end
    local actor = self:GetGunFlashEnemy(targetId, false)
    local shotRequested = self._shotDamageRequested[stage]
        or stage == 1 and targetId == self._targetIds[2] and self._shotDamageRequested[2]
    if actor and actor == self._targetActors[stage] and shotRequested and not self._blastRequested[stage] then
        self._blastRequested[stage] = true
        self._blastLifeBefore[stage] = self._proxy:GetNpcAttribValue(targetId, ENpcAttrib.Life)
        self._blastShieldBefore[stage] = self._proxy:GetNpcProtector(targetId)
        self._protectorChange, self._protectorHurtChange = 0, 0
        self._applyingStage, self._applyingMagic = stage, self.BlastDamage
        local requested = self:ApplyGunFlashMagic(self._uuid, targetId, self.BlastDamage, self._proxy:GetBuffLevel())
        self._applyingStage, self._applyingMagic = 0, 0
        if self._state ~= 5 or self._round ~= round then return end
        self._blastRequestFailed[stage] = not requested
        if IsDebug then
            XLog.Debug("[枪一闪523] 97二段伤害请求结束，角色", self._uuid, "轮", round, "阶段", stage,
                "目标", targetId, "Magic", self.BlastDamage, "请求未抛异常", requested, "真实命中", self._blastHit[stage])
        end
    end
end

function XBuffScript7100523:ResolveGunFlashDeathTarget(stage)
    local targetId = self._targetIds[stage]
    local actor = self:GetGunFlashEnemy(targetId, false)
    local pending = self._deathRequested[stage] and not self._deathConfirmed[stage] and not self._deathRequestFailed[stage]
    if actor and actor == self._targetActors[stage] then
        local resultPending = self._shotDamageRequested[stage] and not self._shotResultReceived[stage] and not self._shotRequestFailed[stage]
            or self._blastRequested[stage] and not self._blastResultReceived[stage] and not self._blastRequestFailed[stage]
        if stage == 1 and targetId == self._targetIds[2] then
            resultPending = resultPending or self._shotDamageRequested[2] and not self._shotResultReceived[2] and not self._shotRequestFailed[2]
        end
        if resultPending then return false end
        if stage == 1 or targetId ~= self._targetIds[1] then
            local broken = self._blastHit[stage] and self._proxy:GetNpcInBrokenState(targetId)
            if not self._deathRequested[stage] and (broken or self._lethalMagic[stage] > 0)
                and not self._proxy:CheckNpcFlag(targetId, ENpcFlag.LockLife) then
                self._deathRequested[stage] = true
                local magic = broken and self.QuickSnipeDeathMagic or self._lethalMagic[stage]
                local round = self._round
                local ok = self:TryGunFlashCall("真实死亡请求" .. stage, self._proxy.NpcDie, self._proxy, targetId, magic, self._uuid)
                if self._round ~= round or self._state ~= 5 then return true end
                self._deathRequestFailed[stage] = not ok
                return not ok
            end
        end
    end
    return not pending
end

function XBuffScript7100523:ProcessGunFlashBlasts()
    if self._processingBlasts or self._state ~= 5 then return end
    self:TryGunFlashCall("最终结算收尾", self.ProcessGunFlashBlastsInternal, self)
    -- 所有返回路径包括异常都释放重入标志；具体目标在内部各自保护。
    self._processingBlasts = false
    self._applyingStage, self._applyingMagic = 0, 0
end

function XBuffScript7100523:ProcessGunFlashBlastsInternal()
    if self._state ~= 5 or self._processingBlasts or self._applyingStage > 0 or self._terminated or self._isClearing
        or not (self._recoilBlastReady or self._recoilEnded) then
        return
    end
    self._processingBlasts = true
    local round = self._round
    if not self._finalized then
        -- 快按越过飞行/展示时，仅补齐已开火的枪，不凭97节点虚构未开火伤害。
        for stage = 1, 2 do
            if self._shotFired[stage] and not self._shotDamageCompleted[stage] then
                local ok = self:TryGunFlashCall("补结算本枪伤害" .. stage, self.ApplyGunFlashShotDamage, self, stage)
                self._applyingStage, self._applyingMagic = 0, 0
                if not ok then
                    self._shotRequestFailed[stage] = true
                    self._shotDamageCompleted[stage] = true
                end
                if self._state ~= 5 or self._round ~= round then
                    self._processingBlasts = false
                    return
                end
            end
        end
        -- 先清两枪待定身时刻和共享定身，防止爆炸之后又补7100592。
        for stage = 1, 2 do
            self:TryGunFlashCall("ReleaseGunFlashHitEffects", self.ReleaseGunFlashHitEffects, self, stage)
            if self._state ~= 5 or self._round ~= round then
                self._processingBlasts = false
                return
            end
            local targetId = self._targetIds[stage]
            local freezeUUID = self._freezeUUIDs[stage]
            self._freezeDueAt[stage] = 0
            self._displayCompleted[stage] = true
            self._freezeUUIDs[stage] = 0
            self._freezeApplied[stage] = false
            if freezeUUID > 0 and self._targetActors[stage] == self:GetGunFlashActor(targetId) then
                if stage == 1 and targetId == self._targetIds[2] and freezeUUID == self._freezeUUIDs[2] then
                    self._freezeUUIDs[2] = 0
                end
                self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, freezeUUID)
                if self._state ~= 5 or self._round ~= round then
                    self._processingBlasts = false
                    return
                end
            end
        end
        for stage = 1, 2 do
            local ok = self:TryGunFlashCall("最终目标结算" .. stage, self.ProcessGunFlashBlastTarget, self, stage)
            self._applyingStage, self._applyingMagic = 0, 0
            if not ok and self._blastRequested[stage] then self._blastRequestFailed[stage] = true end
            if self._state ~= 5 or self._round ~= round then
                self._processingBlasts = false
                return
            end
        end
        self._finalized = true
        for stage = 1, 2 do
            self:TryGunFlashCall("ReleaseGunFlashBlueDetectMissile", self.ReleaseGunFlashBlueDetectMissile, self, stage, "97爆炸")
            if self._state ~= 5 or self._round ~= round then
                self._processingBlasts = false
                return
            end
            local missileUUID = self._missileIds[stage]
            if missileUUID > 0 and not self._shotFinished[stage] then
                self._shotFinished[stage] = true
                self:TryGunFlashCall("销毁受击弹", self._proxy.DestroyMissileByUUID, self._proxy, missileUUID)
                if self._state ~= 5 or self._round ~= round then
                    self._processingBlasts = false
                    return
                end
            end
            local targetId = self._targetIds[stage]
            local lockUUID = self._lockUUIDs[stage]
            self._lockUUIDs[stage] = 0
            self._lockStartedAt[stage] = 0
            if lockUUID > 0 and self._targetActors[stage] == self:GetGunFlashActor(targetId) then
                self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, lockUUID)
            end
            if self._state ~= 5 or self._round ~= round then
                self._processingBlasts = false
                return
            end
        end
        if IsDebug then
            XLog.Debug("[枪一闪523] 两枪及爆点请求完成，解除本人锁血并保留真实结果记录，角色", self._uuid,
                "轮", round, "目标1", self._targetIds[1], "目标2", self._targetIds[2])
        end
    end
    local allResolved = true
    for stage = 1, 2 do
        local ok, resolved = self:TryGunFlashCall("目标死亡归属" .. stage, self.ResolveGunFlashDeathTarget, self, stage)
        if self._state ~= 5 or self._round ~= round then
            self._processingBlasts = false
            return
        end
        if ok and not resolved then allResolved = false end
    end
    self._processingBlasts = false
    if self._recoilEnded then
        if allResolved then
            self:ResetGunFlash("97后摇与本轮真实结果结清")
        elseif not self._resultWaitStarted then
            self._resultWaitStarted = true
            -- 等待保留真实结果和锁韧实例，不延长动作与禁移禁法；超时沿用本轮安全清理。
            for stage = 1, 2 do
                local targetId = self._targetIds[stage]
                local moveUUID, skillUUID = self._controlMoveUUIDs[stage], self._controlSkillUUIDs[stage]
                self._controlMoveUUIDs[stage] = 0
                self._controlSkillUUIDs[stage] = 0
                if self._targetActors[stage] == self:GetGunFlashActor(targetId) then
                    if stage == 1 and targetId == self._targetIds[2] then
                        if moveUUID == self._controlMoveUUIDs[2] then self._controlMoveUUIDs[2] = 0 end
                        if skillUUID == self._controlSkillUUIDs[2] then self._controlSkillUUIDs[2] = 0 end
                    end
                    self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, moveUUID)
                    if self._state ~= 5 or self._round ~= round then return end
                    self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, skillUUID)
                    if self._state ~= 5 or self._round ~= round then return end
                end
            end
            if IsDebug then
                XLog.Debug("[枪一闪523] 97动作结束，保留待结果记录至既有超时，角色", self._uuid, "轮", round,
                    "目标1", self._targetIds[1], "目标2", self._targetIds[2], "截止时刻", self._roundDeadline)
            end
        end
    end
end

---@param stage number
function XBuffScript7100523:PlayGunFlashBlastEffect(stage)
    if self._blastEffectPlayed[stage] then
        return
    end
    local targetId = self._targetIds[stage]
    local actorOk, actor = self:TryGunFlashCall("爆点目标查询" .. stage, self.GetGunFlashEnemy, self, targetId, false)
    if not actorOk then actor = false end
    local positionStage = stage
    if stage == 1 and targetId == self._targetIds[2] and self._shotTargetPositionValid[2] then
        positionStage = 2
    end
    local position = self._shotTargetPositions[positionStage]
    if actor and actor == self._targetActors[stage] then
        local hitOk, x, y, z = self:TryGunFlashCall("当前命中位置" .. stage, self.GetGunFlashHitPosition, self, stage)
        if hitOk then position.x, position.y, position.z = x, y, z end
        self._shotTargetPositionValid[positionStage] = true
    elseif not self._shotTargetPositionValid[positionStage] then
        return
    end
    self._blastEffectPlayed[stage] = true
    local targetValid = not not actor and actor == self._targetActors[stage]
    if targetValid then
        -- 共享定身已由统一爆炸入口回收，受击由子弹碰撞链执行，不承担额外伤害。
        local round = self._round
        local ok, launched, missileUUID = self:TryGunFlashCall("最终受击弹" .. stage, self._proxy.LaunchMissile,
            self._proxy, self._uuid, targetId, self.BlastHitLaunch, self.BlastHitMissile, self._proxy:GetBuffLevel())
        if launched and missileUUID and missileUUID > 0 then
            if IsDebug then
                XLog.Debug("[枪一闪523] 最终爆炸小范围受击弹已生成，角色", self._uuid, "轮", round,
                    "阶段", stage, "目标", targetId, "动作", self.RecoilAction,
                    "发射器", self.BlastHitLaunch, "子弹", self.BlastHitMissile, "实例", missileUUID)
            end
        else
            XLog.Error("[枪一闪523] 最终爆炸受击弹发射失败，保留原爆点及伤害，角色", self._uuid,
                "轮", round, "阶段", stage, "目标", targetId, "动作", self.RecoilAction,
                "发射器", self.BlastHitLaunch, "子弹", self.BlastHitMissile)
        end
        if self._terminated or self._isClearing or self._round ~= round or self._state ~= 5 then
            return
        end
        -- 97先向本轮目标施加原生爆点，再结算二段伤害和死亡。
        self:ApplyGunFlashMagic(self._uuid, targetId, self.ShotHitEffectMagic, 1)
    else
        self:TryGunFlashCall("坐标特效", self._proxy.CreateCommonEffectOptimise, self._proxy, self.BlastFallbackEffect, position.x, position.y, position.z, 0, 0, 0)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 97到点爆炸已提交，角色", self._uuid, "轮", self._round,
            "阶段", stage, "目标", targetId, "爆炸Magic", targetValid and self.ShotHitEffectMagic or 0, "特效", self.BlastFallbackEffect,
            "坐标", position.x, position.y, position.z, "目标仍有效", targetValid)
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
    -- 快速狙杀保留Npc和Buff结果监听，不进入公共Skill分发的缺组件分支。
    self._proxy:DispatchLuaEvent(ELuaEventTarget.Npc | ELuaEventTarget.Buff, self.SuccessEvent, payload)
    if IsDebug then
        XLog.Debug("[枪一闪523] 快速狙杀成功通知，角色=" .. self._uuid .. "，目标=" .. targetId .. "，事件=" .. self.SuccessEvent)
    end
end

---@param reason string
function XBuffScript7100523:StartSecondCameraSlow(reason)
    -- 世界时缓同来源共享，沿用既有单人限制；不抢占尚未结束的616，也不重挂本专用时缓。
    if self._secondCameraSlowActive or self._proxy:GetPlayerCount() ~= 1
        or self._proxy:CheckBuffByKind(self._uuid, self.GunSnipeSlowBuff)
        or self._proxy:CheckBuffByKind(self._uuid, self.SecondCameraSlowBuff)
    then
        if IsDebug then
            XLog.Debug("[枪一闪523] 跳过二枪拉近世界时缓，角色", self._uuid, "轮", self._round,
                "动作", self.SecondAction, "目标", self._targetIds[2], "Buff", self.SecondCameraSlowBuff, "原因", reason)
        end
        return
    end
    self._secondCameraSlowActive = true
    self:ApplyGunFlashMagic(self._uuid, self._uuid, self.SecondCameraSlowBuff, 1)
    if not self._proxy:CheckBuffByKind(self._uuid, self.SecondCameraSlowBuff) then
        self._secondCameraSlowActive = false
        XLog.Error("[枪一闪523] 二枪拉近世界时缓施加失败，继续原发弹与动作流程，角色", self._uuid, "轮", self._round,
            "动作", self.SecondAction, "动作批次", self._actionCastIds[2], "目标", self._targetIds[2], "Buff", self.SecondCameraSlowBuff)
    elseif IsDebug then
        XLog.Debug("[枪一闪523] 二枪拉近世界时缓开始，角色", self._uuid, "轮", self._round,
            "动作", self.SecondAction, "动作批次", self._actionCastIds[2], "目标", self._targetIds[2],
            "Buff", self.SecondCameraSlowBuff, "倍率", 0.3, "寿命战斗秒", 0.09, "原因", reason)
    end
end

---@param reason string
function XBuffScript7100523:ReleaseSecondCameraSlow(reason)
    if not self._secondCameraSlowActive then
        return
    end
    self._secondCameraSlowActive = false
    if self._proxy:CheckNpc(self._uuid) then
        -- 656仅由523的二枪拉近阶段施加；正式移除Buff会调用世界时缓的结束逻辑，不直接写回倍率。
        self._proxy:RemoveBuff(self._uuid, self.SecondCameraSlowBuff)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 二枪拉近世界时缓结束，角色", self._uuid, "轮", self._round,
            "动作", self.SecondAction, "动作批次", self._actionCastIds[2], "目标", self._targetIds[2],
            "Buff", self.SecondCameraSlowBuff, "原因", reason)
    end
end

function XBuffScript7100523:ApplyGunFlashCameraKinds(cameraKinds, reason)
    local applied = 0
    for i = 1, #cameraKinds do
        local kind = cameraKinds[i]
        self:ApplyGunFlashMagic(self._uuid, self._uuid, kind, 1)
        if self._proxy:CheckBuffByKind(self._uuid, kind) then
            applied = applied + 1
        else
            XLog.Error("[枪一闪523] 镜头效果施加失败，角色", self._uuid, "轮", self._round, "阶段", self._cameraPhase,
                "目标", self._cameraTarget, "Buff", kind, "原因", reason)
        end
    end
    return applied == #cameraKinds
end

function XBuffScript7100523:RemoveGunFlashCameraKinds(cameraKinds, reason)
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    local removed = false
    for i = 1, #cameraKinds do
        local kind = cameraKinds[i]
        local ok, hasBuff = self:TryGunFlashCall("检查镜头Buff" .. kind, self._proxy.CheckBuffByKind, self._proxy, self._uuid, kind)
        if ok and hasBuff then
            self:TryGunFlashCall("移除镜头Buff" .. kind, self._proxy.RemoveBuffByKindAndCount, self._proxy, self._uuid, kind, 0)
            removed = true
        end
    end
    if IsDebug and removed then
        XLog.Debug("[枪一闪523] 解除镜头效果，角色", self._uuid, "轮", self._round, "阶段", self._cameraPhase,
            "目标", self._cameraTarget, "Buff", table.concat(cameraKinds, ","), "原因", reason)
    end
end

---@param reason string
---@return boolean
function XBuffScript7100523:HoldGunFlashTeleportCamera(reason)
    if not self.EnableGunFlashCamera then
        return false
    end
    if self._state ~= 6 or not self._proxy:CheckNpc(self._uuid) then
        return false
    end
    -- 622限制为一份；已有其他来源时不接管。登记新增回调，用正式代理结束本轮效果。
    if self._proxy:CheckBuffByKind(self._uuid, self.TeleportCameraHoldBuff) then
        if IsDebug then
            XLog.Debug("[枪一闪523] 二枪闪前已有622，跳过机位锁继续原流程，角色", self._uuid, "轮", self._round,
                "动作", self.SecondAction, "目标", self._targetIds[2], "Buff", self.TeleportCameraHoldBuff, "原因", reason)
        end
        return false
    end
    self._teleportCameraHoldRequested = true
    self:ApplyGunFlashMagic(self._uuid, self._uuid, self.TeleportCameraHoldBuff, 1)
    self._teleportCameraHoldRequested = false
    local held = self._teleportCameraHoldUUID > 0
        and self._proxy:CheckBuffByKind(self._uuid, self.TeleportCameraHoldBuff)
    if IsDebug then
        XLog.Debug("[枪一闪523] 二枪闪前保留机位，角色", self._uuid, "轮", self._round,
            "动作", self.SecondAction, "目标", self._targetIds[2], "Buff", self.TeleportCameraHoldBuff,
            "实例", self._teleportCameraHoldUUID, "已生效", held, "原因", reason)
    end
    return held
end

---@param reason string
function XBuffScript7100523:ReleaseGunFlashTeleportCamera(reason)
    local buffUUID = self._teleportCameraHoldUUID
    self._teleportCameraHoldRequested = false
    self._teleportCameraHoldUUID = 0
    if buffUUID <= 0 then
        return
    end
    -- 自然到期或替换的移除回调会清登记；不直接修改相机全局状态，也不调用私有Buff组件。
    if self._proxy:CheckNpc(self._uuid) and self._proxy:CheckBuffByKind(self._uuid, self.TeleportCameraHoldBuff) then
        self._proxy:RemoveBuff(self._uuid, self.TeleportCameraHoldBuff)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 解除二枪闪前机位锁，角色", self._uuid, "轮", self._round,
            "动作", self.SecondAction, "目标", self._targetIds[2], "Buff", self.TeleportCameraHoldBuff,
            "实例", buffUUID, "解锁过渡配置秒", 0.18, "原因", reason)
    end
end

---@param stage number 当前枪阶段
function XBuffScript7100523:AcquireGunFlashBreakRecoveryLock(stage)
    -- 兼容热更新前的实例，只在首次接入本轮锁韧时补齐登记。
    if not self._breakRecoveryLockUUIDs then
        self.BreakRecoveryLockBuff = 7100667
        self._breakRecoveryLockUUIDs = {0, 0}
    end
    local targetId = self._targetIds[stage]
    if stage == 2 and targetId == self._targetIds[1] then
        self._breakRecoveryLockUUIDs[2] = self._breakRecoveryLockUUIDs[1]
        return
    end
    self:ApplyGunFlashMagic(self._uuid, targetId, self.BreakRecoveryLockBuff, 1)
    if IsDebug then
        XLog.Debug("[枪一闪523] 请求目标禁止韧性恢复，角色", self._uuid, "轮", self._round, "阶段", stage,
            "目标", targetId, "Buff", self.BreakRecoveryLockBuff, "实例", self._breakRecoveryLockUUIDs[stage])
    end
end

---@param reason string 本轮结束原因
function XBuffScript7100523:ReleaseGunFlashBreakRecoveryLocks(reason)
    -- 旧实例尚未持有锁韧Buff时，无需回收。
    if not self._breakRecoveryLockUUIDs then
        return
    end
    for stage = 1, 2 do
        local buffUUID = self._breakRecoveryLockUUIDs[stage]
        local targetId = self._targetIds[stage]
        self._breakRecoveryLockUUIDs[stage] = 0
        if stage == 1 and targetId == self._targetIds[2] and buffUUID == self._breakRecoveryLockUUIDs[2] then
            self._breakRecoveryLockUUIDs[2] = 0
        end
        if buffUUID > 0 and self._targetActors[stage] == self:GetGunFlashActor(targetId) then
            self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, buffUUID)
            if IsDebug then
                XLog.Debug("[枪一闪523] 解除本轮目标锁韧，角色", self._uuid, "轮", self._round, "阶段", stage,
                    "目标", targetId, "Buff", self.BreakRecoveryLockBuff, "实例", buffUUID, "原因", reason)
            end
        end
    end
end

---@param stage number 当前枪阶段
---@param targetId number 本枪已经选定的目标Npc编号
---@param stage number 当前枪阶段
---@param point string 本次离散观测节点
function XBuffScript7100523:TraceGunFlashLock(stage, point)
    if not IsDebug or not XMain.IsClient then
        return
    end
    local proxy = self._proxy
    local localPlayerId = proxy:GetLocalPlayerNpcId()
    local searchTargetId, lockedTargetId = proxy:GetLockTarget()
    local focusTargetId = proxy:GetNpcFocusTarget(self._uuid)
    XLog.Debug("[枪一闪523] 锁定与镜头节点观测，角色", self._uuid, "轮", self._round, "阶段", stage,
        "节点", point, "本地角色", localPlayerId, "本人是本地角色", localPlayerId == self._uuid,
        "动作", stage == 1 and self.FirstAction or self.SecondAction, "动作批次", self._actionCastIds[stage],
        "本枪目标", self._targetIds[stage], "锁定目标", lockedTargetId, "搜索部位", searchTargetId,
        "锁定类型", proxy:GetCurLockTargetType(), "相机聚焦目标", focusTargetId)
end

function XBuffScript7100523:GetGunFlashSearchTarget(targetUUID)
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
        if target.BelongingUUID == targetUUID and target.TargetType == CS.StatusSyncFight.EUnifiedTargetType.NpcPart and target.IsValid and target.UID ~= 0 then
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

function XBuffScript7100523:LockGunFlashTarget(stage, targetId, reason)
    local proxy = self._proxy
    if not self.EnableGunFlashHardLock or not XMain.IsClient then
        return
    end
    local searchTargetId = self:GetGunFlashSearchTarget(targetId)
    if not searchTargetId then
        XLog.Warning("[枪一闪523] 本枪目标没有有效搜索部位，跳过硬锁并继续动作，角色", self._uuid,
            "轮", self._round, "阶段", stage, "目标", targetId)
        return
    end
    -- 复用529的实际部位UID入口，不重新选择本枪目标。
    proxy:SetHardLock(self._uuid, searchTargetId)
    self:TryGunFlashCall("TraceGunFlashLock", self.TraceGunFlashLock, self, stage, reason or "起手设锁后")
    if IsDebug then
        local searchTargetId, lockedTarget = proxy:GetLockTarget()
        local lockType = proxy:GetCurLockTargetType()
        local skillId = stage == 1 and self.FirstSkill or self.SecondSkill
        local actionId = stage == 1 and self.FirstAction or self.SecondAction
        if lockedTarget == targetId and lockType == ELockTargetType.HardLock then
            XLog.Debug("[枪一闪523] 原生硬锁成功，原因", reason or "技能起手", "角色", self._uuid, "轮", self._round, "阶段", stage,
                "技能", skillId, "动作", actionId, "射击目标", targetId, "锁定部位", searchTargetId)
        else
            XLog.Warning("[枪一闪523] 原生硬锁即时读回未匹配，待起手及开火复核，原因", reason or "技能起手", "角色", self._uuid, "轮", self._round, "阶段", stage,
                "技能", skillId, "动作", actionId, "射击目标", targetId, "实际目标", lockedTarget, "锁定类型", lockType)
        end
    end
end

function XBuffScript7100523:SetGunFlashCameraTarget(targetId, resetCamera, reason)
    local proxy = self._proxy
    if not proxy:CheckNpc(self._uuid) or not proxy:CheckNpc(targetId) then
        return false
    end
    local currentTarget = proxy:GetNpcFocusTarget(self._uuid)
    self._cameraSettingTarget = true
    local success = true
    if resetCamera then
        local x, _, z = proxy:GetNpcPositionOptimise(self._uuid)
        local targetX, _, targetZ = proxy:GetNpcPositionOptimise(targetId)
        local _, yaw = proxy:GetNpcRotationOptimise(self._uuid)
        local yawOffset = 0
        if targetX ~= x or targetZ ~= z then
            yawOffset = (math.deg(math.atan(targetX - x, targetZ - z)) - yaw + 180) % 360 - 180
        end
        proxy:ResetCameraOptimise(false, yawOffset, true, 0)
    end
    if currentTarget ~= targetId then
        success = proxy:SetNpcFocusTarget(self._uuid, targetId)
    end
    self._cameraSettingTarget = false
    if not success then
        XLog.Error("[枪一闪523] 镜头目标设置失败，角色", self._uuid, "轮", self._round, "阶段", self._cameraPhase,
            "目标", targetId, "原目标", currentTarget, "原因", reason)
    end
    return success
end

function XBuffScript7100523:RefreshCameraTarget()
    if self._cameraPhase <= 0 or self._cameraSettingTarget then
        return
    end
    local targetId = self._cameraTarget
    if targetId <= 0 or not self._proxy:CheckNpc(targetId) then
        self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "镜头目标失效")
        return
    end
    local currentTarget = self._proxy:GetNpcFocusTarget(self._uuid)
    if currentTarget == targetId then
        return
    end
    if currentTarget > 0 and self._proxy:CheckNpc(currentTarget) and not self._proxy:IsNpcDead(currentTarget) then
        self._cameraOriginalTarget = currentTarget
    end
    if not self:SetGunFlashCameraTarget(targetId, false, "锁定变化后保持射击目标") then
        self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "锁定变化后镜头目标失效")
    elseif IsDebug then
        XLog.Debug("[枪一闪523] 镜头保持射击目标，角色", self._uuid, "轮", self._round, "阶段", self._cameraPhase,
            "射击目标", targetId, "外部新目标", currentTarget, "退出恢复目标", self._cameraOriginalTarget)
    end
end

---@param phase number 镜头阶段
---@param targetId number 当前枪的目标Npc编号
---@param reason string 切换原因
---@return boolean 镜头阶段是否成功进入，不决定发弹与动作接续
function XBuffScript7100523:EnterCameraPhase(phase, targetId, reason)
    if not self.EnableGunFlashCamera then
        return true
    end
    if not self._proxy:CheckNpc(self._uuid) then
        return false
    end
    if self._cameraPhase <= 0 then
        self._cameraOriginalTarget = self._proxy:GetNpcFocusTarget(self._uuid)
    end
    if phase == 3 then
        self._cameraPhase = phase
        self._cameraTarget = targetId
        self:RemoveGunFlashCameraKinds(self.GunFlashCameraAllBuffKinds, reason)
        if IsDebug then
            XLog.Debug("[枪一闪523] 进入二枪提交镜头阶段，角色", self._uuid, "轮", self._round,
                "二枪目标", targetId, "原因", reason)
        end
        return true
    end
    if targetId <= 0 or not self._proxy:CheckNpc(targetId) then
        self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "镜头阶段目标无效")
        return false
    end
    self._cameraPhase = phase
    self._cameraTarget = targetId
    local keepTeleportCamera = phase == 4 and self._teleportCameraHoldUUID > 0
    if (phase == 1 or phase == 4) and not self:SetGunFlashCameraTarget(targetId, not keepTeleportCamera, reason) then
        self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "镜头越肩目标设置失败")
        return false
    end
    if phase == 1 then
        self:RemoveGunFlashCameraKinds(self.GunFlashCameraAllBuffKinds, reason)
        self:ApplyGunFlashCameraKinds(self.FirstShotCameraBuffKinds, reason)
    elseif phase == 2 then
        self:RemoveGunFlashCameraKinds(self.SecondShotCameraBuffKinds, reason)
        self:RemoveGunFlashCameraKinds(self.SecondShotPushCameraBuffKinds, reason)
        self:ApplyGunFlashCameraKinds(self.FirstShotPullBackCameraBuffKinds, reason)
    elseif phase == 4 then
        -- 先设置新目标，再解锁触发已有0.18秒机位过渡；620与622互斥，必须在挂620前解除。
        self:TryGunFlashCall("ReleaseGunFlashTeleportCamera", self.ReleaseGunFlashTeleportCamera, self, "二枪真实起手，机位追向落点")
        self:RemoveGunFlashCameraKinds(self.GunFlashCameraAllBuffKinds, reason)
        if not self:ApplyGunFlashCameraKinds(self.SecondShotCameraBuffKinds, reason) then
            self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "二枪开火前特写效果施加失败")
            return false
        end
        if IsDebug then
            XLog.Debug("[枪一闪523] 二枪开火前特写进入，角色", self._uuid, "轮", self._round, "动作", self.SecondAction,
                "动作批次", self._actionCastIds[2], "目标", targetId, "位置Buff", self.SecondShotCameraBuffKinds[1], "FOVBuff", self.SecondShotCameraBuffKinds[2])
        end
    elseif phase == 5 then
        self:TryGunFlashCall("ReleaseSecondCameraSlow", self.ReleaseSecondCameraSlow, self, "97确认起手，回收剩余拉近时缓")
        self:RemoveGunFlashCameraKinds(self.FirstShotCameraBuffKinds, reason)
        self:RemoveGunFlashCameraKinds(self.FirstShotPullBackCameraBuffKinds, reason)
        -- 97确认起手先回收二枪特写，避免620的互斥配置阻止646/647回弹生效。
        self:RemoveGunFlashCameraKinds(self.SecondShotCameraBuffKinds, reason)
        if not self:ApplyGunFlashCameraKinds(self.SecondShotPushCameraBuffKinds, reason) then
            self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "97起手回弹效果施加失败")
            return false
        end
    end
    if IsDebug then
        local skillId = phase <= 2 and self.FirstSkill or self.SecondSkill
        local actionId = phase <= 2 and self.FirstAction or self.SecondAction
        XLog.Debug("[枪一闪523] 进入镜头阶段，角色", self._uuid, "轮", self._round, "阶段", phase,
            "技能", skillId, "动作", actionId, "目标", targetId, "原目标", self._cameraOriginalTarget, "原因", reason)
    end
    return true
end

---@param reason string
function XBuffScript7100523:RestoreGunFlashCameraTarget(targetId, originalTarget)
    local restoredTarget = 0
    if self._proxy:CheckNpc(self._uuid) then
        local currentTarget = self._proxy:GetNpcFocusTarget(self._uuid)
        restoredTarget = currentTarget
        if currentTarget == targetId or currentTarget == 0 then
            if originalTarget > 0 and self._proxy:CheckNpc(originalTarget) and not self._proxy:IsNpcDead(originalTarget)
                and (originalTarget == currentTarget or self._proxy:SetNpcFocusTarget(self._uuid, originalTarget))
            then
                restoredTarget = originalTarget
            else
                self._proxy:RemoveNpcFocusTarget(self._uuid)
                restoredTarget = 0
            end
        end
    end
    return restoredTarget
end

function XBuffScript7100523:ExitCamera(reason)
    -- 换位至起手之间镜头阶段可为0，仍须清掉本轮机位锁。
    self:TryGunFlashCall("ReleaseGunFlashTeleportCamera", self.ReleaseGunFlashTeleportCamera, self, reason)
    self:TryGunFlashCall("ReleaseSecondCameraSlow", self.ReleaseSecondCameraSlow, self, reason)
    if self._cameraPhase <= 0 then
        return
    end
    local phase = self._cameraPhase
    local targetId = self._cameraTarget
    local originalTarget = self._cameraOriginalTarget
    self._cameraPhase = 0
    self._cameraTarget = 0
    self._cameraSettingTarget = true
    if self.EnableGunFlashCamera then
        self:TryGunFlashCall("退出镜头Buff", self.RemoveGunFlashCameraKinds, self, self.GunFlashCameraAllBuffKinds, reason)
    end
    local restoreOk, restoredTarget = self:TryGunFlashCall("恢复镜头原目标", self.RestoreGunFlashCameraTarget,
        self, targetId, originalTarget)
    if not restoreOk then restoredTarget = 0 end
    self._cameraSettingTarget = false
    self._cameraOriginalTarget = 0
    if IsDebug then
        XLog.Debug("[枪一闪523] 退出镜头阶段，角色", self._uuid, "轮", self._round, "阶段", phase,
            "射击目标", targetId, "恢复目标", restoredTarget, "原因", reason)
    end
end

---@param npcIds number[] 本次换位时获取的战斗Npc编号
---@param x number 落点世界坐标
---@param y number 落点世界坐标
---@param z number 落点世界坐标
---@return number 落点2米范围内的活怪数量
---@return number 落点1米范围内的活怪数量
function XBuffScript7100523:CountGunFlashLandingEnemies(npcIds, x, y, z)
    local proxy = self._proxy
    local clearanceSq = self.TeleportEnemyClearance ^ 2
    local nearClearanceSq = self.TeleportEnemyNearClearance ^ 2
    local count, nearCount = 0, 0
    for i = 1, #npcIds do
        local npcId = npcIds[i]
        if self:GetGunFlashEnemy(npcId, false) then
            local npcX, npcY, npcZ = proxy:GetNpcPositionOptimise(npcId)
            local distanceSq = (npcX - x) ^ 2 + (npcY - y) ^ 2 + (npcZ - z) ^ 2
            if distanceSq < clearanceSq then
                count = count + 1
            end
            if distanceSq < nearClearanceSq then
                nearCount = nearCount + 1
            end
        end
    end
    return count, nearCount
end

---@param stage number 只在二枪且两枪目标不同时检查
---@param x number 已通过地形修正的落点世界X
---@param z number 已通过地形修正的落点世界Z
---@param targetX number 第二目标世界X
---@param targetZ number 第二目标世界Z
---@return boolean 首枪目标是否侵入两端内缩后的水平射击通道
function XBuffScript7100523:IsGunFlashShotLaneBlocked(stage, x, z, targetX, targetZ)
    local sqrt = math.sqrt
    local firstTargetId = self._targetIds[1]
    if stage ~= 2 or firstTargetId == self._targetIds[2] then
        return false
    end
    -- 沿用本轮既有目标身份核对，不增加私有碰撞组件访问。目标已死亡或离场就不再占位。
    local firstTarget = self:GetGunFlashEnemy(firstTargetId, false)
    if not firstTarget or firstTarget ~= self._targetActors[1] then
        return false
    end
    local dx, dz = targetX - x, targetZ - z
    local lengthSq = dx * dx + dz * dz
    local inset = self.TeleportChannelInset
    if lengthSq <= 4 * inset * inset then
        return false
    end
    local firstX, _, firstZ = self._proxy:GetNpcPositionOptimise(firstTargetId)
    local projection = ((firstX - x) * dx + (firstZ - z) * dz) / lengthSq
    local insetFraction = inset / sqrt(lengthSq)
    if projection <= insetFraction or projection >= 1 - insetFraction then
        return false
    end
    local offsetX, offsetZ = firstX - x - projection * dx, firstZ - z - projection * dz
    local channelRadius = self.TeleportChannelNpcRadius + self.TeleportChannelPadding
    -- 保守XZ占位检测：不会把它说成精确胶囊检测；以后取得公开尺寸或线段接口时替换本段。
    return offsetX * offsetX + offsetZ * offsetZ <= channelRadius * channelRadius
end

---@param stage number 1首枪起手，2接二枪前
function XBuffScript7100523:TeleportGunFlash(stage)
    if self.UseInPlaceFlash then
        if stage == 2 then
            self:HoldGunFlashTeleportCamera("原地二枪提交，保留既有机位过渡")
        end
        if IsDebug then
            local x, y, z = self._proxy:GetNpcPositionOptimise(self._uuid)
            XLog.Debug("[枪一闪523] 已跳过旧大侧闪，首枪保持起手位置，角色", self._uuid, "轮", self._round, "阶段", stage, "目标", self._targetIds[stage],
                "技能", stage == 1 and self.FirstSkill or self.SecondSkill, "动作", stage == 1 and self.FirstAction or self.SecondAction,
                "动作批次", self._actionCastIds[stage], "坐标", x, y, z, "平滑瞄准由动作帧事件处理")
        end
        return
    end
    -- 按官方指南保留函数内计算缓存，不增加文件作用域业务变量。
    local abs, atan, cos, deg = math.abs, math.atan, math.cos, math.deg
    local floor, rad, sin, sqrt = math.floor, math.rad, math.sin, math.sqrt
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
        local target = self:GetGunFlashEnemy(targetId, false)
        if target and target == self._targetActors[2] then
            targetX, targetY, targetZ = proxy:GetNpcPositionOptimise(targetId)
            local _, yaw = proxy:GetNpcRotationOptimise(targetId)
            centerYaw = yaw
        else
            local position = self._shotTargetPositions[2]
            targetX, targetY, targetZ = position.x, position.y - self.ShotTargetHeight, position.z
        end
        centerX, centerY, centerZ = targetX, targetY, targetZ
        previousX, previousZ = self._firstFireX, self._firstFireZ
    end
    local yaw = rad(centerYaw)
    local minMoveSq = self.MinSecondShotSeparation ^ 2
    local angleMin, angleMax = self.TeleportSideAngleMin, self.TeleportSideAngleMax
    local radiusMin, radiusMax = self.TeleportSideDistanceMin, self.TeleportSideDistanceMax
    local radiusMinSq, radiusMaxSq = radiusMin ^ 2, radiusMax ^ 2
    local fallbackMinSq, fallbackMaxSq = self.TeleportFallbackDistanceMin ^ 2, self.TeleportFallbackDistanceMax ^ 2
    local preferredDistance = self.TeleportPreferredDistance
    local npcIds = proxy:GetNpcList()
    local landing = self._landingPosition
    local bestFound, bestFallback = false, false
    local bestSide, bestCount, bestNearCount = 0, 0, 0
    local bestTier, bestRadiusError, bestAngleError, bestSeparationSq = math.huge, math.huge, math.huge, 0
    local attempted, accepted, navReject, groundReject, moveReject, rangeReject, laneReject = 0, 0, 0, 0, 0, 0, 0
    -- 只在两枪起手时做有限范围采样。分区内用战斗随机数取连续值，不创建table，不做逐帧轮询。
    for pass = 1, 2 do
        local isFallback = pass == 2
        local attempts = isFallback and self.TeleportFallbackAttempts or self.TeleportCandidateAttempts
        for index = 1, attempts do
            -- 两侧各覆盖三个角度分区、两个面积分区；兜底覆盖玩家周围六个角度分区。
            local pairIndex = floor((index - 1) / 2)
            local angleBand, radiusBand = pairIndex % 3, floor(pairIndex / 3) % 2
            local angleWidth = isFallback and 360 / attempts or (angleMax - angleMin) / 3
            local angleLower = isFallback and (index - 1) * angleWidth or angleMin + angleBand * angleWidth
            local radiusWidthSq = isFallback and fallbackMaxSq - fallbackMinSq or (radiusMaxSq - radiusMinSq) / 2
            local radiusLowerSq = isFallback and fallbackMinSq or radiusMinSq + radiusBand * radiusWidthSq
            local sampleAngle = proxy:RandomFloat(angleLower, angleLower + angleWidth)
            local radius = sqrt(proxy:RandomFloat(radiusLowerSq, radiusLowerSq + radiusWidthSq))
            local side = not isFallback and index % 2 == 1 and -1 or 1
            local direction = yaw + side * rad(sampleAngle)
            local x = (isFallback and originX or centerX) + sin(direction) * radius
            local y = isFallback and originY or centerY
            local z = (isFallback and originZ or centerZ) + cos(direction) * radius
            attempted = attempted + 1
            local ok, groundX, groundY, groundZ, reject = self:FixGunFlashLandingPosition(originX, originY, originZ, x, y, z)
            local separationSq = (groundX - previousX) ^ 2 + (groundZ - previousZ) ^ 2
            local moveSq = (groundX - originX) ^ 2 + (groundZ - originZ) ^ 2
            local targetDx, targetDz = groundX - centerX, groundZ - centerZ
            local distanceSq = targetDx ^ 2 + targetDz ^ 2
            local relativeYaw = deg(atan(targetDx, targetDz)) - centerYaw
            local signedAngle = (relativeYaw + 180) % 360 - 180
            local angle = abs(signedAngle)
            if ok and (moveSq < minMoveSq or separationSq < minMoveSq) then
                ok, reject = false, "位移不足"
            end
            if ok and (not isFallback and (distanceSq < radiusMinSq or distanceSq > radiusMaxSq or angle < angleMin or angle > angleMax)
                or isFallback and (moveSq < fallbackMinSq or moveSq > fallbackMaxSq)) then
                ok, reject = false, "修正后超出范围"
            end
            if ok and self:IsGunFlashShotLaneBlocked(stage, groundX, groundZ, targetX, targetZ) then
                ok, reject = false, "首枪目标遮挡二枪"
            end
            if ok then
                accepted = accepted + 1
                local count, nearCount = self:CountGunFlashLandingEnemies(npcIds, groundX, groundY, groundZ)
                local tier = count == 0 and 0 or nearCount == 0 and 1 or 2
                local radiusError, angleError = abs(sqrt(distanceSq) - preferredDistance), abs(angle - 90)
                local better = not bestFound or tier < bestTier
                    or tier == bestTier and (count < bestCount
                        or count == bestCount and (radiusError < bestRadiusError
                            or radiusError == bestRadiusError and (angleError < bestAngleError
                                or angleError == bestAngleError and separationSq > bestSeparationSq)))
                if better then
                    landing.x, landing.y, landing.z = groundX, groundY, groundZ
                    bestFound, bestFallback = true, isFallback
                    bestSide, bestCount, bestNearCount = signedAngle < 0 and -1 or 1, count, nearCount
                    bestTier, bestRadiusError, bestAngleError, bestSeparationSq = tier, radiusError, angleError, separationSq
                end
            elseif reject == "导航修正超范围" then
                navReject = navReject + 1
            elseif reject == "地面或角色容纳失败" or reject == "地面修正超容差" then
                groundReject = groundReject + 1
            elseif reject == "位移不足" then
                moveReject = moveReject + 1
            elseif reject == "修正后超出范围" then
                rangeReject = rangeReject + 1
            elseif reject == "首枪目标遮挡二枪" then
                laneReject = laneReject + 1
            end
        end
        -- 完整比较侧区合格点后才决定是否兜底，不因先找到8米点就提前退出。
        if bestFound then
            break
        end
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 范围选点汇总，角色", uuid, "轮", self._round, "阶段", stage, "技能", stage == 1 and self.FirstSkill or self.SecondSkill,
            "动作", stage == 1 and self.FirstAction or self.SecondAction, "目标", targetId, "首枪目标", firstTargetId, "侧区中心", centerX, centerY, centerZ,
            "尝试", attempted, "合格", accepted, "导航淘汰", navReject, "地面容纳淘汰", groundReject, "距离淘汰", moveReject, "范围淘汰", rangeReject,
            "首枪挡路淘汰", laneReject, "使用玩家周围兜底", bestFallback)
    end
    if not bestFound then
        proxy:LookAtPositionImmediatelyOptimise(uuid, targetX, targetY, targetZ)
        if IsDebug then
            XLog.Debug("[枪一闪523] 侧闪未换位，原地开枪，角色", uuid, "轮", self._round, "阶段", stage,
                "当前动作", stage == 1 and self.FirstAction or self.SecondAction, "当前动作批次", self._actionCastIds[stage], "目标", targetId, "原因", "范围及兜底候选全部未通过硬检查",
                "起点", originX, originY, originZ)
        end
        return
    end

    if stage == 1 and self._state ~= 2 then
        return
    end
    if stage == 2 then
        self:HoldGunFlashTeleportCamera("二枪安全落点已选定，即将闪现")
    end
    proxy:SetNpcPositionOptimise(uuid, landing.x, landing.y, landing.z, false)
    local actualX, actualY, actualZ = proxy:GetNpcPositionOptimise(uuid)
    proxy:LookAtPositionImmediatelyOptimise(uuid, targetX, targetY, targetZ)
    local actualMoveSq = (actualX - originX) ^ 2 + (actualZ - originZ) ^ 2
    local actualSeparationSq = (actualX - previousX) ^ 2 + (actualZ - previousZ) ^ 2
    local reached = actualMoveSq >= minMoveSq and actualSeparationSq >= minMoveSq
    if stage == 2 and not reached then
        self:TryGunFlashCall("ReleaseGunFlashTeleportCamera", self.ReleaseGunFlashTeleportCamera, self, "二枪实际换位未达标，沿用原镜头")
    end
    if reached then
        local effectYaw = deg(atan(targetX - actualX, targetZ - actualZ))
        proxy:CreateCommonEffectOptimise(self.TeleportDepartureEffect, originX, originY, originZ, 0, effectYaw, 0)
        proxy:CreateCommonEffectOptimise(self.TeleportArrivalEffect, actualX, actualY, actualZ, 0, effectYaw, 0)
    end
    if IsDebug then
        XLog.Debug("[枪一闪523] 侧闪实际世界坐标，角色", uuid, "轮", self._round, "阶段", stage,
            "当前动作", stage == 1 and self.FirstAction or self.SecondAction, "当前动作批次", self._actionCastIds[stage], "首枪目标", firstTargetId, "本枪目标", targetId,
            "侧", bestSide == -1 and "左" or "右", "附近怪物", bestCount, "近身怪物", bestNearCount, "玩家周围兜底", bestFallback, "起点", originX, originY, originZ,
            "计划落点", landing.x, landing.y, landing.z, "实际落点", actualX, actualY, actualZ,
            "实际移动米数", sqrt(actualMoveSq), "距参考点米数", sqrt(actualSeparationSq), "距离达标", reached)
    end
end

---@param originX number
---@param originY number
---@param originZ number
---@param candidateX number
---@param candidateY number
---@param candidateZ number
---@return boolean, number, number, number, string
function XBuffScript7100523:FixGunFlashLandingPosition(originX, originY, originZ, candidateX, candidateY, candidateZ)
    local abs = math.abs
    local proxy = self._proxy
    -- 调用顺序来源：Char_1061:GetFlowerNavMeshPos；局部搜索范围来源：Char_7013:SelectChaosApproachPoint。
    -- 判墙、墙内退让和导航查询全部由正式接口处理，Lua不再自行拼射线或球形判墙。
    -- 注意该正式接口只返回坐标，没有导航查询成功标志；不能把坐标返回当作实机安全证明。
    local navX, navY, navZ = proxy:FindReachableNavMeshNearPointOptimise(self._uuid,
        candidateX, candidateY, candidateZ, self.TeleportWallRayHeight, self.TeleportWallInset,
        self.TeleportNavMeshRangeXZ, self.TeleportNavMeshRangeY, self.TeleportNavMeshRangeXZ)
    local navOffsetSq = (navX - candidateX) ^ 2 + (navZ - candidateZ) ^ 2
    if navOffsetSq > self.TeleportNavMeshRangeXZ ^ 2 or abs(navY - candidateY) > self.TeleportNavMeshRangeY then
        return false, originX, originY, originZ, "导航修正超范围"
    end
    -- 复用Char_7010的正式角色地面/容纳修正；导航点并不代表完整角色碰撞体一定放得下。
    local ok, groundX, groundY, groundZ = proxy:FixGroundPosByNpcOptimise(originX, originY, originZ,
        navX, navY, navZ, self._uuid, self.TeleportGroundRayDistance, true)
    local groundOffsetSq = (groundX - navX) ^ 2 + (groundZ - navZ) ^ 2
    local groundHeightOffset = abs(groundY - navY)
    local valid = ok and groundOffsetSq <= self.TeleportGroundHorizontalTolerance ^ 2
        and groundHeightOffset <= self.TeleportGroundVerticalTolerance
    local reject = not ok and "地面或角色容纳失败" or not valid and "地面修正超容差" or ""
    return valid, groundX, groundY, groundZ, reject
end

---@param npcId number
---@param buffUUID number
-- 清理按NPC编号＋Buff实例编号登记；不同NPC的同号Buff各自重试、各自确认。
-- 待清理记录独立于两枪动作记录，只有实际移除事件或原实体已退出才销账。
function XBuffScript7100523:RegisterGunFlashCleanup(npcId, buffUUID, actor)
    if buffUUID <= 0 then return end
    local cleanupKey = npcId .. ":" .. buffUUID
    if self._cleanupNpcIds[cleanupKey] then
        -- 调用方仍持有原实体时可以补齐；不覆盖已经登记的原身份。
        if self._cleanupNpcIds[cleanupKey] == npcId and actor and not self._cleanupActors[cleanupKey] then
            self._cleanupActors[cleanupKey] = actor
        end
        return
    end
    self._cleanupNpcIds[cleanupKey] = npcId
    self._cleanupBuffUUIDs[cleanupKey] = buffUUID
    self._cleanupActors[cleanupKey] = actor or false
    self._cleanupAttempts[cleanupKey] = 0
    self._cleanupQueryFailures[cleanupKey] = 0
end

function XBuffScript7100523:ConfirmGunFlashCleanup(npcId, buffUUID, entityExited)
    local cleanupKey = npcId .. ":" .. buffUUID
    if self._cleanupNpcIds[cleanupKey] ~= npcId then return end
    self._cleanupNpcIds[cleanupKey] = nil
    self._cleanupBuffUUIDs[cleanupKey] = nil
    self._cleanupActors[cleanupKey] = nil
    self._cleanupAttempts[cleanupKey] = nil
    self._cleanupQueryFailures[cleanupKey] = nil
    if not next(self._cleanupNpcIds) then self._cleanupRetryArmed = false end
    if IsDebug then
        XLog.Debug(entityExited and "[枪一闪523] 待清理原实体已退出，停止向同编号新实体发请求，角色" or "[枪一闪523] 本轮Buff实际移除已确认，角色",
            self._uuid, "目标", npcId, "Buff实例", buffUUID)
    end
end

function XBuffScript7100523:QueryGunFlashCleanupActor(npcId, buffUUID, expected)
    if not self._proxy:CheckNpc(npcId) then return false, false, true end
    local level = self._proxy.Level
    local actor = level and level:GetActor(npcId)
    if not actor then return false, false, false end
    if expected and actor ~= expected then return false, false, true end
    local component = actor.BuffComponent
    if not component then return false, false, false end
    if not expected then
        local buffTable = component:GetBuffTable()
        local found, buff = buffTable:TryGetValue(buffUUID)
        if not found or not buff or buff.Id ~= buffUUID or buff.Npc ~= actor
            or not buff.Caster or buff.Caster.UUID ~= self._uuid then
            return false, false, false
        end
    end
    return actor, component, false
end

function XBuffScript7100523:AttemptGunFlashCleanup(cleanupKey)
    local npcId = self._cleanupNpcIds[cleanupKey]
    if not npcId then return true end
    local buffUUID = self._cleanupBuffUUIDs[cleanupKey]
    local attempts = self._cleanupAttempts[cleanupKey]
    if attempts >= self.CleanupMaxAttempts
        or self._cleanupQueryFailures[cleanupKey] >= self.CleanupMaxQueryFailures then return false end
    local expected = self._cleanupActors[cleanupKey]
    local ok, actor, component, entityExited = self:TryGunFlashCall("补清理查询实例" .. cleanupKey,
        self.QueryGunFlashCleanupActor, self, npcId, buffUUID, expected)
    if ok and entityExited then
        self:ConfirmGunFlashCleanup(npcId, buffUUID, true)
        return true
    end
    if not ok or not actor or not component then
        self._cleanupQueryFailures[cleanupKey] = self._cleanupQueryFailures[cleanupKey] + 1
        return false
    end
    if not expected then
        self._cleanupActors[cleanupKey] = actor
        if IsDebug then
            XLog.Debug("[枪一闪523] 已核实本轮Buff并补齐清理实体，角色", self._uuid,
                "目标", npcId, "Buff实例", buffUUID)
        end
    end
    -- 只有实际尝试调用移除时计次数；void返回仍等待实际移除事件确认。
    self._cleanupAttempts[cleanupKey] = attempts + 1
    self:TryGunFlashCall("补清理Buff实例" .. cleanupKey, component.TryRemoveBuff,
        component, buffUUID, CS.StatusSyncFight.EBuffEndType.RemoveByTemplateId)
    return self._cleanupNpcIds[cleanupKey] == nil
end

function XBuffScript7100523:ProcessGunFlashCleanup(firstOnly)
    self._cleanupRetryArmed = false
    for cleanupKey, npcId in pairs(self._cleanupNpcIds) do
        local buffUUID = self._cleanupBuffUUIDs[cleanupKey]
        if self._cleanupAttempts[cleanupKey] < self.CleanupMaxAttempts
            and self._cleanupQueryFailures[cleanupKey] < self.CleanupMaxQueryFailures then
            if not firstOnly or self._cleanupAttempts[cleanupKey] == 0 then
                self:TryGunFlashCall("补清理实例" .. cleanupKey, self.AttemptGunFlashCleanup, self, cleanupKey)
            end
            if self._cleanupNpcIds[cleanupKey] then
                if self._cleanupAttempts[cleanupKey] < self.CleanupMaxAttempts
                    and self._cleanupQueryFailures[cleanupKey] < self.CleanupMaxQueryFailures then
                    self._cleanupRetryArmed = true
                else
                    XLog.Error("[枪一闪523] Buff移除未确认，已停止自动重试并保留编号，角色", self._uuid,
                        "目标", npcId, "Buff实例", buffUUID, "请求次数", self._cleanupAttempts[cleanupKey], "查询失败次数", self._cleanupQueryFailures[cleanupKey])
                end
            end
        end
    end
    self._cleanupRetryLeft = self.CleanupRetrySeconds
end

function XBuffScript7100523:SnapshotGunFlashCleanup()
    local ownerOk, owner = self:TryGunFlashCall("退出登记宿主", self.GetGunFlashActor, self, self._uuid)
    if not ownerOk then owner = false end
    self:RegisterGunFlashCleanup(self._uuid, self._poseHoldBuffUUID, owner)
    for stage = 1, 2 do
        local npcId, actor = self._targetIds[stage], self._targetActors[stage]
        self:RegisterGunFlashCleanup(self._uuid, self._stageBuffUUIDs[stage], owner)
        self:RegisterGunFlashCleanup(npcId, self._controlMoveUUIDs[stage], actor)
        self:RegisterGunFlashCleanup(npcId, self._controlSkillUUIDs[stage], actor)
        self:RegisterGunFlashCleanup(npcId, self._lockUUIDs[stage], actor)
        self:RegisterGunFlashCleanup(npcId, self._freezeUUIDs[stage], actor)
        self:RegisterGunFlashCleanup(npcId, self._breakRecoveryLockUUIDs[stage], actor)
        for index = 1, #self.ShotHitEffectMagics do
            self:RegisterGunFlashCleanup(npcId, self._shotEffectUUIDs[stage][index], actor)
        end
    end
end

function XBuffScript7100523:RemoveGunFlashBuffInstance(npcId, buffUUID)
    if buffUUID <= 0 then return true end
    local cleanupKey = npcId .. ":" .. buffUUID
    local expected = self._cleanupActors[cleanupKey]
    if not expected then
        -- 两枪已经保存的原目标身份优先；宿主身份缺失留给精确Buff核实。
        for stage = 1, 2 do
            if self._targetIds[stage] == npcId and self._targetActors[stage] then
                expected = self._targetActors[stage]
                break
            end
        end
    end
    self:RegisterGunFlashCleanup(npcId, buffUUID, expected)
    -- 同一实例已经发过请求时等待确认，不在一次清理里重复提交。
    if self._cleanupAttempts[cleanupKey] == 0 then
        self:TryGunFlashCall("首次移除实例" .. cleanupKey, self.AttemptGunFlashCleanup, self, cleanupKey)
    end
    if self._cleanupNpcIds[cleanupKey] and self._cleanupAttempts[cleanupKey] < self.CleanupMaxAttempts
        and self._cleanupQueryFailures[cleanupKey] < self.CleanupMaxQueryFailures then
        self._cleanupRetryArmed = true
        self._cleanupRetryLeft = self.CleanupRetrySeconds
    end
    return self._cleanupNpcIds[cleanupKey] == nil
end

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
            local _, reject = self:GetGunFlashEnemy(id, false, true)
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
    if self._isClearing or self._state ~= 0 or self._firstQualificationReadyAt > 0
        or not self._sourceDead or not self._sourceReady then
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

    local target = self:GetGunFlashEnemy(targetId, false)
    if not target then
        self:ClearGunSnipeSource()
        return
    end
    self._round = self._round + 1
    self._firstQualificationTargetId = targetId
    self._firstQualificationTargetActor = target
    self._firstQualificationReadyAt = self:Now() + self.FirstCameraPrepareSeconds
    self:TryGunFlashCall("LockGunFlashTarget", self.LockGunFlashTarget, self, 1, targetId, "首枪资格前镜头准备")
    if IsDebug then
        XLog.Debug("[枪一闪523] 开始首枪镜头准备，暂不发资格，角色", self._uuid, "轮", self._round,
            "来源动作", self._sourceAction, "来源批次", self._sourceCastId, "首枪目标", targetId,
            "准备秒数", self.FirstCameraPrepareSeconds, "资格开放时刻", self._firstQualificationReadyAt, "资格Buff", self.FirstQualificationBuff)
    end
end

-- 到点只复核本次来源和目标；发出后沿用完整资格窗口及正式输入。
function XBuffScript7100523:FinishGunFlashFirstCameraPreparation()
    if self._firstQualificationReadyAt <= 0 or self:Now() < self._firstQualificationReadyAt then
        return
    end
    if self._isClearing or self._state ~= 0 or not self:IsGunFlashEnabled()
        or not self._sourceDead or not self._sourceReady
        or self:Now() > self._sourceExpiresAt or not self:IsGunSnipeSourceCurrent() then
        self:ClearGunSnipeSource("镜头准备期间来源或控制权失效")
        return
    end
    local targetId = self._firstQualificationTargetId
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target or target ~= self._firstQualificationTargetActor then
        self:ClearGunSnipeSource("镜头准备期间首枪目标失效")
        return
    end
    -- 先清待发标记，避免同步添加事件或后续Update重复授予。
    self._firstQualificationReadyAt = 0
    self._firstQualificationTargetId = 0
    self._firstQualificationTargetActor = false
    if IsDebug then
        XLog.Debug("[枪一闪523] 首枪镜头准备结束，开始完整资格窗口，角色", self._uuid, "轮", self._round,
            "首枪目标", targetId, "战斗时刻", self:Now(), "资格Buff", self.FirstQualificationBuff, "窗口秒数", self.FirstWindowSeconds)
    end
    self:GrantGunFlashQualification(1)
    if self._state ~= 1 or not self._proxy:CheckBuffByKind(self._uuid, self.FirstQualificationBuff) then
        self:ResetGunFlash("首枪资格未实际生效")
        return
    end
    self._nextFirstTargetCheckAt = self:Now() + self.TargetScanInterval
    if IsDebug then
        XLog.Debug("[枪一闪523] 双圆心通过，枪斩杀后开放独立首枪资格窗口，角色", self._uuid, "动作", self._sourceAction,
            "批次", self._sourceCastId, "处决目标", self._sourceTarget, "候选目标", targetId, "资格", self.FirstQualificationBuff)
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

---@param reason string 来源后摇退出、被打断或来源时缓结束的原因
function XBuffScript7100523:DetachGunFlashFirstWindowFromSource(reason)
    if self._firstWindowDetachedFromSource then
        return
    end
    self._firstWindowDetachedFromSource = true
    -- 不重发524、不延长窗口、不清来源死亡点；先标记再回收时缓，避免同步Buff移除通知撤销首枪资格。
    self:TryGunFlashCall("ReleaseGunSnipeSlow", self.ReleaseGunSnipeSlow, self, reason)
    if IsDebug then
        XLog.Debug("[枪一闪523] 来源后摇结束，保留已发首枪资格，角色", self._uuid, "轮", self._round, "来源动作", self._sourceAction,
            "来源批次", self._sourceCastId, "处决目标", self._sourceTarget, "资格Buff", self.FirstQualificationBuff,
            "资格实例", self._stageBuffUUIDs[1], "资格截止时刻", self._windowDeadline, "原因", reason)
    end
end

---@param reason string
function XBuffScript7100523:ReleaseGunSnipeSlow(reason)
    if not self._sourceSlowActive then
        return
    end
    if self._proxy:CheckNpc(self._uuid) and self._proxy:CheckBuffByKind(self._uuid, self.GunSnipeSlowBuff) then
        self._proxy:RemoveBuff(self._uuid, self.GunSnipeSlowBuff)
    end
    self._sourceSlowActive = false
    if IsDebug then
        XLog.Debug("[枪一闪523] 结束后坐力世界时缓，角色", self._uuid, "动作", self._sourceAction, "批次", self._sourceCastId,
            "处决目标", self._sourceTarget, "Buff", self.GunSnipeSlowBuff, "原因", reason)
    end
end

---@param reason string|nil 取消准备的离散原因
function XBuffScript7100523:ClearGunSnipeSource(reason)
    if self._firstQualificationReadyAt > 0 and IsDebug then
        XLog.Debug("[枪一闪523] 取消首枪镜头准备，未发资格，角色", self._uuid, "轮", self._round,
            "来源动作", self._sourceAction, "来源批次", self._sourceCastId, "首枪目标", self._firstQualificationTargetId,
            "资格Buff", self.FirstQualificationBuff, "原因", reason or "来源退出、到期或被新的来源替换")
    end
    self._firstQualificationReadyAt = 0
    self._firstQualificationTargetId = 0
    self._firstQualificationTargetActor = false
    self._sourceAction = 0
    self._sourceCastId = 0
    self._sourceTarget = 0
    self._sourceActor = false
    self._sourceExpiresAt = 0
    self._sourceDead = false
    self._sourceReleaseDeathReady = false
    self._sourceReady = false
    self._firstWindowDetachedFromSource = false
    self._nextFirstTargetCheckAt = 0
    self._preparedSourceAction = 0
    self._preparedSourceTarget = 0
    self._preparedSourceTime = 0
end

---@param reason string
function XBuffScript7100523:ResetGunFlashRecords()
    for stage = 1, 2 do
        self._stageBuffUUIDs[stage] = 0
        self._freezeUUIDs[stage] = 0
        self._skillCastIds[stage] = 0
        self._actionCastIds[stage] = 0
        self._targetIds[stage] = 0
        self._targetActors[stage] = false
        self._missileIds[stage] = 0
        self._hitPresentationStarted[stage] = false
        self._shotEffectAttempts[stage] = 0
        self._shotEffectRetryAt[stage] = 0
        self._shotEffectClosed[stage] = false
        self._shotFired[stage] = false
        self._shotHit[stage] = false
        self._shotFinished[stage] = false
        self._freezeRequested[stage] = false
        self._controlMoveRequested[stage] = false
        self._controlSkillRequested[stage] = false
        self._lockRequested[stage] = false
        self._lockUUIDs[stage] = 0
        self._lockStartedAt[stage] = 0
        self._shotDamageRequested[stage] = false
        self._shotDamageCompleted[stage] = false
        self._shotRequestFailed[stage] = false
        self._blastRequestFailed[stage] = false
        self._deathRequestFailed[stage] = false
        self._shotResultReceived[stage] = false
        self._blastResultReceived[stage] = false
        self._shotTargetPositionValid[stage] = false
        self._blastEffectPlayed[stage] = false
        self._freezeDueAt[stage] = 0
        self._freezeApplied[stage] = false
        self._displayCompleted[stage] = false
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
    self._grantStage = 0
    self._protectorChange, self._protectorHurtChange = 0, 0
    self._poseHoldBuffUUID = 0
    self._poseHoldRequested = false
    self._poseHoldActionPending = false
    self._shotSlowActive = false
    self._sourceSlowActive = false
    self._secondCameraSlowActive = false
    self._teleportCameraHoldUUID = 0
    self._teleportCameraHoldRequested = false
    self._cameraPhase = 0
    self._cameraTarget = 0
    self._cameraOriginalTarget = 0
    self._windowDeadline = 0
    self._roundDeadline = 0
    self._secondInputKey = 0
    self._secondReadyToStart = false
    self._secondWindowOpensAt = 0
    self.SecondSkill, self.SecondAction = 0, 0
    self._skills[2] = false
    self._finalized = false
    self._processingBlasts = false
    self._resultWaitStarted = false
    self._recoilEnded = false
    self._recoilBlastReady = false
    self._secondBodyEnded = false
    self._executionPresentationRequested = false
    self._executionPresentationStarted = false
    self._executionPresentationEnded = false
    self._executionPresentationActionCastId = 0
    self._executionPresentationBudgetSeconds = 0
    self._firstFireX, self._firstFireZ, self._firstTargetYaw = 0, 0, 0
    self._recoilActionCastId = 0
    self._scanAt = -1
    self._firstQualificationReadyAt = 0
    self._firstQualificationTargetId = 0
    self._firstQualificationTargetActor = false
    self._sourceAction = 0
    self._sourceCastId = 0
    self._sourceTarget = 0
    self._sourceActor = false
    self._sourceExpiresAt = 0
    self._sourceDead = false
    self._sourceReleaseDeathReady = false
    self._sourceReady = false
    self._firstWindowDetachedFromSource = false
    self._nextFirstTargetCheckAt = 0
    self._preparedSourceAction = 0
    self._preparedSourceTarget = 0
    self._preparedSourceTime = 0
    for stage = 1, 2 do
        self._controlMoveUUIDs[stage] = 0
        self._controlSkillUUIDs[stage] = 0
        self._breakRecoveryLockUUIDs[stage] = 0
        self._blueDetectMissileIds[stage] = 0
        for index = 1, #self.ShotHitEffectMagics do self._shotEffectUUIDs[stage][index] = 0 end
    end
end

function XBuffScript7100523:ReleaseGunFlashRoundObjects()
    for stage = 1, 2 do
        local missileUUID = self._missileIds[stage]
        if missileUUID > 0 and not self._shotFinished[stage] then
            self:TryGunFlashCall("补清理受击弹" .. stage, self._proxy.DestroyMissileByUUID, self._proxy, missileUUID)
        end
        local blueUUID = self._blueDetectMissileIds[stage]
        if blueUUID > 0 then
            self:TryGunFlashCall("补清理蓝色弹" .. stage, self._proxy.DestroyMissileByUUID, self._proxy, blueUUID)
        end
        local skill = self._skills[stage]
        if skill and self._skillCastIds[stage] > 0 then
            self:TryGunFlashCall("补释放技能占用" .. stage, skill.ReleaseGunFlashCast, skill, self._skillCastIds[stage])
        end
    end
end

function XBuffScript7100523:ResetGunFlash(reason)
    if self._isClearing then return end
    self._isClearing = true
    self:TryGunFlashCall("退出登记Buff", self.SnapshotGunFlashCleanup, self)
    local cleanupOk = self:TryGunFlashCall("本轮退出清理", self.ResetGunFlashInternal, self, reason)
    if not cleanupOk then
        -- 内部提前失败时，各个节奏与镜头释放仍独立执行，再统一复位。
        self:TryGunFlashCall("补释放动作倍率", self.ReleaseGunFlashPerformance, self, reason)
        self:TryGunFlashCall("补释放首枪时缓", self.ReleaseGunFlashShotSlow, self, reason)
        self:TryGunFlashCall("补释放来源时缓", self.ReleaseGunSnipeSlow, self, reason)
        self:TryGunFlashCall("补退出镜头", self.ExitCamera, self, reason)
        self:TryGunFlashCall("补释放本人定格", self.ReleaseGunFlashPose, self, reason)
        self:TryGunFlashCall("补释放目标锁韧", self.ReleaseGunFlashBreakRecoveryLocks, self, reason)
    end
    self:TryGunFlashCall("补释放本轮对象", self.ReleaseGunFlashRoundObjects, self)
    self:TryGunFlashCall("退出补清理Buff", self.ProcessGunFlashCleanup, self, true)
    self:ResetGunFlashRecords()
    self._state = 0
    self._isClearing = false
    self._isTransitioning = false
    self._processingBlasts = false
    self._cameraSettingTarget = false
    self._applyingStage, self._applyingMagic = 0, 0
    self._shotEffectRequestStage, self._shotEffectRequestId = 0, 0
    if self._gunFlashFailureRounds then
        for key in pairs(self._gunFlashFailureRounds) do self._gunFlashFailureRounds[key] = nil end
    end
end

function XBuffScript7100523:ResetGunFlashInternal(reason)
    self:TryGunFlashCall("ReleaseGunFlashPerformance", self.ReleaseGunFlashPerformance, self, reason)
    local oldState = self._state
    local abortHeldAction = false
    if (self._poseHoldActionPending or self._executionPresentationStarted) and self._proxy:CheckNpc(self._uuid) then
        local ok, hasAction, skillId, skillCastId, actionId, actionCastId = self:TryGunFlashCall("清理读取动作生命周期",
            self._proxy.TryGetNpcSkillLifecycle, self._proxy, self._uuid)
        hasAction = ok and hasAction
        abortHeldAction = hasAction and (actionId == self.FirstAction and skillId == self.FirstSkill
            and skillCastId == self._skillCastIds[1] and actionCastId == self._actionCastIds[1]
            or actionId == self.SecondAction and skillId == self.SecondSkill and skillCastId == self._skillCastIds[2]
            and actionCastId == self._actionCastIds[2]
            or self._executionPresentationStarted and actionId == self.ExecutionPresentationAction
            and skillId == self.SecondSkill and skillCastId == self._skillCastIds[2]
            and actionCastId == self._executionPresentationActionCastId)
    end
    self._state = 0
    self:TryGunFlashCall("ReleaseGunFlashShotSlow", self.ReleaseGunFlashShotSlow, self, reason)
    self:TryGunFlashCall("ReleaseGunSnipeSlow", self.ReleaseGunSnipeSlow, self, reason)
    self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, reason)
    self._poseHoldActionPending = false
    self:TryGunFlashCall("ReleaseGunFlashPose", self.ReleaseGunFlashPose, self, reason)
    if abortHeldAction then
        -- 只退出已经核对归属的本轮受控动作。
        self:TryGunFlashCall("退出本轮受控动作", self._proxy.AbortAction, self._proxy, self._uuid, true)
    end
    self._isTransitioning = false
    self._grantStage = 0
    self._applyingStage, self._applyingMagic = 0, 0
    self._shotEffectRequestStage, self._shotEffectRequestId = 0, 0
    self._protectorChange, self._protectorHurtChange = 0, 0
    self:TryGunFlashCall("ReleaseGunFlashBreakRecoveryLocks", self.ReleaseGunFlashBreakRecoveryLocks, self, reason)
    for stage = 1, 2 do
        local targetId = self._targetIds[stage]
        if targetId > 0 and self._targetActors[stage] == self:GetGunFlashActor(targetId) then
            self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, self._controlMoveUUIDs[stage])
            self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, self._controlSkillUUIDs[stage])
            self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, targetId, self._lockUUIDs[stage])
            self._controlMoveUUIDs[stage] = 0
            self._controlSkillUUIDs[stage] = 0
            self._lockUUIDs[stage] = 0
            if (stage == 1 or targetId ~= self._targetIds[1]) and self._lethalMagic[stage] > 0 and not self._deathRequested[stage]
                and self:GetGunFlashEnemy(targetId, false) and not self._proxy:CheckNpcFlag(targetId, ENpcFlag.LockLife) then
                self._deathRequested[stage] = true
                self:TryGunFlashCall("清理时真实死亡请求" .. stage, self._proxy.NpcDie,
                    self._proxy, targetId, self._lethalMagic[stage], self._uuid)
                if IsDebug then
                    XLog.Debug("[枪一闪523] 中断收尾结清已发生致死伤害，角色=" .. self._uuid .. "，目标=" .. targetId .. "，Magic=" .. self._lethalMagic[stage] .. "，原因=" .. reason)
                end
            end
        end
    end
    for stage = 1, 2 do
        self:TryGunFlashCall("ReleaseGunFlashHitEffects", self.ReleaseGunFlashHitEffects, self, stage)
        self:TryGunFlashCall("ReleaseGunFlashBlueDetectMissile", self.ReleaseGunFlashBlueDetectMissile, self, stage, reason)
        if self._missileIds[stage] > 0 and not self._shotFinished[stage] then
            local ok, destroyed = self:TryGunFlashCall("销毁受击弹", self._proxy.DestroyMissileByUUID, self._proxy, self._missileIds[stage])
            if ok and destroyed then self._missileIds[stage] = 0 end
        end
        if self._skills[stage] and self._skillCastIds[stage] > 0 then
            local ok = self:TryGunFlashCall("释放技能占用", self._skills[stage].ReleaseGunFlashCast, self._skills[stage], self._skillCastIds[stage])
            if ok then self._skillCastIds[stage] = 0 end
        end
        self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, self._uuid, self._stageBuffUUIDs[stage])
        self:TryGunFlashCall("移除本轮Buff", self.RemoveGunFlashBuffInstance, self, self._targetIds[stage], self._freezeUUIDs[stage])
    end
    if IsDebug and oldState > 0 then
        XLog.Debug("[枪一闪523] 流程清理，角色=" .. self._uuid .. "，轮=" .. self._round .. "，旧阶段=" .. oldState .. "，原因=" .. reason .. "；保留523和普通射击库存")
    end
end

function XBuffScript7100523:SubmitGunFlashSecond()
    -- 首枪开火后的蓝球/普攻点击或两秒超时接续。此时按正式规则选定二枪目标，起手立即定身。
    local targetId = self:FindGunFlashTarget(2, false)
    local target = self:GetGunFlashEnemy(targetId, false)
    if targetId <= 0 or not target then
        -- 无活敌人也不取消已启动的两枪，沿用首枪目标编号和最后记录点播放第二枪。
        targetId, target = self._targetIds[1], false
    end
    local targetPosition = self._shotTargetPositions[2]
    if target then
        local position = self._proxy:GetNpcPosition(targetId)
        targetPosition.x, targetPosition.y, targetPosition.z = position.x, position.y + self.ShotTargetHeight, position.z
    else
        local position = self._firstTargetPosition
        targetPosition.x, targetPosition.y, targetPosition.z = position.x, position.y + self.ShotTargetHeight, position.z
        if IsDebug then
            XLog.Debug("[枪一闪523] 二枪无活目标，沿记录点继续两枪后摇，角色", self._uuid, "轮", self._round,
                "首枪目标", targetId, "坐标", targetPosition.x, targetPosition.y, targetPosition.z)
        end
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
    self:TryGunFlashCall("ExitCamera", self.ExitCamera, self, "二枪提交前退出首枪镜头")
    if IsDebug then
        XLog.Debug("[枪一闪523] 首枪开火后按键或超时接二枪，角色", self._uuid, "轮", self._round, "原地模式", self.UseInPlaceFlash,
            "首枪动作", self.FirstAction, "首枪批次", self._actionCastIds[1], "目标", targetId,
            "第二枪技能", selectedSkill, "第二枪动作", self.SecondAction, "按键", self._secondInputKey)
    end
    self:TryGunFlashCall("TeleportGunFlash", self.TeleportGunFlash, self, 2)
    if self._state ~= 6 then
        return
    end
    self._secondReadyToStart = true
    if not self:CanStartGunFlashSecond(selectedSkill) then
        self:ResetGunFlash("二枪提交准备后资格失效")
        return
    end
    local started
    if castId > 0 then
        started = skill:StartReservedGunFlashSecond(castId, self._secondInputKey)
    else
        started = skill:TryCastGunFlashAutomatic()
    end
    if not started and (self._state == 6 or self._state == 4) then
        self:ResetGunFlash("二枪准备后正式动作提交失败")
    end
end

---@return number, number, number, number
function XBuffScript7100523:GetGunFlashHitPosition(stage)
    local targetId = self._targetIds[stage]
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target or target ~= self._targetActors[stage] then
        return 0, 0, 0, 0
    end

    -- 先查目标自身的默认部位；不能使用相机方向索敌，否则可能拿到旁怪部位。
    local partOk, partX, partY, partZ = self:TryGunFlashCall("读取命中挂点" .. targetId,
        self._proxy.GetNpcPartBonePositionOptimise, self._proxy, targetId, 0)
    local rootOk, rootPosition = self:TryGunFlashCall("读取命中根位置" .. targetId,
        self._proxy.GetNpcPosition, self._proxy, targetId)
    if not rootOk or not rootPosition then
        local recorded = self._shotTargetPositions[stage]
        return recorded.x, recorded.y, recorded.z, 0
    end
    if partOk and math.abs(partY - rootPosition.y) > 0.1 then
        if IsDebug then
            XLog.Debug("[枪一闪523] 获取目标默认Hit骨骼，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage
                .. "，目标=" .. targetId .. "，坐标=" .. partX .. "," .. partY .. "," .. partZ)
        end
        return partX, partY, partZ, 0
    end

    if IsDebug then
        XLog.Debug("[枪一闪523] 目标Hit骨骼不可用，回退根节点高度，角色=" .. self._uuid .. "，轮=" .. self._round
            .. "，阶段=" .. stage .. "，目标=" .. targetId .. "，坐标=" .. rootPosition.x .. "," .. (rootPosition.y + self.ShotTargetHeight) .. "," .. rootPosition.z)
    end
    return rootPosition.x, rootPosition.y + self.ShotTargetHeight, rootPosition.z, 0
end

---@param stage number
---@return boolean
-- 蓝色状态检测独立于伤害与表现，失败不改变接枪和97结算。
function XBuffScript7100523:LaunchGunFlashBlueDetectMissile(stage)
    local targetId = self._targetIds[stage]
    if self._blueDetectMissileIds[stage] > 0 or not self._targetActors[stage]
        or self:GetGunFlashEnemy(targetId, false) ~= self._targetActors[stage] then
        return
    end
    local ok, launched, missileUUID = self:TryGunFlashCall("蓝色检测弹" .. stage, self._proxy.LaunchMissile,
        self._proxy, self._uuid, targetId, self.BlueDetectMissile, self.BlueDetectMissile, self._proxy:GetBuffLevel())
    if launched and missileUUID and missileUUID > 0 then
        self._blueDetectMissileIds[stage] = missileUUID
        if IsDebug then
            XLog.Debug("[枪一闪523] 蓝色检测弹发射，角色", self._uuid, "轮", self._round, "阶段", stage,
                "目标", targetId, "子弹配置", self.BlueDetectMissile, "子弹实例", missileUUID)
        end
    else
        XLog.Error("[枪一闪523] 蓝色检测弹创建失败，保留伤害和动作，角色", self._uuid, "轮", self._round,
            "阶段", stage, "目标", targetId, "子弹配置", self.BlueDetectMissile)
    end
end

function XBuffScript7100523:ReleaseGunFlashBlueDetectMissile(stage, reason)
    local missileUUID = self._blueDetectMissileIds[stage]
    if missileUUID <= 0 then
        return
    end
    local ok, destroyed = self:TryGunFlashCall("销毁蓝色检测弹", self._proxy.DestroyMissileByUUID, self._proxy, missileUUID)
    if ok and destroyed then self._blueDetectMissileIds[stage] = 0 end
    if IsDebug then
        XLog.Debug("[枪一闪523] 回收蓝色检测弹，角色", self._uuid, "轮", self._round, "阶段", stage,
            "子弹实例", missileUUID, "回收成功", destroyed, "原因", reason)
    end
end

---@param stage number
---@return boolean 目标位置是否已准备好
function XBuffScript7100523:PrepareGunFlashFirePosition(stage, actor)
    local targetId = self._targetIds[stage]
    local start = self._shotStartPositions[stage]
    local originOk, origin = self:TryGunFlashCall("开火本人位置" .. stage, self._proxy.GetNpcPosition, self._proxy, self._uuid)
    if not originOk or not origin then origin = start end
    local target = self._shotTargetPositions[stage]
    local targetX, targetY, targetZ = target.x, target.y, target.z
    local hitOk, x, y, z = self:TryGunFlashCall("开火命中位置" .. stage, self.GetGunFlashHitPosition, self, stage)
    if hitOk then targetX, targetY, targetZ = x, y, z end
    if actor and actor == self._targetActors[stage] then
        if targetX == 0 and targetY == 0 and targetZ == 0 then
            local ok, position = self:TryGunFlashCall("开火目标根位置" .. stage, self._proxy.GetNpcPosition, self._proxy, targetId)
            if ok and position then targetX, targetY, targetZ = position.x, position.y + self.ShotTargetHeight, position.z end
        end
    end
    if actor and actor == self._targetActors[stage] then
        target.x, target.y, target.z = targetX, targetY, targetZ
        self._shotTargetPositionValid[stage] = true
    else
        targetX, targetY, targetZ = target.x, target.y, target.z
    end
    if IsDebug and self.UseInPlaceFlash then
        local ok, _, yaw = self:TryGunFlashCall("开火本人朝向" .. stage, self._proxy.GetNpcRotationOptimise, self._proxy, self._uuid)
        yaw = ok and yaw or 0
        local targetYaw = math.deg(math.atan(targetX - origin.x, targetZ - origin.z))
        local yawOffset = (yaw - targetYaw + 180) % 360 - 180
        local startPosition = self._shotStartPositions[stage]
        local moved = math.sqrt((origin.x - startPosition.x) ^ 2 + (origin.z - startPosition.z) ^ 2)
        XLog.Debug("[枪一闪523] 原地开火瞄准诊断，角色", self._uuid, "轮", self._round, "阶段", stage, "目标", targetId,
            "技能", stage == 1 and self.FirstSkill or self.SecondSkill, "动作", stage == 1 and self.FirstAction or self.SecondAction, "动作批次", self._actionCastIds[stage],
            "起手坐标", startPosition.x, startPosition.y, startPosition.z, "开火坐标", origin.x, origin.y, origin.z,
            "目标坐标", targetX, targetY, targetZ, "身体朝向度", yaw, "目标方向度", targetYaw, "身体相对目标偏角度", yawOffset, "动作内水平位移米", moved)
    end
    if stage == 1 then
        self._firstFireX, self._firstFireZ = origin.x, origin.z
        local firstTargetPosition = self._firstTargetPosition
        if actor and actor == self._targetActors[stage] then
            local rootOk, rootPosition = self:TryGunFlashCall("首枪记录目标根位置", self._proxy.GetNpcPosition, self._proxy, targetId)
            if rootOk and rootPosition then
                firstTargetPosition.x, firstTargetPosition.y, firstTargetPosition.z = rootPosition.x, rootPosition.y, rootPosition.z
            else
                firstTargetPosition.x, firstTargetPosition.y, firstTargetPosition.z = targetX, targetY - self.ShotTargetHeight, targetZ
            end
            local yawOk, _, yaw = self:TryGunFlashCall("首枪记录目标朝向", self._proxy.GetNpcRotationOptimise, self._proxy, targetId)
            if yawOk then self._firstTargetYaw = yaw end
        else
            firstTargetPosition.x, firstTargetPosition.y, firstTargetPosition.z = targetX, targetY - self.ShotTargetHeight, targetZ
        end
    end
end

function XBuffScript7100523:PrepareGunFlashFire(stage)
    local targetId = self._targetIds[stage]
    local actorOk, actor = self:TryGunFlashCall("开火目标" .. stage, self.GetGunFlashEnemy, self, targetId, false)
    if not actorOk then actor = false end
    self:TryGunFlashCall("开火记录坐标" .. stage, self.PrepareGunFlashFirePosition, self, stage, actor)
    -- 先提交原生爆点或失效坐标兜底和震屏，再处理伤害，不等待结果回包。
    local round = self._round
    self:TryGunFlashCall("开火表现" .. stage, self.PlayGunFlashFireExplosion, self, stage)
    if self._round ~= round or self._state < 2 or self._terminated or self._isClearing then
        return false
    end
    -- 有效目标只禁止移动与施法；7100592在开火爆炸后0.26秒再施加。
    local controlOk, controlReady = true, true
    if actor and actor == self._targetActors[stage] then
        controlOk, controlReady = self:TryGunFlashCall("开火目标控制" .. stage, self.AcquireGunFlashControl, self, stage)
    end
    if not controlOk or not controlReady then
        XLog.Error("[枪一闪523] 开火前未能禁止选定目标移动和施法，角色", self._uuid, "轮", self._round,
            "阶段", stage, "目标", targetId, "动作", stage == 1 and self.FirstAction or self.SecondAction,
            "禁移Buff", self.ControlMoveBuff, "禁法Buff", self.ControlSkillBuff)
        -- 控制申请失败仅记录，不阻塞目标坐标爆炸、到点伤害和97。
    end
    local damageOk = self:TryGunFlashCall("开火伤害入口" .. stage, self.ApplyGunFlashShotDamage, self, stage)
    self._applyingStage, self._applyingMagic = 0, 0
    if not damageOk and self._round == round and not self._isClearing then
        self._shotRequestFailed[stage] = true
        self._shotDamageCompleted[stage] = true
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
function XBuffScript7100523:AcquireGunFlashControl(stage)
    local targetId = self._targetIds[stage]
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target or target ~= self._targetActors[stage] then
        return false
    end
    local ownerStage = stage == 2 and targetId == self._targetIds[1] and 1 or stage
    local moveReady = self._controlMoveUUIDs[ownerStage] > 0 and self._proxy:CheckBuffByKind(targetId, self.ControlMoveBuff)
    local skillReady = self._controlSkillUUIDs[ownerStage] > 0 and self._proxy:CheckBuffByKind(targetId, self.ControlSkillBuff)
    if moveReady and skillReady then
        self._controlMoveUUIDs[stage] = self._controlMoveUUIDs[ownerStage]
        self._controlSkillUUIDs[stage] = self._controlSkillUUIDs[ownerStage]
        return true
    end

    if not moveReady then
        self._controlMoveRequested[ownerStage] = true
        self:ApplyGunFlashMagic(self._uuid, targetId, self.ControlMoveBuff, self._proxy:GetBuffLevel())
        self._controlMoveRequested[ownerStage] = false
        moveReady = self._controlMoveUUIDs[ownerStage] > 0 and self._proxy:CheckBuffByKind(targetId, self.ControlMoveBuff)
    end
    if not skillReady then
        self._controlSkillRequested[ownerStage] = true
        self:ApplyGunFlashMagic(self._uuid, targetId, self.ControlSkillBuff, self._proxy:GetBuffLevel())
        self._controlSkillRequested[ownerStage] = false
        skillReady = self._controlSkillUUIDs[ownerStage] > 0 and self._proxy:CheckBuffByKind(targetId, self.ControlSkillBuff)
    end
    self._controlMoveUUIDs[stage] = self._controlMoveUUIDs[ownerStage]
    self._controlSkillUUIDs[stage] = self._controlSkillUUIDs[ownerStage]
    if IsDebug then
        XLog.Debug("[枪一闪523] 目标禁移禁法控制，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage
            .. "，目标=" .. targetId .. "，禁移实例=" .. self._controlMoveUUIDs[stage] .. "，禁法实例=" .. self._controlSkillUUIDs[stage]
            .. "，禁移生效=" .. tostring(moveReady) .. "，禁法生效=" .. tostring(skillReady))
    end
    return moveReady and skillReady
end

---@param stage number
---@return boolean
function XBuffScript7100523:AcquireGunFlashFreeze(stage)
    local targetId = self._targetIds[stage]
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target or target ~= self._targetActors[stage] then
        return false
    end
    local ownerStage = stage == 2 and targetId == self._targetIds[1] and 1 or stage
    if self._freezeUUIDs[ownerStage] > 0 and self._proxy:CheckBuffByKind(targetId, self.FreezeBuff) then
        self._freezeApplied[stage] = true
        return true
    end
    self._freezeUUIDs[ownerStage] = 0
    self._freezeRequested[ownerStage] = true
    self:ApplyGunFlashMagic(self._uuid, targetId, self.FreezeBuff, self._proxy:GetBuffLevel())
    self._freezeRequested[ownerStage] = false
    self._freezeApplied[stage] = self._freezeUUIDs[ownerStage] > 0
    if IsDebug then
        XLog.Debug("[枪一闪523] 受击展示结束施加7100592定身，角色", self._uuid, "轮", self._round, "阶段", stage,
            "目标", targetId, "动作", stage == 1 and self.FirstAction or self.SecondAction,
            "Buff", self.FreezeBuff, "定身实例", self._freezeUUIDs[ownerStage], "已控制", self._freezeApplied[stage])
    end
    return self._freezeApplied[stage]
end

---@param stage number
---@return boolean
function XBuffScript7100523:AcquireGunFlashLock(stage)
    local targetId = self._targetIds[stage]
    if stage == 2 and targetId == self._targetIds[1] then
        self._lockStartedAt[stage] = self._lockStartedAt[1]
        return self._lockUUIDs[1] > 0
    end
    local target = self:GetGunFlashEnemy(targetId, false)
    if not target or target ~= self._targetActors[stage] then
        return false
    end
    self._lockRequested[stage] = true
    self:ApplyGunFlashMagic(self._uuid, targetId, self.LockLifeBuff, self._proxy:GetBuffLevel())
    self._lockStartedAt[stage] = self:Now()
    if IsDebug then
        XLog.Debug("[枪一闪523] 取得本轮锁血，角色=" .. self._uuid .. "，轮=" .. self._round .. "，阶段=" .. stage .. "，目标=" .. targetId
            .. "，Buff=" .. self.LockLifeBuff .. "，实例=" .. self._lockUUIDs[stage])
    end
    return self._lockUUIDs[stage] > 0
end

function XBuffScript7100523:ProcessGunFlashShots()
    -- 每枪伤害已经在开火帧请求；这里只推进二枪主体结束后的原有演出。
    if self._state == 4 and self._secondBodyEnded then
        self:StartGunFlashExecutionPresentation()
    end
end

return XBuffScript7100523
