---@class XRaceFightDebugControl : XControl 局内帧调试（trace + 帧同步对拍）
---自主管理：XRaceFightControl 仅无条件创建本子控制器、不做任何调用；
---开关 XRaceEnum.DebugLog 在本类 OnInit 内部判定（false 时不注册任何监听，零行为）；
---监听 EVENT_FRAME_TICK、CurTime 基准、进局重定基全部自主完成，只依赖别人、不被别人依赖。
---@field private _Model XRaceModel
---@field private _MainControl XRaceFightControl
---@field private _IsEnabled boolean 调试开关（初始化时读 XRaceEnum.DebugLog，之后不再读取）
---@field private _IsFrameReady boolean 容器就绪状态（未就绪→就绪跳变 = 新一局，自主重定基）
---@field private _CurTimeBaseMs number|nil 首个成功帧的 CurTime 基准（与 XRaceFightControl 各自独立维护）
---@field private _TraceFrameAccum number 帧调试 trace 帧计数
---@field private _SyncCheckOkAccum number 帧同步对拍 OK 节流计数
---@field private _FrameDataManager CS.XRace.XRaceViewFrameDataManager|nil C# 帧源缓存（对拍读原始帧用；场景退出失效重取）
local XRaceFightDebugControl = XClass(XControl, "XRaceFightDebugControl")

--region 生命周期

function XRaceFightDebugControl:OnInit()
    local XRaceEnum = require("XModule/XRace/XRaceEnum")
    self._IsEnabled = XRaceEnum.DebugLog == true
    self._IsFrameReady = false
    self._CurTimeBaseMs = nil
    self._TraceFrameAccum = 0
    self._SyncCheckOkAccum = 0
    self._FrameDataManager = nil
end

function XRaceFightDebugControl:AddAgencyEvent()
    self:_SetEvent(true)
end

function XRaceFightDebugControl:RemoveAgencyEvent()
    self:_SetEvent(false)
end

function XRaceFightDebugControl:OnRelease()
    self._IsEnabled = nil
    self._IsFrameReady = nil
    self._CurTimeBaseMs = nil
    self._TraceFrameAccum = nil
    self._SyncCheckOkAccum = nil
    self._FrameDataManager = nil
end

--endregion

--region event

---事件增删统一收口（A17）：C# 帧桥每逻辑帧 dump 成功后经 Scene 派发 EVENT_FRAME_TICK，本控制器自主监听
---@param flag boolean
function XRaceFightDebugControl:_SetEvent(flag)
    if flag and not self._IsEnabled then
        return --开关关闭时不注册，保持零行为
    end
    local eventIds = XMVCA.XRace.EventIds
    local mainControl = self._MainControl:GetRootControl()
    if flag then
        mainControl:AddEventListener(eventIds.EVENT_FRAME_TICK, self._OnFrameTick, self)
    else
        mainControl:RemoveEventListener(eventIds.EVENT_FRAME_TICK, self._OnFrameTick, self)
    end
end

---逻辑帧回调：自主维护 CurTime 基准并换算本局秒时钟（trace 用；与主控制器各算各的，互不依赖）
---进局识别：OnEnterRace 会 Reset 容器（_IsReady=false），新一局首个 dump 帧使容器重新就绪，
---本控制器捕捉"未就绪→就绪"跳变自主重定基并清调试计数；局内历史帧回退（DebugDump）由 curTime 回退分支重定基。
---@param frameIndex number dump 进容器的逻辑帧号
function XRaceFightDebugControl:_OnFrameTick(frameIndex)
    local frameData = self:_GetFrameDataLua()
    if not (frameData and frameData:GetIsReady()) then
        self._IsFrameReady = false
        return
    end
    if not self._IsFrameReady then
        self._IsFrameReady = true
        self._CurTimeBaseMs = nil
        self._TraceFrameAccum = 0
        self._SyncCheckOkAccum = 0
    end
    local curTime = frameData:GetCurTime()
    if self._CurTimeBaseMs == nil or curTime < self._CurTimeBaseMs then
        self._CurTimeBaseMs = curTime
    end
    local raceTime = (curTime - self._CurTimeBaseMs) / 1000
    self:_TraceFrameTick(frameIndex, curTime, raceTime)
    self:_CheckFrameSync(frameIndex)
end

--endregion

--region 帧调试 trace

---帧 tick 调试 trace（每 60 逻辑帧≈3 秒一条，构造字符串有分配仅调试期可承受）
---用途：核对 C# 播放帧号 → Lua 容器 → 战斗时钟三者的连续性与单调性
---@param frameIndex number
---@param curTime number 原始比赛时间（含基数，ms）
---@param raceTime number 相对化后本局时间（秒）
function XRaceFightDebugControl:_TraceFrameTick(frameIndex, curTime, raceTime)
    self._TraceFrameAccum = self._TraceFrameAccum + 1
    if self._TraceFrameAccum < 60 then
        return
    end
    self._TraceFrameAccum = 0
    XLog.Warning(string.format("[RaceFrameTrace] frame=%s curTime=%.0fms base=%.0fms raceTime=%.3fs",
            tostring(frameIndex), curTime, self._CurTimeBaseMs or -1, raceTime))
end

--endregion

--region 帧同步对拍

---帧同步对拍：取 C# FrameDataManager 原始帧与 Lua 容器帧逐字段对比，验证桥 dump 正确性
---每逻辑帧执行（20fps×小数据量，跨语言反射调用仅调试期可承受）；OK 每 60 帧打一条摘要，
---MISMATCH 立即打差异明细 + C# Raw/Lua 双 JSON（[RaceFrame] 过滤词）供逐字段人工复核
---@param frameIndex number dump 进容器的逻辑帧号
function XRaceFightDebugControl:_CheckFrameSync(frameIndex)
    local luaFrame = self:_GetFrameDataLua()
    local frameDataManager = self:_GetFrameDataManager()
    if not (luaFrame and luaFrame:GetIsReady() and frameDataManager) then
        return
    end
    local csFrame = frameDataManager:GetFrameData(frameIndex)
    if csFrame == nil then
        XLog.Warning(string.format("[FrameSyncCheck] MISMATCH frame=%s field=CSharpFrame lua=readable csharp=nil（FrameDataManager 取不到该帧，桥状态异常）", tostring(frameIndex)))
        return
    end

    local diffList = {}
    self:_CheckField(diffList, "FrameIndex", luaFrame:GetFrameIndex(), csFrame.FrameIndex)
    self:_CheckField(diffList, "CurTime", luaFrame:GetCurTime(), csFrame.CurTime)

    local actorCount = luaFrame:GetActorCount()
    local csActors = csFrame.Actors
    local csActorCount = csActors == nil and 0 or csActors.Count
    self:_CheckField(diffList, "Actors.Count", actorCount, csActorCount)
    if actorCount ~= csActorCount then
        --数量不一致则逐 actor 对比无意义，直接报告并出双 JSON
        self:_LogSyncDiff(frameIndex, diffList, csFrame, luaFrame)
        return
    end

    for i = 1, actorCount do
        local csActor = csActors[i - 1]
        local actorName = "Actors[" .. i .. "]"
        self:_CheckField(diffList, actorName .. ".Id", luaFrame:GetActorId(i), csActor.Id)
        self:_CheckField(diffList, actorName .. ".Distance", luaFrame:GetActorDistance(i), csActor.Distance)
        self:_CheckField(diffList, actorName .. ".State", luaFrame:GetActorState(i), csActor.State)
        self:_CheckField(diffList, actorName .. ".SignalBallId", luaFrame:GetActorSignalBallId(i), csActor.SignalBallId)
        self:_CheckField(diffList, actorName .. ".AccelerateState", luaFrame:GetActorAccelerateState(i), csActor.AccelerateState)
        self:_CheckField(diffList, actorName .. ".DriftPower", luaFrame:GetActorDriftPower(i), csActor.DriftPower)

        local csSkills = csActor.SkillIdList
        self:_CheckList(diffList, actorName .. ".SkillIdList", luaFrame:GetSkillIdCount(i),
                function(j) return luaFrame:GetSkillId(i, j) end,
                csSkills, csSkills ~= nil and csSkills.Count or 0)
        local csBalls = csActor.SignalBalls
        self:_CheckList(diffList, actorName .. ".SignalBalls", luaFrame:GetSignalBallCount(i),
                function(j) return luaFrame:GetSignalBall(i, j) end,
                csBalls, csBalls ~= nil and csBalls.Length or 0)

        self:_CheckEffects(diffList, actorName .. ".MagicEffectIds", luaFrame, i, false, csActor.MagicEffectIds)
        self:_CheckEffects(diffList, actorName .. ".BuffEffectIds", luaFrame, i, true, csActor.BuffEffectIds)
    end

    if #diffList > 0 then
        self:_LogSyncDiff(frameIndex, diffList, csFrame, luaFrame)
        return
    end
    self._SyncCheckOkAccum = self._SyncCheckOkAccum + 1
    if self._SyncCheckOkAccum >= 60 then
        self._SyncCheckOkAccum = 0
        XLog.Warning(string.format("[FrameSyncCheck] OK frame=%s actors=%s curTime=%.0fms（全字段一致，含列表/效果组）",
                tostring(frameIndex), tostring(actorCount), luaFrame:GetCurTime()))
    end
end

--endregion

--region 普通逻辑

---取帧数据容器（经权威入口 XRaceFightControl:GetCurFrameDataLua；场景未进/未绑为 nil）
---@return XRaceFrameLuaModeData|nil
function XRaceFightDebugControl:_GetFrameDataLua()
    return self._MainControl:GetCurFrameDataLua()
end

---取场景 C# FrameDataManager（缓存；MonoBehaviour 失效/场景重进时重取）
---@return CS.XRace.XRaceViewFrameDataManager|nil
function XRaceFightDebugControl:_GetFrameDataManager()
    if self._FrameDataManager ~= nil and not XTool.UObjIsNil(self._FrameDataManager) then
        return self._FrameDataManager
    end
    self._FrameDataManager = nil
    local scene = self:_GetRaceScene()
    local manager = scene and scene._XRaceViewManager
    if manager and not XTool.UObjIsNil(manager) then
        self._FrameDataManager = manager.FrameDataManager
    end
    return self._FrameDataManager
end

---取当前赛马场景实例（require 在函数体内，A03）
---@return XRaceScene|nil
function XRaceFightDebugControl:_GetRaceScene()
    local SceneIds = require("XModule/XScene/XScene/XLuaSceneDefine").SceneIds
    return XMVCA.XScene:GetScene(SceneIds.XRaceScene)
end

---单字段对比（不等则记入差异列表）
---@param diffList string[]
---@param fieldName string
---@param luaValue any
---@param csharpValue any
function XRaceFightDebugControl:_CheckField(diffList, fieldName, luaValue, csharpValue)
    if luaValue ~= csharpValue then
        diffList[#diffList + 1] = string.format("  %s: lua=%s csharp=%s", fieldName, tostring(luaValue), tostring(csharpValue))
    end
end

---列表对比（数量+逐元素；C# List 用 Count、int[] 用 Length，调用方传入）
---@param diffList string[]
---@param fieldName string
---@param luaCount number
---@param getter fun(valueIndex: number): number
---@param csharpValues any C# List<int>|int[]|nil
---@param csharpCount number
function XRaceFightDebugControl:_CheckList(diffList, fieldName, luaCount, getter, csharpValues, csharpCount)
    if luaCount ~= csharpCount then
        diffList[#diffList + 1] = string.format("  %s.Count: lua=%s csharp=%s", fieldName, tostring(luaCount), tostring(csharpCount))
        return
    end
    for j = 1, luaCount do
        local luaValue = getter(j)
        local csharpValue = csharpValues[j - 1]
        if luaValue ~= csharpValue then
            diffList[#diffList + 1] = string.format("  %s[%s]: lua=%s csharp=%s", fieldName, tostring(j), tostring(luaValue), tostring(csharpValue))
        end
    end
end

---效果字典对比（组数 + 按 key 找组对数量与元素；单方向覆盖：组数相等且 lua 组均能在 csharp 找到即等价）
---@param diffList string[]
---@param fieldName string
---@param luaFrame XRaceFrameLuaModeData
---@param actorIndex number
---@param isBuff boolean
---@param csharpDict any C# Dictionary<int, List<int>>|nil
function XRaceFightDebugControl:_CheckEffects(diffList, fieldName, luaFrame, actorIndex, isBuff, csharpDict)
    local getGroupCount = isBuff and luaFrame.GetBuffEffectGroupCount or luaFrame.GetMagicEffectGroupCount
    local getId = isBuff and luaFrame.GetBuffId or luaFrame.GetMagicId
    local getEffectCount = isBuff and luaFrame.GetBuffEffectCount or luaFrame.GetMagicEffectCount
    local getEffectId = isBuff and luaFrame.GetBuffEffectId or luaFrame.GetMagicEffectId

    local luaGroupCount = getGroupCount(luaFrame, actorIndex)
    local csharpGroupCount = csharpDict ~= nil and csharpDict.Count or 0
    if luaGroupCount ~= csharpGroupCount then
        diffList[#diffList + 1] = string.format("  %s.GroupCount: lua=%s csharp=%s", fieldName, tostring(luaGroupCount), tostring(csharpGroupCount))
        return
    end
    for k = 1, luaGroupCount do
        local magicId = getId(luaFrame, actorIndex, k)
        --索引器取组（不存在 key 会抛 KeyNotFoundException，pcall 兜底；C# 组 value 为 null 同样得 nil，罕见边缘会误报一条，人工复核即可）
        local ok, csharpValues = pcall(function() return csharpDict[magicId] end)
        if not ok or csharpValues == nil then
            diffList[#diffList + 1] = string.format("  %s[%s]: lua=组存在 csharp=无此组(或value=null)", fieldName, tostring(magicId))
        else
            self:_CheckList(diffList, fieldName .. "[" .. tostring(magicId) .. "]", getEffectCount(luaFrame, actorIndex, magicId),
                    function(v) return getEffectId(luaFrame, actorIndex, magicId, v) end,
                    csharpValues, csharpValues.Count)
        end
    end
end

---对拍失败输出：差异明细 + C# Raw/Lua 双 JSON（与手动 DebugLogFrameSync 同款两份，过滤词 [RaceFrame]）
---@param frameIndex number
---@param diffList string[]
---@param csFrame any C# XRaceFrameData
---@param luaFrame XRaceFrameLuaModeData
function XRaceFightDebugControl:_LogSyncDiff(frameIndex, diffList, csFrame, luaFrame)
    XLog.Warning(string.format("[FrameSyncCheck] MISMATCH frame=%s，共%s处差异：\n%s",
            tostring(frameIndex), tostring(#diffList), table.concat(diffList, "\n")))
    CS.XRace.XRaceFrameDataCS2LuaBridge.LogRawFrame(csFrame)
    luaFrame:LogFrame()
end

--endregion

return XRaceFightDebugControl
