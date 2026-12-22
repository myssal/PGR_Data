--- 聊天界面进出场头像动画进度同步调度器
--- 每帧采样顶层进出场动画(AnimChatEnter/AnimChatOut)的播放进度, 写入已登记头像的对应动画节点。
--- 支持两种进度模式:
--- 1. 归一化比例模式(默认): 取顶层 0~1 进度按同一比例写入头像, 头像按自身时长缩放;
--- 2. 固定速度模式: 取顶层已播放时间(秒), 头像按自身时长换算进度正常流逝, 顶层结束时统一强制到末帧截断。
--- 本类独立隔离: 删除本文件并移除 XUiPanelChatContent 中的初始化与接口即可切除,
--- 切除后 Enable 回退为刷新时直接对齐入场终态(不透明), Disable 回退为逐个头像独立播放退场动画。
---@class XUiChatHeadAnimScheduler
---@field private _RootDirector UnityEngine.Playables.PlayableDirector|nil 顶层动画的播放器
---@field private _RootDuration number 顶层动画的总时长
---@field private _AnimName string|nil 头像动画节点名
---@field private _Progress number 当前归一化进度(0~1, 与具体动画时长无关)
---@field private _ElapsedTime number 当前顶层已播放时间(秒), 固定速度模式使用
---@field private _IsFixedSpeed boolean 是否固定速度模式
---@field private _PlayerHeadList XUiCommonPlayerHead[] 已登记需要同步进度的头像列表
---@field private _PlayerHeadSet table<XUiCommonPlayerHead, boolean> 已登记头像集合, 用于去重
---@field private _TimerId number|nil 每帧采样定时器ID
---@field private _OnScheduleTickHandler function 预创建的每帧采样回调
---@field private _IsActive boolean 是否处于同步阶段
local XUiChatHeadAnimScheduler = XClass(nil, "XUiChatHeadAnimScheduler")

function XUiChatHeadAnimScheduler:Ctor()
    self._RootDirector = nil
    self._RootDuration = 0
    self._AnimName = nil
    self._Progress = 0
    self._ElapsedTime = 0
    self._IsFixedSpeed = false
    self._PlayerHeadList = {}
    self._PlayerHeadSet = {}
    self._TimerId = nil
    self._OnScheduleTickHandler = handler(self, self._OnScheduleTick)
    self._IsActive = false
end

--- 开始采样顶层动画进度
---@param rootDirector UnityEngine.Playables.PlayableDirector|nil 顶层动画的播放器
---@param animName string|nil 头像动画节点名
---@param isFixedSpeed boolean|nil 是否固定速度模式; true 按顶层已播放时间推进头像动画, false/nil 按顶层 0~1 比例缩放
---@return boolean 是否成功启动
function XUiChatHeadAnimScheduler:Start(rootDirector, animName, isFixedSpeed)
    -- 先清理上次可能残留的状态, 防重复 Start
    self:Stop()

    if XTool.UObjIsNil(rootDirector) then
        return false
    end
    if string.IsNilOrEmpty(animName) then
        return false
    end
    local duration = rootDirector.duration
    if duration == nil or duration <= 0 then
        return false
    end
    -- 顶层动画未实际开始播放(如被框架跳过)时不同步, 退回头像直接对齐终态
    if rootDirector.state ~= CS.UnityEngine.Playables.PlayState.Playing then
        return false
    end

    self._RootDirector = rootDirector
    self._RootDuration = duration
    self._AnimName = animName
    self._Progress = 0
    self._ElapsedTime = 0
    self._IsFixedSpeed = isFixedSpeed == true
    self._IsActive = true
    self._TimerId = XScheduleManager.ScheduleForever(self._OnScheduleTickHandler, 0, 0)
    if self._TimerId == nil then
        self:_ResetState()
        return false
    end
    return true
end

--- 把头像纳入同步并立即对齐当前进度(同帧对齐, 防闪现末态)
---@param playerHead XUiCommonPlayerHead|nil 头像实例
---@return boolean 是否已纳入同步
function XUiChatHeadAnimScheduler:SyncPlayerHead(playerHead)
    if not self._IsActive or playerHead == nil then
        return false
    end
    if XTool.UObjIsNil(self._RootDirector) then
        -- 顶层播放器已失效: 尽量把已登记头像强制到终态后结束
        self:Finish()
        return false
    end

    if not self._PlayerHeadSet[playerHead] then
        self._PlayerHeadSet[playerHead] = true
        self._PlayerHeadList[#self._PlayerHeadList + 1] = playerHead
    end
    self:_UpdateProgress()
    self:_ApplyCurrentStateToHead(playerHead)
    return true
end

--- 强制所有已登记头像到终态并停止调度
function XUiChatHeadAnimScheduler:Finish()
    if not self._IsActive then
        return
    end
    self._Progress = 1
    self:_ApplyProgressToAll(1)
    self:_ResetState()
end

--- 停止调度并清空状态(不改头像表现)
function XUiChatHeadAnimScheduler:Stop()
    self:_ResetState()
end

function XUiChatHeadAnimScheduler:_OnScheduleTick()
    if not self._IsActive then
        return
    end
    if XTool.UObjIsNil(self._RootDirector) then
        self:Finish()
        return
    end
    self:_UpdateProgress()
    self:_ApplyCurrentStateToAll()
end

function XUiChatHeadAnimScheduler:_UpdateProgress()
    self._ElapsedTime = self:_CalculateElapsedTime()
    self._Progress = self._ElapsedTime / self._RootDuration
end

---@return number 顶层已播放时间(秒)
function XUiChatHeadAnimScheduler:_CalculateElapsedTime()
    local elapsed = self._RootDirector.time
    if elapsed <= 0 then
        return 0
    end
    if elapsed >= self._RootDuration then
        return self._RootDuration
    end
    return elapsed
end

---@param playerHead XUiCommonPlayerHead
function XUiChatHeadAnimScheduler:_ApplyCurrentStateToHead(playerHead)
    if self._IsFixedSpeed then
        playerHead:SetAnimationProgressByElapsedTime(self._AnimName, self._ElapsedTime)
    else
        playerHead:SetAnimationProgress(self._AnimName, self._Progress)
    end
end

function XUiChatHeadAnimScheduler:_ApplyCurrentStateToAll()
    for index = 1, #self._PlayerHeadList do
        local playerHead = self._PlayerHeadList[index]
        if playerHead ~= nil then
            self:_ApplyCurrentStateToHead(playerHead)
        end
    end
end

---@param progress number 归一化进度(0~1)
function XUiChatHeadAnimScheduler:_ApplyProgressToAll(progress)
    for index = 1, #self._PlayerHeadList do
        local playerHead = self._PlayerHeadList[index]
        if playerHead ~= nil then
            playerHead:SetAnimationProgress(self._AnimName, progress)
        end
    end
end

function XUiChatHeadAnimScheduler:_ReleaseTimer()
    if self._TimerId ~= nil then
        XScheduleManager.UnSchedule(self._TimerId)
        self._TimerId = nil
    end
end

function XUiChatHeadAnimScheduler:_ResetState()
    self:_ReleaseTimer()
    self._PlayerHeadList = {}
    self._PlayerHeadSet = {}
    self._RootDirector = nil
    self._RootDuration = 0
    self._AnimName = nil
    self._Progress = 0
    self._ElapsedTime = 0
    self._IsFixedSpeed = false
    self._IsActive = false
end

return XUiChatHeadAnimScheduler
