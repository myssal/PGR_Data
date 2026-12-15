-- 登录动态漫播放器：只做资源播放（开屏→过渡→循环 / 仅循环）。
-- 不读配置、不管勾选框、不管交互门控、不管布局——这些由驱动（XLoginAnimationController）负责。
-- 视频播放复用项目现有 XVideoPlayerUGUI：XLuaVideoManager.LoadVideoPlayerUguiWithPrefab + SetInfoByVideoId。
local XLoginAnimationConfig = require("XUi/XUiLogin/XLoginAnimationConfig")

---@class XLoginAnimationPlayer
local XLoginAnimationPlayer = XClass(nil, "XLoginAnimationPlayer")

local ResourceType = XLoginAnimationConfig.ResourceType

-- 开屏到循环的时间基准用"视频实际播放时间"轮询：50ms 粒度足够（开屏视频的淡出段约 1s）
XLoginAnimationPlayer.START_TIME_POLL_MS = 50
-- 视频迟迟不出帧（启动失败）时的兜底宽限，超过就按配置时间强行切循环，不让登录卡在开屏段
XLoginAnimationPlayer.START_TIME_FALLBACK_SEC = 2

local function Trace(...)
    if XMain.IsDebug then
        local parts = {...}
        for i = 1, #parts do
            parts[i] = tostring(parts[i])
        end
        XLog.Debug("[登录动态漫][播放] " .. table.concat(parts))
    end
end

local function IsSameResourcePath(leftResource, rightResource)
    return leftResource.Type == rightResource.Type and leftResource.Path == rightResource.Path
end

---@param videoPlayer XVideoPlayerUGUI
---@param videoId number
---@param isLoop boolean
---@param onEnded fun()|nil
---@return boolean
function XLoginAnimationPlayer:_PlayVideoById(videoPlayer, videoId, isLoop, onEnded)
    if not videoPlayer or XTool.UObjIsNil(videoPlayer) then
        XLog.Error("[登录动态漫] 创建 XVideoPlayerUGUI 失败，videoId=" .. tostring(videoId))
        return false
    end

    videoPlayer.gameObject:SetActiveEx(true)
    -- FG 是 prefab 预挂共用节点，播完不销毁（由调用方隐藏/复用）；其余 LoadPrefab 来的按原逻辑销毁
    videoPlayer.DestroyOnPlayEnd = (not isLoop) and (videoPlayer ~= self._VideoPlayerFG)
    videoPlayer.ActionEnded = function()
        Trace("视频播放结束 videoId=", videoId)
        if onEnded then
            onEnded()
        end
    end
    videoPlayer.ActionError = function()
        XLog.Error("[登录动态漫] 视频播放错误，videoId=" .. tostring(videoId))
        if onEnded then
            onEnded()
        end
    end
    -- CriManaMovieMaterial.loop 是 Inspector 初始值：MonoBehaviour.Start() 之后写入会报
    -- "[CRIWARE] loop property can not be changed" 且不生效（预挂的 VideoPlayerFG 必踩）；
    -- 运行期改循环走 native 的 Player.Loop()
    videoPlayer.VideoPlayerInst.player:Loop(isLoop and true or false)

    if not videoPlayer:SetInfoByVideoId(videoId) then
        XLog.Error("[登录动态漫] 视频配置不可用，videoId=" .. tostring(videoId))
        self:_DestroyVideoPlayer(videoPlayer)
        return false
    end

    Trace("开始播放视频 videoId=", videoId, " isLoop=", tostring(isLoop))
    videoPlayer:Play()
    -- CriWare 在组件 Start() 的 SetDataToPlayer() 里会用 prefab 序列化的 player.Loop(_loop) 覆盖运行期设置，
    -- 而 VideoPlayerFG 的 _loop 是 true（IsLooping 挂在 prefab 上）。组件 Start 晚于这里时，
    -- 下一帧再压一次，保证开屏视频不循环、循环视频循环。
    XScheduleManagerPro.ScheduleNextFrame(XLoginAnimationPlayer.ApplyVideoLoop,
        XLoginAnimationPlayer.NewApplyLoopContext(videoPlayer, isLoop))
    return true
end

-- 下一帧把运行期的循环标记重新压一次。Pro 的回调要求稳定函数引用（不用闭包），
-- 上下文由 handlerObj 携带：{ VideoPlayer: XVideoPlayerUGUI, IsLoop: boolean }
---@class XLoginAnimationPlayerApplyLoopContext
---@field VideoPlayer XVideoPlayerUGUI
---@field IsLoop boolean

---@param videoPlayer XVideoPlayerUGUI
---@param isLoop boolean
---@return XLoginAnimationPlayerApplyLoopContext
function XLoginAnimationPlayer.NewApplyLoopContext(videoPlayer, isLoop)
    return { VideoPlayer = videoPlayer, IsLoop = isLoop }
end

---@param context XLoginAnimationPlayerApplyLoopContext
function XLoginAnimationPlayer.ApplyVideoLoop(context)
    local videoPlayer = context.VideoPlayer
    if XTool.UObjIsNil(videoPlayer) then
        return
    end
    videoPlayer.VideoPlayerInst.player:Loop(context.IsLoop and true or false)
end

---@param panelSpine any spine / 视频容器节点（支持 LoadPrefab）
---@param config XLoginAnimationConfig
---@param videoPlayerFG XVideoPlayerUGUI|nil prefab 预挂的共用开屏视频播放器（不走 ClientConfig 的 VideoPlayerUguiPrefabUrl）
function XLoginAnimationPlayer:Ctor(panelSpine, config, videoPlayerFG)
    self._PanelSpine = panelSpine
    self._Config = config
    self._VideoPlayerFG = videoPlayerFG
    self._StartVideoPlayer = nil
    self._LoopVideoPlayer = nil
    self._StartSpineGameObject = nil
    self._LoopSpineGameObject = nil
    self._HasEnteredLoop = false
    self._IsLoopResourceStarted = false
    self._IsReuseStartSpineForLoop = false
    self._StartTimeCallback = nil
    -- B 段资源真正起播时的回调（驱动用它把 BGM 拉到同一时刻），由驱动在实例化后绑定
    self.OnLoopStarted = nil

    -- 开屏/循环按资源类型分发，分支收拢在此；编排层（Play/CallLoop/_EnterLoop）不做类型判断
    -- 开屏闭包必须 return isStarted，否则 Play 返回 nil → 驱动误判"不屏蔽交互"立即放行 _OnEnterLoop 显示 UI
    self._StartHandlers = {
        [ResourceType.Video] = function(onEnterLoop) return self:_PlayStartVideo(onEnterLoop) end,
        [ResourceType.Spine] = function(onEnterLoop) return self:_PlayStartSpine(onEnterLoop) end,
    }
    self._LoopHandlers = {
        [ResourceType.Video] = function() return self:_PlayLoopVideo() end,
        [ResourceType.Spine] = function() return self:_PlayLoopSpine() end,
    }
end

-- 播放。playFull=true 播放开屏+过渡+循环；false 仅播放循环。
-- 进入循环动画时回调 onEnterLoop（只触发一次）。
-- 返回本次是否真的在播放开屏动画（供驱动决定开屏期间是否屏蔽交互）。
---@param playFull boolean
---@param onEnterLoop fun()
---@return boolean isPlayingOpening
function XLoginAnimationPlayer:Play(playFull, onEnterLoop)
    self._HasEnteredLoop = false
    self._IsLoopResourceStarted = false
    self._IsReuseStartSpineForLoop = false
    -- 重新 Play 前反注册旧的开屏过渡定时器，避免覆盖 id 导致旧定时器泄漏
    self:_StopStartSchedule()
    Trace("Play 开始 playFull=", tostring(playFull), " config=", self._Config:Describe())

    if playFull and self._Config:HasStartResource() then
        return self._StartHandlers[self._Config.StartResource.Type](onEnterLoop)
    end

    self:_EnterLoop(onEnterLoop)
    return false
end

function XLoginAnimationPlayer:_GetStartVideoPlayer()
    if self._StartVideoPlayer and not XTool.UObjIsNil(self._StartVideoPlayer) then
        return self._StartVideoPlayer
    end

    -- 开屏视频用 prefab 预挂的共用 FG，不走 ClientConfig 的 VideoPlayerUguiPrefabUrl
    self._StartVideoPlayer = self._VideoPlayerFG
    return self._StartVideoPlayer
end

function XLoginAnimationPlayer:_GetLoopVideoPlayer()
    if self._LoopVideoPlayer and not XTool.UObjIsNil(self._LoopVideoPlayer) then
        return self._LoopVideoPlayer
    end

    -- 循环视频用独立 player（非 FG），走 ClientConfig 的 VideoPlayerUguiPrefabUrl；与开屏 FG 分离避免 applyTargetAlpha 串扰
    self._LoopVideoPlayer = XLuaVideoManager.LoadVideoPlayerUguiWithPrefab(self._PanelSpine.transform)
    return self._LoopVideoPlayer
end

function XLoginAnimationPlayer:_PlayStartVideo(onEnterLoop)
    local videoId = self._Config.StartResource.VideoId
    local videoPlayer = self:_GetStartVideoPlayer()
    local startTransitionTime = self._Config.StartTransitionTime
    local loopStartTime = self._Config.LoopStartTime

    -- 开屏视频自然结束只隐藏自己（loop 由 LoopStartTime / T1 / 兜底触发）
    local isStartVideoEnded = false
    local function OnStartVideoEnded()
        isStartVideoEnded = true
        self:_HideVideoPlayer(self._StartVideoPlayer, false)
        self._StartVideoPlayer = nil
    end

    local isStarted
    if startTransitionTime then
        -- T1：到点切过渡（隐藏 start + 进 loop）
        isStarted = self:_PlayVideoById(videoPlayer, videoId, false, OnStartVideoEnded)
        if isStarted then
            -- 用视频实际播放时间做基准；到点前关面板要能反注册，见 _StopStartSchedule
            self:_ScheduleByVideoTime(videoPlayer, startTransitionTime, function()
                return isStartVideoEnded
            end, function()
                OnStartVideoEnded()
                self:_EnterLoop(onEnterLoop)
            end)
        end
    elseif loopStartTime then
        -- LoopStartTime：到点播 loop，start 不停（自然结束才隐藏自己，与 loop 叠加）
        -- UI 等 start 自然结束才出（onEnded 里调 onEnterLoop）；起 loop 时 releaseUi=false 不出 UI
        isStarted = self:_PlayVideoById(videoPlayer, videoId, false, function()
            OnStartVideoEnded()
            if onEnterLoop then onEnterLoop() end
        end)
        if isStarted then
            self:_ScheduleByVideoTime(videoPlayer, loopStartTime, function()
                return isStartVideoEnded
            end, function()
                self:_EnterLoop(onEnterLoop, false)
            end)
        end
    else
        -- fallback：ActionEnded 触发过渡衔接（spine 走 Complete，video 走 ActionEnded）
        isStarted = self:_PlayVideoById(videoPlayer, videoId, false, function()
            OnStartVideoEnded()
            self:_EnterLoop(onEnterLoop)
        end)
    end

    if not isStarted then
        self._StartVideoPlayer = nil
        self:_EnterLoop(onEnterLoop)
    end

    return isStarted
end

-- 按"视频实际播放时间"到点执行。CriWare 从 Play 调用到真正出帧有启动延迟（实测约 0.2s，首次/冷缓存更大），
-- 用 Play 调用时刻当基准会让循环段比配置时间早起（开屏视频还没开始淡出就露出来了）。
-- isDone 用来在视频提前播完（PlayEnd）时立即触发，避免等到兜底时间。
-- 兜底：视频迟迟没出帧时最多多等 START_TIME_FALLBACK_SEC 秒就继续，不卡在开屏段。
---@param videoPlayer XVideoPlayerUGUI
---@param targetTimeSec number
---@param isDone fun():boolean
---@param callback fun()
function XLoginAnimationPlayer:_ScheduleByVideoTime(videoPlayer, targetTimeSec, isDone, callback)
    self:_StopStartSchedule()
    self._StartTimeVideoPlayer = videoPlayer
    self._StartTimeTargetSec = targetTimeSec
    self._StartTimeIsDone = isDone
    self._StartTimeCallback = callback
    self._StartTimeWallMs = XLuaTime.time * XScheduleManagerPro.SECOND
    -- 以 (稳定的方法引用, self) 为键注册，取消不用记 id；第一次在 interval 后触发
    XScheduleManagerPro.ScheduleForever(XLoginAnimationPlayer.PollStartVideoTime, self,
        XLoginAnimationPlayer.START_TIME_POLL_MS)
end

-- 开屏过渡轮询：按视频实际播放时间判断是否到点（handler 由 Pro 调用，首参即 handlerObj=self）
function XLoginAnimationPlayer:PollStartVideoTime()
    local videoPlayer = self._StartTimeVideoPlayer
    if not XTool.UObjIsNil(videoPlayer) then
        local elapsedSec = (XLuaTime.time * XScheduleManagerPro.SECOND - self._StartTimeWallMs)
            / XScheduleManagerPro.SECOND
        local isReached = videoPlayer:GetCurrentTime() >= self._StartTimeTargetSec
        if not isReached and self._StartTimeIsDone then
            isReached = self._StartTimeIsDone()
        end
        if not isReached then
            isReached = elapsedSec >= self._StartTimeTargetSec + XLoginAnimationPlayer.START_TIME_FALLBACK_SEC
        end
        if not isReached then
            return
        end
    end

    local callback = self._StartTimeCallback
    self:_StopStartSchedule()
    if callback then
        callback()
    end
end

-- 反注册开屏过渡轮询器（Pro 定时器的键是 handler + handlerObj，关闭/重播前必须调）
function XLoginAnimationPlayer:_StopStartSchedule()
    if not self._StartTimeCallback then
        return
    end
    self._StartTimeCallback = nil
    self._StartTimeIsDone = nil
    self._StartTimeVideoPlayer = nil
    XScheduleManagerPro.UnSchedule(XLoginAnimationPlayer.PollStartVideoTime, self)
end

function XLoginAnimationPlayer:_PlayStartSpine(onEnterLoop)
    if IsSameResourcePath(self._Config.StartResource, self._Config.LoopResource) then
        return self:_PlayStartAndLoopSpine(onEnterLoop)
    end

    local startName = self._Config.StartAnimationName
    if not startName then
        XLog.Error("[登录动态漫] 配置了开屏 Spine 路径但未配置 UiLoginSpineStartAnim，将直接进入循环。")
        self:_EnterLoop(onEnterLoop)
        return false
    end

    self._StartSpineGameObject = self._PanelSpine:LoadPrefab(self._Config.StartResource.Path)
    local spineObjects = self:_CollectSpineObjects(self._StartSpineGameObject)
    Trace("加载开屏 spine 完成，SkeletonAnimation 数量=", #spineObjects)

    local hasStarted = false
    for _, spineObject in ipairs(spineObjects) do
        if self:_PlayStartSpineObject(spineObject, startName, function()
            self:_HideStartSpine()
            self:_EnterLoop(onEnterLoop)
        end) then
            hasStarted = true
        end
    end

    if not hasStarted then
        XLog.Error("[登录动态漫] 开屏 Spine 未找到动画 '" .. tostring(startName) .. "'，将直接进入循环。")
        self:_HideStartSpine()
        self:_EnterLoop(onEnterLoop)
    end

    return hasStarted
end

-- 开屏与循环共用同一个 Spine prefab 时，沿用旧逻辑：同一批 SkeletonAnimation 播开屏，Complete 后切循环，避免重复加载两份 Spine。
function XLoginAnimationPlayer:_PlayStartAndLoopSpine(onEnterLoop)
    local startName = self._Config.StartAnimationName
    local loopName = self._Config.LoopAnimationName
    if not startName and not loopName then
        XLog.Error("[登录动态漫] 开屏/循环 Spine 动画名均为空，将只显示普通登录 UI。")
        self:_EnterLoop(onEnterLoop)
        return false
    end

    self._IsReuseStartSpineForLoop = true
    self._StartSpineGameObject = self._PanelSpine:LoadPrefab(self._Config.StartResource.Path)
    local spineObjects = self:_CollectSpineObjects(self._StartSpineGameObject)
    Trace("加载共用 spine 完成，SkeletonAnimation 数量=", #spineObjects)

    local hasStarted = false
    local hasLoop = false
    for _, spineObject in ipairs(spineObjects) do
        local isStarted, isLoopStarted = self:_PlayStartAndLoopSpineObject(spineObject, startName, loopName, function()
            self:_EnterLoop(onEnterLoop)
        end)
        hasStarted = hasStarted or isStarted
        hasLoop = hasLoop or isLoopStarted
    end

    if hasLoop then
        self._IsLoopResourceStarted = true
    end

    if hasStarted then
        return true
    end

    if not hasLoop then
        XLog.Error("[登录动态漫] 共用 Spine 未找到开屏/循环动画，startAnim="
            .. tostring(startName) .. " loopAnim=" .. tostring(loopName) .. "。")
    end
    self:_EnterLoop(onEnterLoop)
    return false
end

function XLoginAnimationPlayer:_PlayStartSpineObject(spineObject, animationName, onComplete)
    if XTool.UObjIsNil(spineObject) then
        return false
    end

    local hasAnimation = spineObject.skeletonDataAsset:GetSkeletonData(false):FindAnimation(animationName)
    if not hasAnimation then
        return false
    end

    local callback
    callback = function(track)
        if track.Animation.Name == animationName then
            spineObject.AnimationState:Complete("-", callback)
            if onComplete then
                onComplete()
            end
        end
    end
    spineObject.AnimationState:Complete("+", callback)
    spineObject.AnimationState:SetAnimation(0, animationName, false)
    return true
end

---@return boolean isStarted, boolean isLoopStarted
function XLoginAnimationPlayer:_PlayStartAndLoopSpineObject(spineObject, startName, loopName, onComplete)
    if XTool.UObjIsNil(spineObject) then
        return false, false
    end

    local skeletonData = spineObject.skeletonDataAsset:GetSkeletonData(false)
    local hasStart = startName and skeletonData:FindAnimation(startName)
    local hasLoop = loopName and skeletonData:FindAnimation(loopName)
    Trace(
        "对象动画检测 start=", tostring(startName),
        "(found=", tostring(hasStart and true or false),
        ") loop=", tostring(loopName),
        "(found=", tostring(hasLoop and true or false), ")"
    )

    if hasStart then
        local callback
        callback = function(track)
            if track.Animation.Name == startName then
                spineObject.AnimationState:Complete("-", callback)
                if hasLoop then
                    spineObject.AnimationState:SetAnimation(0, loopName, true)
                end
                if onComplete then
                    onComplete()
                end
            end
        end
        spineObject.AnimationState:Complete("+", callback)
        spineObject.AnimationState:SetAnimation(0, startName, false)
        return true, hasLoop and true or false
    end

    if hasLoop then
        spineObject.AnimationState:SetAnimation(0, loopName, true)
        return false, true
    end

    return false, false
end

-- releaseUi=false：只起 loop 不出 UI（LoopStartTime 模式：loop 在 start 期间起，UI 等 start 结束才出）。
-- 默认 true：loop + 出 UI（fallback/T1/spine start 结束即出；LoopOnly 直接出，skip 走 Controller if-not-blocking 兜底）。
function XLoginAnimationPlayer:_EnterLoop(onEnterLoop, releaseUi)
    if self._HasEnteredLoop then
        return
    end
    self._HasEnteredLoop = true

    local isLoopStarted = self:CallLoop()
    -- 先回调再放行 UI：B 段媒体与 BGM 要从同一刻起跑，UI 的显隐只跟媒体无关
    if self.OnLoopStarted then
        self.OnLoopStarted(isLoopStarted)
    end

    if releaseUi ~= false and onEnterLoop then
        Trace("进入循环动画，触发 onEnterLoop")
        onEnterLoop()
    end
end

-- 第二段 Loop 统一入口：按 LoopResource.Type 分发（资源类型分支收拢到 _LoopHandlers）
---@return boolean isLoopStarted B 段资源是否真的播起来了
function XLoginAnimationPlayer:CallLoop()
    if self._IsLoopResourceStarted then
        return true
    end

    if not self._Config:HasLoopResource() then
        XLog.Error("[登录动态漫] 未配置循环动画资源，登录界面将只显示普通 UI。")
        return false
    end

    return self._LoopHandlers[self._Config.LoopResource.Type]()
end

-- 循环视频：独立 player（非 FG）。到点即播（LoopStartTime 触发时机由 _PlayStartVideo 调度 _EnterLoop）。
---@return boolean isLoopStarted
function XLoginAnimationPlayer:_PlayLoopVideo()
    local videoId = self._Config.LoopResource.VideoId
    local videoPlayer = self:_GetLoopVideoPlayer()
    self._IsLoopResourceStarted = self:_PlayVideoById(videoPlayer, videoId, true, nil)
    if not self._IsLoopResourceStarted then
        XLog.Error("[登录动态漫] 循环视频播放失败，videoId=" .. tostring(videoId))
    end
    return self._IsLoopResourceStarted
end

---@return boolean
function XLoginAnimationPlayer:_PlayLoopSpine()
    local loopName = self._Config.LoopAnimationName
    if not loopName then
        XLog.Error("[登录动态漫] 配置了循环 Spine 路径但未配置 UiLoginSpineLoopAnim。")
        return false
    end

    self._LoopSpineGameObject = self._PanelSpine:LoadPrefab(self._Config.LoopResource.Path)
    local spineObjects = self:_CollectSpineObjects(self._LoopSpineGameObject)
    Trace("加载循环 spine 完成，SkeletonAnimation 数量=", #spineObjects)

    local hasLoop = false
    for _, spineObject in ipairs(spineObjects) do
        if self:_PlayLoopSpineObject(spineObject, loopName) then
            hasLoop = true
        end
    end

    if not hasLoop then
        XLog.Error("[登录动态漫] 循环 Spine 未找到动画 '" .. tostring(loopName) .. "'。")
    end
    -- 与 _PlayLoopVideo 对齐：handler 内部自置 _IsLoopResourceStarted，分发表闭包不接返回值
    self._IsLoopResourceStarted = hasLoop
    return hasLoop
end

function XLoginAnimationPlayer:_PlayLoopSpineObject(spineObject, animationName)
    if XTool.UObjIsNil(spineObject) then
        return false
    end

    local hasAnimation = spineObject.skeletonDataAsset:GetSkeletonData(false):FindAnimation(animationName)
    if not hasAnimation then
        return false
    end

    spineObject.AnimationState:SetAnimation(0, animationName, true)
    return true
end

function XLoginAnimationPlayer:_DestroyVideoPlayer(videoPlayer)
    if not videoPlayer or XTool.UObjIsNil(videoPlayer) then
        return
    end
    videoPlayer.ActionEnded = nil
    videoPlayer.ActionError = nil
    if videoPlayer == self._VideoPlayerFG then
        -- 共用 FG 不能销毁：Destroy 会把 prefab 上这个节点干掉，下次播就再也拿不到 player
        videoPlayer:Stop()
        return
    end
    videoPlayer.DestroyOnPlayEnd = true
    CS.UnityEngine.Object.Destroy(videoPlayer.gameObject)
end

-- 隐藏视频。FG 是 prefab 预挂的共用节点，常驻激活，只用 Stop() 隐藏
-- （useOriginalMaterial=false 时 CriWare 无帧会把 RawImage 关掉）。
-- 不能用 SetActive 切换：那样会走 CriWare 的 OnDisable(player.Pause(true)) /
-- OnEnable(按 wasPausedOnDisable 恢复) 记账，Stop 过的 player 会停在
-- "status=Playing、GetTime 不动、没有帧" 的僵尸态，表现为"视频没播出来"。
---@param videoPlayer XVideoPlayerUGUI|nil
---@param shouldDestroy boolean 是否释放（销毁节点）；FG 归 prefab 管，永不销毁
function XLoginAnimationPlayer:_HideVideoPlayer(videoPlayer, shouldDestroy)
    if not videoPlayer or XTool.UObjIsNil(videoPlayer) then
        return
    end
    videoPlayer.ActionEnded = nil
    videoPlayer.ActionError = nil
    videoPlayer:Stop()
    if shouldDestroy and videoPlayer ~= self._VideoPlayerFG then
        CS.UnityEngine.Object.Destroy(videoPlayer.gameObject)
    end
end

function XLoginAnimationPlayer:_HideStartSpine()
    if self._IsReuseStartSpineForLoop then
        return
    end
    if self._StartSpineGameObject and not XTool.UObjIsNil(self._StartSpineGameObject) then
        self._StartSpineGameObject.gameObject:SetActiveEx(false)
    end
end

-- 清掉 spine 上残留的动画 track。重新播放时若不清，SetAnimation 会按 DefaultMix
-- 从"当前相位"混合到目标动画第 0 帧，表现为画面抽动；清空后是干净地从第 0 帧开始。
-- 注意：ClearTracks 会清掉该 SkeletonAnimation 的全部 track，当前登录 spine 每个 skeleton 只有单轨。
---@param spineGameObject GameObject|nil
function XLoginAnimationPlayer:_ClearSpineTracks(spineGameObject)
    if XTool.UObjIsNil(spineGameObject) then
        return
    end
    local spineObjects = self:_CollectSpineObjects(spineGameObject)
    for i = 1, #spineObjects do
        spineObjects[i].AnimationState:ClearTracks()
    end
end

function XLoginAnimationPlayer:_CollectSpineObjects(spineGameObject)
    local objects = {}
    if XTool.UObjIsNil(spineGameObject) then
        return objects
    end
    self:_CollectSpineObjectsInChildren(spineGameObject.transform, objects)
    return objects
end

function XLoginAnimationPlayer:_CollectSpineObjectsInChildren(transform, objects)
    local spine = transform:GetComponent(typeof(CS.Spine.Unity.SkeletonAnimation))
    if not XTool.UObjIsNil(spine) then
        table.insert(objects, spine)
    end
    for i = 0, transform.childCount - 1, 1 do
        self:_CollectSpineObjectsInChildren(transform:GetChild(i), objects)
    end
end

function XLoginAnimationPlayer:Dispose()
    -- FG 是 prefab 预挂共用节点：Stop 就够（CriWare 无帧会把 RawImage 关掉），不 Destroy 也不切激活
    if self._VideoPlayerFG and not XTool.UObjIsNil(self._VideoPlayerFG) then
        self._VideoPlayerFG.ActionEnded = nil
        self._VideoPlayerFG.ActionError = nil
        self._VideoPlayerFG:Stop()
    end
    -- _StartVideoPlayer 若与 FG 同一已上面处理；否则是独立 LoadPrefab 来的，Stop+Destroy
    if self._StartVideoPlayer ~= self._VideoPlayerFG then
        self:_HideVideoPlayer(self._StartVideoPlayer, true)
    end
    -- loop 用独立 player（非 FG），Stop+Destroy
    self:_HideVideoPlayer(self._LoopVideoPlayer, true)

    -- 释放时先清掉 spine 残留 track：否则下次 SetAnimation 会从当前相位混合回第 0 帧（画面抽动）
    self:_ClearSpineTracks(self._StartSpineGameObject)
    self:_ClearSpineTracks(self._LoopSpineGameObject)

    self._StartVideoPlayer = nil
    self._LoopVideoPlayer = nil
    self._VideoPlayerFG = nil
    self._StartSpineGameObject = nil
    self._LoopSpineGameObject = nil
    self._PanelSpine = nil
    self.OnLoopStarted = nil
    self._Config = nil
    self._HasEnteredLoop = false
    self._IsLoopResourceStarted = false
    self._IsReuseStartSpineForLoop = false
    -- 反注册开屏过渡轮询器，否则闭包持有 self 到点仍触发，访问已 nil 的 _Config 会崩
    self:_StopStartSchedule()
end

return XLoginAnimationPlayer
