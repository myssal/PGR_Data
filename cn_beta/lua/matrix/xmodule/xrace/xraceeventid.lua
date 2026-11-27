---@class XRaceEventId
local XRaceEventId = {
    --region 战斗内
    EVENT_FRAME_TICK = "EVENT_FRAME_TICK", --Lua逻辑帧提交完成，参数：frameIndex；重复/倒退帧同样通知
    --C# 比赛回调转发（XRaceScene 接收后经 XRaceControl 派发，UI 监听）
    EVENT_CS_INIT_SERVER_DATA_FINISH = "EVENT_CS_INIT_SERVER_DATA_FINISH", --直播初始化数据就绪
    EVENT_CS_PAUSE = "EVENT_CS_PAUSE",
    EVENT_CS_RESUME = "EVENT_CS_RESUME",
    EVENT_CS_FINISH = "EVENT_CS_FINISH",
    EVENT_CS_ERROR = "EVENT_CS_ERROR",
    EVENT_CS_TRY_AGAIN = "EVENT_CS_TRY_AGAIN",
    EVENT_CS_SPRINT = "EVENT_CS_SPRINT", --参数：actorIndex，C# 0 基
    EVENT_CS_SPRINT_FINISH = "EVENT_CS_SPRINT_FINISH", --参数：actorIndex，C# 0 基
    EVENT_CS_RANK_UPDATE = "EVENT_CS_RANK_UPDATE",
    EVENT_CS_FINISH_HALF = "EVENT_CS_FINISH_HALF", --参数：赛程百分比


    EVENT_REPLY_SEND_DANMAKU = "EVENT_REPLY_SEND_DANMAKU", --发送弹幕回包，参数：isSuccess, danmakuId
    EVENT_REPLY_GET_DANMAKU = "EVENT_REPLY_GET_DANMAKU", --获取弹幕回包，参数：isSuccess, response, roundId
    EVENT_REPLY_NOTIFY_DANMAKU_UPDATE = "EVENT_REPLY_NOTIFY_DANMAKU_UPDATE", --持续推送弹幕入池后通知，参数：isSuccess, roundId, rangeList
    EVENT_REPLY_REGISTER_RACE_LIVE = "EVENT_REPLY_REGISTER_RACE_LIVE", --直播注册回包（弹幕联调拉起），参数：isSuccess, response


    EVENT_VIEW_CLOSE_DANMAKU_SEND_DETAIL = "EVENT_VIEW_CLOSE_DANMAKU_SEND_DETAIL", --关闭弹幕发送面板
    --endregion 


    EVENT_FIGHT_SELECTION_CHANGED = "EVENT_FIGHT_SELECTION_CHANGED", --观赛选中状态已写入，消费方经 FightControl 查询当前赛道索引
   
    EVENT_VIEW_FIGHT_MATCH_STARTED = "EVENT_VIEW_FIGHT_MATCH_STARTED", --开赛后头像栏已显示，头像格同步选中表现
    EVENT_VIEW_PLAY_ROOT_UI_ANIM = "EVENT_VIEW_PLAY_ROOT_UI_ANIM", --View请求主界面播放根动画，参数：animKey（当前仅技能面板折叠 Expand/Storage）
    EVENT_VIEW_ROOT_UI_ANIM_FIN = "EVENT_VIEW_ROOT_UI_ANIM_FIN", --主界面根动画播完抛回View，参数：animKey, state

    --时间轴事件（FightControl:_DispatchTimelineEvents 逐帧派发，参数：XTableRaceTimeline co；跳帧也逐帧派发不去重）
    EVENT_TIMELINE_CAMERA = "EVENT_TIMELINE_CAMERA", --Type=1 镜头：消费方=导播镜头控制（按 FollowTarget/LookAtTarget/Position/EulerAngles/CamChangeTime 切镜）
    EVENT_TIMELINE_NARRATE = "EVENT_TIMELINE_NARRATE", --Type=2 解说：消费方=NarrateView（播 CueId 语音+Text 字幕，CueBreak 打断规则）
    EVENT_TIMELINE_RANK_SHOW = "EVENT_TIMELINE_RANK_SHOW", --Type=3 排名展示：消费方=XUiRaceFightMain（代替玩家强制选中导播 + LiveRanking 面板展示，快照冻结语义）
    EVENT_TIMELINE_DANMAKU = "EVENT_TIMELINE_DANMAKU", --字段级伴随：条目带 DamakuID 时派发（查 RaceDanmaku 表到点出弹幕，DamakuCount 条；消费方=弹幕控制，待接）

    --赛程横幅（FightControl:_OnFrameTick 检测帧数据 BannerType 边沿派发；参数：bannerType（1半程/2冲刺），非持续状态仅触发帧一次）
    EVENT_FIGHT_BANNER = "EVENT_FIGHT_BANNER", --消费方=MatchStageView（播 RaceBroadcast 文案横幅）
    
    EVENT_VIEW_CLICK_RACE_COURSE = "EVENT_VIEW_CLICK_RACE_COURSE", --赛程信息组件点击，宿主负责请求并打开赛程界面
    EVENT_VIEW_CLICK_MAIN_PREDICT_ONE = "EVENT_VIEW_CLICK_MAIN_PREDICT_ONE", --主界面底部功能区单场预测按钮点击，消费方=XUiRaceMain（依赖主界面轮次状态）
    EVENT_VIEW_GUESS_TOGGLE_CHANGED = "EVENT_VIEW_GUESS_TOGGLE_CHANGED", --投票切换栏点击卡片切换投票类型，参数：voteType（XRaceEnum.VoteType），消费方=XUiRacePredict（刷选项列表/主展示/信息面板/操作按钮）
    EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED = "EVENT_VIEW_PREDICT_TYPE_SELECTION_CHANGED", --预测界面选中写入完成（View 层派发 UI 事件），参数：voteType；各视图监听后经 PredictControl 查询 Model 刷新表现
    EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED = "EVENT_VIEW_PREDICT_OPTION_SELECTION_CHANGED", --预测界面候选选项（角色/队伍）选中写入完成，参数：chooseId；各视图监听后经 PredictControl 查询 Model 刷新表现
    EVENT_VIEW_REFRESH_EVENT_RECORD = "EVENT_VIEW_REFRESH_EVENT_RECORD", --通知小报界面刷新，由XRaceEventRecordControl在自身事件总线上派发，无参数，消费方自行向Control取

    --投票（竞猜）回包（NetWorkControl OnXxxReply 派发，参数：isSuccess；领奖类成功时附带 itemCount）
    EVENT_REPLY_GUESS_ROUND = "EVENT_REPLY_GUESS_ROUND", --单场投票提交
    EVENT_REPLY_GUESS_ROUND_RESULT = "EVENT_REPLY_GUESS_ROUND_RESULT", --单场投票结果
    EVENT_REPLY_GUESS_ROUND_REWARD = "EVENT_REPLY_GUESS_ROUND_REWARD", --单场投票领奖，参数：isSuccess, itemCount
    EVENT_REPLY_GUESS_GLOBAL = "EVENT_REPLY_GUESS_GLOBAL", --全局投票提交
    EVENT_REPLY_GUESS_GLOBAL_RESULT = "EVENT_REPLY_GUESS_GLOBAL_RESULT", --全局投票结果
    EVENT_REPLY_GUESS_GLOBAL_REWARD = "EVENT_REPLY_GUESS_GLOBAL_REWARD", --全局投票领奖，参数：isSuccess, itemCount
    EVENT_REPLY_SUPPORT_RATE_ROUND = "EVENT_REPLY_SUPPORT_RATE_ROUND", --当前期支持率
    EVENT_REPLY_SUPPORT_RATE_GLOBAL = "EVENT_REPLY_SUPPORT_RATE_GLOBAL", --全局支持率
    EVENT_REPLY_UNREGISTER_RACE_LIVE = "EVENT_REPLY_UNREGISTER_RACE_LIVE", --直播注销回包（挂断收尾），参数：isSuccess
    
    EVENT_REPLY_GET_EVENT_RECORD = "EVENT_REPLY_GET_EVENT_RECORD", --赛事事件记录已存入Model，无参数，消费方自行向Model取

    EVENT_RACE_DATA_CHANGED = "EVENT_RACE_DATA_CHANGED", --Agency本地事件；铭牌、赛事结果或赛程配置变化
}

return XRaceEventId
