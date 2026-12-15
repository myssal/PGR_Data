-- 登录动态漫驱动：把"判断（XLoginAnimationPlayPolicy）"与"播放（XLoginAnimationPlayer）"等组件串起来。
-- 业务编排与组件间关系都集中在此：读配置、决定播放模式、场景切换与布局、驱动播放、
-- 勾选框的展示与回存、开场期间的交互门控。各组件只做自己的事，关系由本类管理。
local XLoginAnimationConfig = require("XUi/XUiLogin/XLoginAnimationConfig")
local XLoginAnimationPlayPolicy = require("XUi/XUiLogin/XLoginAnimationPlayPolicy")
local XLoginAnimationPlayer = require("XUi/XUiLogin/XLoginAnimationPlayer")
local XVersionUtil = require("XCommon/XVersionUtil")

---@class XLoginAnimationController
local XLoginAnimationController = XClass(nil, "XLoginAnimationController")

local function Trace(...)
    if XMain.IsDebug then
        local parts = {...}
        for i = 1, #parts do
            parts[i] = tostring(parts[i])
        end
        XLog.Debug("[登录动态漫][驱动] " .. table.concat(parts))
    end
end

-- 登录 UI 入场动画节点名，B 段显示 UI 时播放。
-- 放 UiLogin/Animation/AnimLoginEnable：Animation 常驻激活，必须关掉 Play On Awake，
--   否则面板一打开（A 段、UI 还藏着）就白播一遍；关掉后由这里在 B 段播。
-- 放 PanelLogin 下并开 Play On Awake：节点激活即自动播（正好是 B 段），这种放置
--   不会注册进 XUi 的 Animation 表，下面按 Animation/ 查找会落空，也就不会重复播。
local UI_ENTER_ANIM_NAME = "AnimLoginEnable"

-- 登录 BGM 由 UiLogin 根上的 XPlayMusic 起播，而曲目登记到 XAudioManager.CurrentMusicAudioInfo1 是
-- C# 播放协程里做的（冷启动要等 Acb 加载，实测约 1.6s），面板 OnEnable 当帧看不到；
-- 用短轮询等它出现，再谈停播/重播。轮询次数设上限，避免组件异常时一直空转。
XLoginAnimationController.BGM_RESOLVE_POLL_MS = 50
XLoginAnimationController.BGM_RESOLVE_MAX_POLLS = 100

---@param owner XUiLogin 宿主登录界面
function XLoginAnimationController:Ctor(owner)
    self._Owner = owner
    self._Policy = XLoginAnimationPlayPolicy.New()

    -- 组合根：读配置并显式注入播放器（播放器不读配置、不认识宿主）
    self._Config = XLoginAnimationConfig.New()
    Trace("配置=", self._Config:Describe())
    -- owner.VideoPlayerFG 是 UiObject 反射拿到的 RawImage；真 player 要 GetComp 取同节点 XVideoPlayerUGUI
    self._Player = XLoginAnimationPlayer.New(owner.PanelSpine, self._Config, owner.VideoPlayerFG:GetComponent(typeof(CS.XVideoPlayerUGUI)))
    self:_BindPlayerLoopStarted(self._Player)

    self._IsBlockingInput = false -- 开场动画期间是否屏蔽交互
    self._ShouldShowSkipButton = false
    self._SkipButtonInitialized = false
    self._HasEnteredLoop = false
    self._BgmCueId = 0 -- 登录 BGM 曲目（0=未取到），B 段起播时从头重播用
    self._IsBgmSyncPending = false -- 是否等 B 段起播来重播 BGM
    self._IsBgmPlayPending = false -- B 段已起播、在等曲目登记后补播
    self._BgmResolvePollCount = nil -- 轮询等曲目登记的已轮次数（nil=没在轮询）
end

-- 宿主 OnStart 调用：判断播放模式、切换场景并驱动播放
function XLoginAnimationController:Start()
    local owner = self._Owner
    local isHideFunction = XUiManager.IsHideFunc
    local playMode, _, reason = self._Policy:Resolve(XVersionUtil.GetDocumentVersion(), isHideFunction)
    local playFull = (playMode == XLoginAnimationPlayPolicy.PlayMode.Full)
    -- 旧流程 / 提审屏蔽 / 远端强制跳过时不展示跳过按钮
    local isForceSkip = (reason == XLoginAnimationPlayPolicy.Reason.ForceSkipStartAnim)
    self._ShouldShowSkipButton = (not XLoginAnimationPlayPolicy.IsUseLegacy()) and not isHideFunction and not isForceSkip
    Trace(
        "Start：",
        XLoginAnimationPlayPolicy.DescribeLastDecision(),
        " | 模式=",
        playFull and "Full" or "LoopOnly",
        " shouldShowButton=",
        tostring(self._ShouldShowSkipButton)
    )

    -- 登录 BGM 由 UiLogin 根上的 XPlayMusic 在面板 OnEnable 起播。走 A 段时它会被视频静音但进度照走，
    -- 到 B 段已播到曲目中段，所以这里先停掉，等 B 段真正起播再从曲目头重播（见 _OnLoopMediaStarted）。
    -- 不走 A 段（仅循环/跳过）时 B 段与面板同帧起播，BGM 本就在第 0 秒，不动。
    if playFull and self._Config:HasStartResource() then
        self:_PrepareBgmSync()
    end

    -- 场景切换：隐藏背景、显示并定位 spine 容器；跳过按钮先隐藏
    owner.BackGround.gameObject:SetActiveEx(false)
    owner.PanelSpine.gameObject:SetActiveEx(true)
    self:_ApplyScreenOffset(owner.PanelSpine)
    self:_HideSkipButton()
    -- 开场（Enable）动画期间隐藏登录交互区 PanelLogin 与 Logo，进入循环再显示
    if owner.PanelLogin then
        owner.PanelLogin.gameObject:SetActiveEx(false)
    end
    if owner.ImgLogo then
        owner.ImgLogo.gameObject:SetActiveEx(false)
    end

    -- VideoPlayerFG 常驻激活，只靠 Stop 隐藏（CriWare 无帧时会自己关掉 RawImage）：
    -- 让组件的 Awake/Start 在面板打开时一次跑完，之后每次 Play 都晚于 Start，
    -- 运行期设的 player:Loop() 才不会被 CriWare 的 SetDataToPlayer 用 prefab 序列化值覆盖。
    -- 切 GameObject 激活会踩 OnDisable(player.Pause(true)) 的记账，把 player 留在僵尸态。
    -- RawImage 先关渲染，等 CriWare 有帧自己打开，避免首帧白块。
    local videoPlayerFG = owner.VideoPlayerFG
    if videoPlayerFG and not XTool.UObjIsNil(videoPlayerFG) then
        local videoPlayerComp = videoPlayerFG:GetComponent(typeof(CS.XVideoPlayerUGUI))
        if videoPlayerComp then
            -- 常驻激活后组件的 AsyncPlay 会因 prefab 上的 PlayOnAwake=true 自动 Play 一次（此时还没有片源，
            -- 会报 "[CRIWARE] Movie data was not set"）；播放统一由 XLoginAnimationPlayer 显式驱动。
            videoPlayerComp.PlayOnAwake = false
        end
        videoPlayerFG.enabled = false
        videoPlayerFG.gameObject:SetActiveEx(true)
    end

    -- 驱动播放：开场期间屏蔽交互，进入循环时放行并展示勾选框
    self._IsBlockingInput = self._Player:Play(playFull, function()
        self:_OnEnterLoop()
    end)
    -- 仅循环 / 无开场（不屏蔽交互）时，spine 可能不触发进入循环回调，这里直接展示按钮兜底
    if not self._IsBlockingInput then
        self:_OnEnterLoop()
    end
end

-- 开场动画期间是否应屏蔽界面交互
---@return boolean
function XLoginAnimationController:IsBlockingInput()
    return self._IsBlockingInput
end

-- 进入循环动画：放行交互，按需展示跳过按钮
function XLoginAnimationController:_OnEnterLoop()
    if self._HasEnteredLoop then
        return
    end
    self._HasEnteredLoop = true
    self._IsBlockingInput = false
    Trace("进入循环（放行交互）；shouldShowButton=", tostring(self._ShouldShowSkipButton))
    -- 播完第一遍：若用户未表达过"要播放视频"，自动勾选跳过（下次登录起 LoopOnly）。
    -- 与用户手动勾选区分：用户手动取消勾选会置 UserOptedPlayVideo=true，此处即被抑制，不再自动勾选。
    if self._ShouldShowSkipButton and not self._Policy:GetUserOptedPlayVideo() then
        self._Policy:SetIsSkip(true)
    end
    -- Loop 阶段恢复显示开场期间隐藏的 PanelLogin 与 Logo
    local owner = self._Owner
    if owner.PanelLogin then
        owner.PanelLogin.gameObject:SetActiveEx(true)
    end
    if owner.ImgLogo then
        owner.ImgLogo.gameObject:SetActiveEx(true)
    end
    -- 节点先激活再播：Timeline 绑定的节点不激活时不会评估，动画等于白播
    self:_PlayUiEnterAnim()
    if self._ShouldShowSkipButton then
        self:_ShowSkipButton()
    end
end

-- 绑定"B 段媒体真正起播"回调；重播会重建播放器，两处都走这里
---@param player XLoginAnimationPlayer
function XLoginAnimationController:_BindPlayerLoopStarted(player)
    player.OnLoopStarted = function(isLoopStarted)
        self:_OnLoopMediaStarted(isLoopStarted)
    end
end

-- 取 XPlayMusic 本次选中的曲目（含时间窗选曲，不在 Lua 重复实现 C# 的选择规则）。
-- 只认组件曲目表里存在的 cue，避免把别的系统正在播的 BGM 当成登录 BGM。
---@return number 0=没取到
function XLoginAnimationController:_ResolveBgmCueId()
    local playMusic = self._Owner.Transform:GetComponent(typeof(CS.XPlayMusic))
    if not playMusic then
        return 0
    end
    local currentMusic = CS.XAudioManager.CurrentMusicAudioInfo1
    if not currentMusic then
        return 0
    end
    local cueId = currentMusic.CueId
    for i = 0, playMusic.Music.Count - 1 do
        if playMusic.Music[i].CueId == cueId then
            return cueId
        end
    end
    return 0
end

-- 停止提前起播的登录 BGM 并记下曲目：等 B 段起播时从头重播，两段时间轴对齐
function XLoginAnimationController:_PrepareBgmSync()
    self._IsBgmSyncPending = true
    self._IsBgmPlayPending = false
    self:_StopPollBgmResolve()
    self._BgmCueId = self:_ResolveBgmCueId()
    if self._BgmCueId ~= 0 then
        self:_StopEarlyBgm()
        return
    end
    self:_StartPollBgmResolve()
end

function XLoginAnimationController:_StartPollBgmResolve()
    self._BgmResolvePollCount = 0
    XScheduleManagerPro.ScheduleForever(self._OnPollBgmResolve, self, XLoginAnimationController.BGM_RESOLVE_POLL_MS)
end

-- 轮询等登录 BGM 登记到 CurrentMusicAudioInfo1：停播或补播都等它出现再动手
function XLoginAnimationController:_OnPollBgmResolve()
    if not self._BgmResolvePollCount then
        return
    end
    self._BgmCueId = self:_ResolveBgmCueId()
    if self._BgmCueId ~= 0 then
        self:_StopPollBgmResolve()
        if self._IsBgmPlayPending then
            self._IsBgmPlayPending = false
            self:_PlayBgmFromStart()
        else
            self:_StopEarlyBgm()
        end
        return
    end
    self._BgmResolvePollCount = self._BgmResolvePollCount + 1
    if self._BgmResolvePollCount >= XLoginAnimationController.BGM_RESOLVE_MAX_POLLS then
        self:_StopPollBgmResolve()
        if self._IsBgmPlayPending then
            XLog.Error("[登录动态漫][BGM] B 段已起播但登录 BGM 曲目始终未登记，登录界面无 BGM")
        else
            Trace("登录 BGM 曲目超时未登记，放弃提前停播")
        end
    end
end

function XLoginAnimationController:_StopPollBgmResolve()
    if not self._BgmResolvePollCount then
        return
    end
    self._BgmResolvePollCount = nil
    XScheduleManagerPro.UnSchedule(self._OnPollBgmResolve, self)
end

function XLoginAnimationController:_StopEarlyBgm()
    CS.XAudioManager.StopMusic()
    XLog.Debug("[登录动态漫][BGM] 停掉提前起播的登录 BGM，等 B 段起播从头播 cueId=" .. tostring(self._BgmCueId))
end

function XLoginAnimationController:_PlayBgmFromStart()
    CS.XAudioManager.PlayMusic(self._BgmCueId, true)
    XLog.Debug("[登录动态漫][BGM] BGM 从曲目头重播 cueId=" .. tostring(self._BgmCueId))
end

-- B 段媒体真正起播（含重播）：BGM 从曲目头重播，与 B 段同一刻起跑
---@param isLoopStarted boolean B 段资源是否真的播起来了
function XLoginAnimationController:_OnLoopMediaStarted(isLoopStarted)
    if not self._IsBgmSyncPending then
        return
    end
    self._IsBgmSyncPending = false
    if self._BgmCueId == 0 then
        self._BgmCueId = self:_ResolveBgmCueId()
    end
    if self._BgmCueId == 0 then
        -- 曲目登记晚于 B 段起播（A 段起播失败等极端情况）：交给轮询继续等，登记后立刻补播
        self._IsBgmPlayPending = true
        self:_StartPollBgmResolve()
        return
    end
    self:_StopPollBgmResolve()
    self:_PlayBgmFromStart()
    XLog.Debug("[登录动态漫][BGM] B 段起播 loopStarted=" .. tostring(isLoopStarted))
end

-- B 段显示 UI 时播放入场动画。美术没挂该节点时静默跳过（可选资源，未配置属合法空态）
function XLoginAnimationController:_PlayUiEnterAnim()
    local owner = self._Owner
    if XTool.UObjIsNil(owner.Transform) then
        return
    end
    local animNode = owner.Transform:Find("Animation/" .. UI_ENTER_ANIM_NAME)
    if not animNode then
        XLog.Debug("[登录动态漫] 未找到入场动画节点 Animation/" .. UI_ENTER_ANIM_NAME .. "，跳过代码播放")
        return
    end
    XLog.Debug(string.format(
        "[登录动态漫] 播放入场动画 %s（节点=%s active=%s）",
        UI_ENTER_ANIM_NAME,
        animNode.name,
        tostring(animNode.gameObject.activeInHierarchy)
    ))
    owner:PlayAnimation(UI_ENTER_ANIM_NAME, function(state)
        XLog.Debug("[登录动态漫] 入场动画结束 " .. UI_ENTER_ANIM_NAME .. " state=" .. tostring(state))
    end)
end

-- 初始化跳过按钮（复用 prefab 上的 BtnVideoShield，自动绑定，和 BtnServer 等一致）。
-- 用户交互走按钮点击：点击切换跳过状态并回存判断类；视觉用 ButtonState 反映勾选。
function XLoginAnimationController:_InitSkipButton()
    if self._SkipButtonInitialized then
        return
    end
    local button = self._Owner.BtnVideoShield
    if not button or XTool.UObjIsNil(button) then
        return
    end
    self._Owner:RegisterClickEvent(button, function()
        local newSkip = not self._Policy:GetIsSkip()
        self._Policy:SetIsSkip(newSkip)
        if not newSkip then
            -- 用户主动要播放视频（取消跳过勾选）：置 UserOptedPlayVideo=true，后续播完第一遍不再自动勾选，
            -- 直到新版本首次登录由 Policy.Resolve 重置。
            self._Policy:SetUserOptedPlayVideo(true)
        end
        self:_RefreshSkipButtonState()
    end)
    self._SkipButtonInitialized = true
end

-- 按当前跳过状态刷新按钮视觉：已勾选跳过 = Select，否则 Normal
function XLoginAnimationController:_RefreshSkipButtonState()
    local button = self._Owner.BtnVideoShield
    if button and not XTool.UObjIsNil(button) then
        button.ButtonState = self._Policy:GetIsSkip() and CS.UiButtonState.Select or CS.UiButtonState.Normal
    end
end

function XLoginAnimationController:_HideSkipButton()
    local button = self._Owner.BtnVideoShield
    if button and not XTool.UObjIsNil(button) then
        button.gameObject:SetActiveEx(false)
    end
end

function XLoginAnimationController:_ShowSkipButton()
    self:_InitSkipButton()
    local button = self._Owner.BtnVideoShield
    if not button or XTool.UObjIsNil(button) then
        if XMain.IsDebug then
            XLog.Debug(
                "[登录动态漫] 未找到 BtnVideoShield，跳过按钮无法显示（检查 prefab 节点名与自动绑定）"
            )
        end
        return
    end
    button.gameObject:SetActiveEx(true)
    self:_RefreshSkipButtonState()
    Trace("已显示 BtnVideoShield（isSkip=", tostring(self._Policy:GetIsSkip()), "）")
end

-- 不同分辨率下的 spine 容器偏移（美术要求）。
-- 注意：ratioKey 沿用历史口径 ratio - ratio % 0.1^2（截断到两位小数），用于拼接既有配置 key，勿改以保持兼容。
function XLoginAnimationController:_ApplyScreenOffset(rectTransform)
    local screen = CS.UnityEngine.Screen
    local ratio = screen.width / screen.height
    local ratioKey = ratio - ratio % 0.1 ^ 2
    local verticalOffset = 0
    local horizontalOffset = 0
    local verticalConfigKey = "UiLoginScreenOffect_V_" .. ratioKey
    local horizontalConfigKey = "UiLoginScreenOffect_H_" .. ratioKey
    if CS.XGame.ClientConfig:TryGetInt(verticalConfigKey, false) then
        verticalOffset = CS.XGame.ClientConfig:GetInt(verticalConfigKey)
    end
    if CS.XGame.ClientConfig:TryGetInt(horizontalConfigKey, false) then
        horizontalOffset = CS.XGame.ClientConfig:GetInt(horizontalConfigKey)
    end
    rectTransform.offsetMin = Vector2(horizontalOffset, verticalOffset)
    rectTransform.offsetMax = Vector2(horizontalOffset, verticalOffset)
end

-- 销毁：断开所有内部引用，释放子组件。
-- 调用后实例不可再用；宿主 OnDisable 调用后置 self.AnimationController = nil。
function XLoginAnimationController:Dispose()
    self:_StopPollBgmResolve()
    if self._Player then
        self._Player:Dispose()
    end
    self._Player = nil
    self._Policy = nil
    self._Config = nil
    self._Owner = nil
    self._IsBlockingInput = false
    self._ShouldShowSkipButton = false
    self._SkipButtonInitialized = false
    self._HasEnteredLoop = false
    self._BgmCueId = 0
    self._IsBgmSyncPending = false
    self._IsBgmPlayPending = false
    self._BgmResolvePollCount = nil
end

return XLoginAnimationController
