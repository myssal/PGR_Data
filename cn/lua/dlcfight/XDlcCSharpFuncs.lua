---@alias float number
---@alias int number
---@alias Action function
---@alias bool boolean
---@alias Vector4 UnityEngine.Vector4
---@alias Vector3 UnityEngine.Vector3
---@alias Vector2 UnityEngine.Vector2

---@class XNpcFlyCombatModeParam
---@field MaxOffsetRight number 相对路径中心向右的最大偏移
---@field MaxOffsetLeft number 相对路径中心向左的最大偏移
---@field MaxOffsetUp number 相对路径中心向上的最大偏移
---@field MaxOffsetDown number 相对路径中心向下的最大偏移
---@field OffsetMoveSpeed number 输入驱动的偏移移动速度
---@field ForwardMoveSpeed number 沿 NPC 当前朝向推进路径中心的速度，正数前进，负数后退，单位米/秒
---@field OffsetReturnSpeed number 偏移回中速度
---@field InputAcceleration number 输入移动加速度，单位为速度/秒
---@field InputDeceleration number 松开或反向输入时的减速度，单位为速度/秒
---@field FlyBlendSpeed number 飞行移动时动画混合参数每秒变化量
---@field FlyBlendStopSpeed number 飞行停步回正时动画混合参数每秒变化量
---@field BounceDistance number 碰撞反弹的位移距离
---@field BounceSpeed number 碰撞反弹的移动速度
---@field BounceLockDuration number 反弹锁定最大时长，超时强制结束
---@field CollisionRetriggerCooldown number 反弹结束后再次触发碰撞的冷却时间
---@field CollisionVfx string 碰撞特效名，为空则不播放
---@field CollisionVfxScale number 碰撞特效缩放
---@field CollisionVfxNormalOffset number 碰撞特效沿碰撞法线的偏移距离

---@class XDlcCSharpFuncs
local XDlcCSharpFuncs = {}

---@desc 服务端关卡逻辑在特殊战斗真正开始时调用；同键重复调用幂等。
---@param playerId int
---@param nodeKey string
---@param specialMark int
---@return bool
function XDlcCSharpFuncs:BeginMainLineSpecialNode(playerId, nodeKey, specialMark)
end

---@desc 服务端关卡逻辑显式结束特殊节点；endReason保留原始原因，不冒充运营枚举。
---@param playerId int
---@param nodeKey string
---@param endReason string
---@return bool
function XDlcCSharpFuncs:EndMainLineSpecialNode(playerId, nodeKey, endReason)
end

---@return void
function XDlcCSharpFuncs:InitForScriptFuncs()
end

---@param type string
---@param key string
---@return LuaTable
function XDlcCSharpFuncs:GetFightConfig(type, key)
end

---@desc 结束战斗并通知所有客户端退出战斗
---@return void
function XDlcCSharpFuncs:FinishFight()
end

---@desc 统一结算所有玩家（相当于用相同的参数批量对所有玩家调用SettlePlayer）
---@param win bool 是否胜利
---@return void
function XDlcCSharpFuncs:SettleFight(win)
end

---@desc 单独结算某个玩家
---@param npcUUID int 玩家npc的UUID
---@param win bool 是否胜利
---@return void
function XDlcCSharpFuncs:SettlePlayer(npcUUID, win)
end

---@desc 结算关卡（与整场战斗结算 SettleFight 相互独立，各自有独立的结算状态位）
---@param win bool 是否胜利
---@param levelId int 默认值:-1 要结算的关卡ID，-1（默认）结算当前关卡
---@return void
function XDlcCSharpFuncs:SettleLevel(win, levelId)
end

---@desc 获取关卡的进入方式，用于业务侧区分关卡是正常进入的还是局内关卡切换进入的
---@param levelId int 默认值:-1 关卡ID，-1（默认）取当前关卡
---@return int # ELevelEnterType：0=无效/找不到关卡 1=正常进入 2=局内切关进入
function XDlcCSharpFuncs:GetLevelEnterType(levelId)
end

---@desc 获取连续作战的关卡ID列表。
---@return List<int> # 按连续作战顺序排列的关卡ID列表，非连续作战返回空列表
function XDlcCSharpFuncs:GetFinalRankingLevelIdList()
end

---@desc 获取进入本场战斗的玩家数量
---@return int # 玩家数量
function XDlcCSharpFuncs:GetPlayerCount()
end

---@desc 根据玩家NpcUUID获取玩家ID
---@param npcId int
---@return int # 玩家ID
function XDlcCSharpFuncs:GetPlayerIdByNpc(npcId)
end

---@desc 获取战斗当前时间
---@return float # 时间
function XDlcCSharpFuncs:GetFightTime()
end

---@desc 判断玩家是否离线
---@param npcUUID int
---@return bool
function XDlcCSharpFuncs:CheckNpcIsDisconnect(npcUUID)
end

---@desc 设置战斗配置float
---@param key string
---@param value float
---@return void
function XDlcCSharpFuncs:SetFloatConfig(key, value)
end

---@desc 添加定时器任务
---@param delayTimeSeconds float 延迟时间，单位：秒
---@param callback Action 回调函数
---@return int # 计时器任务ID，成功时返回大于0的ID，失败时返回0
function XDlcCSharpFuncs:AddTimerTask(delayTimeSeconds, callback)
end

---@desc 移除定时器任务
---@param taskId int 计时器任务ID
---@return void
function XDlcCSharpFuncs:RemoveTimerTask(taskId)
end

---@return int
function XDlcCSharpFuncs:GetSelfNpcId()
end

---@desc 获取NpcPlaceId, 不为零为LevelNpc
---@return int # LevelNpc PlaceId
function XDlcCSharpFuncs:GetNpcPlaceId()
end

---@desc 获取Npc配置
---@param npcUUID int 可以留空,留空时根据proxy自动获取npc
---@return XTableNpc # 单位属性表中的一行
function XDlcCSharpFuncs:GetNpcTemplate(npcUUID)
end

---@return XSceneObject
function XDlcCSharpFuncs:GetSceneObject()
end

---@return int
function XDlcCSharpFuncs:GetSceneObjectPlaceId()
end

---@desc 获取当前脚本宿主SceneObject的UUID
---@return int
function XDlcCSharpFuncs:GetSelfSceneObjectUUID()
end

---@desc 注册事件
---@param eventType int 事件类型 C# XWorldEventManager.EWorldEvent Lua XDlcFightEnum.EWorldEvent
---@return bool # 返回是否监听成功
function XDlcCSharpFuncs:RegisterEvent(eventType)
end

---@desc 注销事件
---@param eventType int 事件类型 C# XWorldEventManager.EWorldEvent Lua XDlcFightEnum.EWorldEvent
---@return void
function XDlcCSharpFuncs:UnregisterEvent(eventType)
end

---@desc 注册Npc个人事件
---@param eventType int 事件类型 C# XWorldEventManager.EWorldEvent Lua XDlcFightEnum.EWorldEvent
---@param targetUUID int Npc的UUID
---@return void
function XDlcCSharpFuncs:RegisterEventByTarget(eventType, targetUUID)
end

---@desc 注销Npc个人事件
---@param eventType int 事件类型 C# XWorldEventManager.EWorldEvent Lua XDlcFightEnum.EWorldEvent
---@param targetUUID int Npc的UUID
---@return void
function XDlcCSharpFuncs:UnregisterEventByTarget(eventType, targetUUID)
end

---@desc 注册指定Npc指定能量属性的变化通知（脚本销毁时自动注销全部监听），通知回调 OnNpcEnergyChange
---@param npcUUID int Npc的UUID
---@param attribId ENpcAttrib 能量属性枚举 C# ENpcAttrib Lua XDlcFightEnum.ENpcAttrib
---@return void
function XDlcCSharpFuncs:RegisterNpcEnergyChangeEventByAttrib(npcUUID, attribId)
end

---@desc 注销指定Npc指定能量属性的变化通知
---@param npcUUID int Npc的UUID
---@param attribId ENpcAttrib 能量属性枚举 C# ENpcAttrib Lua XDlcFightEnum.ENpcAttrib
---@return void
function XDlcCSharpFuncs:UnregisterNpcEnergyChangeEventByAttrib(npcUUID, attribId)
end

---@desc 注册Lua玩法事件
---@param eventType int 事件类型 Lua XDlcFightLuaEvent.EFightLuaEvent
---@return void
function XDlcCSharpFuncs:RegisterLuaEvent(eventType)
end

---@desc 注销Lua玩法事件
---@param eventType int 事件类型 Lua XDlcFightLuaEvent.EFightLuaEvent
---@return void
function XDlcCSharpFuncs:UnregisterLuaEvent(eventType)
end

---@desc 广播Lua玩法事件
---@param targetType int 目标类型 1 = Level 2 = Npc, 4 = Buff, 8 = Skill, 14 = NpcAllScript = Npc + Buff + Skill, 15 = All = Level + Npc + Buff + Skill,
---@param eventType int 事件类型 Lua XDlcFightLuaEvent.EFightLuaEvent
---@param luaTable LuaTable 自定义事件参数
---@return void
function XDlcCSharpFuncs:DispatchLuaEvent(targetType, eventType, luaTable)
end

---@desc 将某个Actor的局部坐标转换为世界坐标
---@param uuid int
---@param point Vector3
---@return Vector3
function XDlcCSharpFuncs:TransformPointByActor(uuid, point)
end

---@desc 将世界坐标转换为某个Actor的局部坐标
---@param uuid int
---@param point Vector3
---@return Vector3
function XDlcCSharpFuncs:InverseTransformPointByActor(uuid, point)
end

---@desc 获取一定范围内的随机数(int)
---@param min int 随机范围下限
---@param max int 随机范围上限
---@return int
function XDlcCSharpFuncs:Random(min, max)
end

---@desc 获取一定范围内的随机数(float)
---@param minInclude float 随机范围下限
---@param maxExclude float 随机范围上限
---@return float
function XDlcCSharpFuncs:RandomFloat(minInclude, maxExclude)
end

---@desc 记录自定义结算数据
---@param playerId int 玩家ID（可通过GetPlayerIdByNpc提前获取）
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetFightResultCustomData(playerId, key, value)
end

---@desc 获取指定类型指定Id的关卡脚本对象
---@param scriptType EScriptType 脚本类型（参考EScriptType枚举）
---@param levelId int 关卡ID
---@return ILuaFightScript
function XDlcCSharpFuncs:GetLevelScriptObject(scriptType, levelId)
end

---@desc 获取指定Actor的指定Id的脚本对象
---@param scriptType EScriptType 脚本类型（参考EScriptType枚举）
---@param actorId int Npc或SceneObject的UUID
---@param scriptId int 脚本ID（例如4001就是Q版露西亚）
---@return ILuaFightScript
function XDlcCSharpFuncs:GetActorScriptObject(scriptType, actorId, scriptId)
end

---@desc 获取Npc配置的AI附加脚本对象；未配置或尚未挂载时返回null，不创建脚本。
---@param npcUUID int npc对象UUID
---@return ILuaFightScript
function XDlcCSharpFuncs:GetNpcAIScriptObject(npcUUID)
end

---@desc 自身Npc的AI总开关是否打开（Lua: self.AI.Enable）。只查询自身，不提供跨Npc查询。
---@return bool
function XDlcCSharpFuncs:IsSelfAIEnabled()
end

---@desc 自身Npc的战斗状态树子开关是否打开（Lua: self.AI.FightStateTree.Enable）。只表示子开关本身，不含AI总开关。
---@return bool
function XDlcCSharpFuncs:IsSelfFightStateTreeEnabled()
end

---@desc 自身Npc的玩法状态树子开关是否打开（Lua: self.AI.LevelPlayStateTree.Enable）。只表示子开关本身，不含AI总开关。
---@return bool
function XDlcCSharpFuncs:IsSelfLevelPlayStateTreeEnabled()
end

---@desc 写入int数据
---@param npcUUID int npc对象UUID
---@param board EAIIntBoard 黑板（参考EAIIntBoard枚举；Npc类黑板存Npc UUID，0表示清空；技能开关1=开 0=关）
---@param index int 黑板内下标
---@param value int 值
---@return void
function XDlcCSharpFuncs:SetAIInt(npcUUID, board, index, value)
end

---@desc 读取int数据
---@param npcUUID int npc对象UUID
---@param board EAIIntBoard 黑板（参考EAIIntBoard枚举）
---@param index int 黑板内下标
---@return int
function XDlcCSharpFuncs:GetAIInt(npcUUID, board, index)
end

---@desc 写入bool数据
---@param npcUUID int npc对象UUID
---@param board EAIBoolBoard 黑板（参考EAIBoolBoard枚举）
---@param index int 黑板内下标
---@param value bool 值
---@return void
function XDlcCSharpFuncs:SetAIBool(npcUUID, board, index, value)
end

---@desc 读取bool数据
---@param npcUUID int npc对象UUID
---@param board EAIBoolBoard 黑板（参考EAIBoolBoard枚举）
---@param index int 黑板内下标
---@return bool
function XDlcCSharpFuncs:GetAIBool(npcUUID, board, index)
end

---@desc 写入float数据
---@param npcUUID int npc对象UUID
---@param board EAIFloatBoard 黑板（参考EAIFloatBoard枚举）
---@param index int 黑板内下标
---@param value float 值
---@return void
function XDlcCSharpFuncs:SetAIFloat(npcUUID, board, index, value)
end

---@desc 读取float数据
---@param npcUUID int npc对象UUID
---@param board EAIFloatBoard 黑板（参考EAIFloatBoard枚举）
---@param index int 黑板内下标
---@return float
function XDlcCSharpFuncs:GetAIFloat(npcUUID, board, index)
end

---@desc 写入Vector3数据
---@param npcUUID int npc对象UUID
---@param board EAIVector3Board 黑板（参考EAIVector3Board枚举）
---@param index int 黑板内下标
---@param value Vector3 值
---@return void
function XDlcCSharpFuncs:SetAIVector3(npcUUID, board, index, value)
end

---@desc 读取Vector3数据
---@param npcUUID int npc对象UUID
---@param board EAIVector3Board 黑板（参考EAIVector3Board枚举）
---@param index int 黑板内下标
---@return Vector3
function XDlcCSharpFuncs:GetAIVector3(npcUUID, board, index)
end

---@desc 写入目标数据为Npc
---@param npcUUID int npc对象UUID
---@param board EAITargetBoard 黑板（参考EAITargetBoard枚举）
---@param index int 黑板内下标
---@param targetNpcUUID int 目标Npc UUID，0表示清空目标
---@param partId int 部位Id，0表示整个Npc
---@return void
function XDlcCSharpFuncs:SetAITargetNpc(npcUUID, board, index, targetNpcUUID, partId)
end

---@desc 写入目标数据为位置
---@param npcUUID int npc对象UUID
---@param board EAITargetBoard 黑板（参考EAITargetBoard枚举）
---@param index int 黑板内下标
---@param position Vector3 目标位置
---@return void
function XDlcCSharpFuncs:SetAITargetPosition(npcUUID, board, index, position)
end

---@desc 读取目标数据的类型（参考EUnifiedTargetType：0=无 3=Npc 1=Npc部位 5=位置）
---@param npcUUID int npc对象UUID
---@param board EAITargetBoard 黑板（参考EAITargetBoard枚举）
---@param index int 黑板内下标
---@return int
function XDlcCSharpFuncs:GetAITargetType(npcUUID, board, index)
end

---@desc 读取目标数据的Npc UUID（非Npc目标返回0）
---@param npcUUID int npc对象UUID
---@param board EAITargetBoard 黑板（参考EAITargetBoard枚举）
---@param index int 黑板内下标
---@return int
function XDlcCSharpFuncs:GetAITargetNpc(npcUUID, board, index)
end

---@desc 读取目标数据的部位Id（非Npc部位目标返回0）
---@param npcUUID int npc对象UUID
---@param board EAITargetBoard 黑板（参考EAITargetBoard枚举）
---@param index int 黑板内下标
---@return int
function XDlcCSharpFuncs:GetAITargetPartId(npcUUID, board, index)
end

---@desc 读取目标数据中保存的位置（只对位置目标有意义）
---@param npcUUID int npc对象UUID
---@param board EAITargetBoard 黑板（参考EAITargetBoard枚举）
---@param index int 黑板内下标
---@return Vector3
function XDlcCSharpFuncs:GetAITargetPosition(npcUUID, board, index)
end

---@desc 给Npc添加角色脚本
---@param npcUUID int npc对象UUID
---@param scriptId int 角色脚本Id
---@return void
function XDlcCSharpFuncs:AddNpcCharScript(npcUUID, scriptId)
end

---@desc 给Npc移除角色脚本
---@param npcUUID int npc对象UUID
---@param scriptId int 角色脚本Id
---@return void
function XDlcCSharpFuncs:RemoveNpcCharScript(npcUUID, scriptId)
end

---@desc 加载关卡NPC
---@param placeId int 关卡NPC的PlaceId
---@return bool # true成功，false失败
function XDlcCSharpFuncs:LoadLevelNpc(placeId)
end

---@desc 通过PlaceId获取Npc的UUID
---@param placeId int
---@return int
function XDlcCSharpFuncs:GetNpcUUID(placeId)
end

---@desc 生成Npc，并返回其对象Id。
---@param templateId int
---@param camp int
---@param position Vector3
---@param rotation Vector3
---@param skipBornState bool 默认值:false
---@param shouldControlResLoading bool 默认值:true 场景自动控制隐藏和显示
---@return int
function XDlcCSharpFuncs:GenerateNpc(templateId, camp, position, rotation, skipBornState, shouldControlResLoading)
end

---@desc 生成指定Actor的子Npc，并返回其对象Id。
---@param parentUUID int
---@param templateId int
---@param camp int
---@param position Vector3
---@param rotation Vector3
---@param skipBornState bool 默认值:false
---@return int
function XDlcCSharpFuncs:GenerateNpcForParent(parentUUID, templateId, camp, position, rotation, skipBornState)
end

---@desc 设置Npc显隐，会将角色控制器、角色碰撞一同显隐
---@param uuid int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetNpcActive(uuid, active)
end

---@desc 读取Npc的显隐状态
---@param uuid int
---@return bool
function XDlcCSharpFuncs:GetNpcActive(uuid)
end

---@desc 设置Npc表现层显隐
---@param uuid int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetRLNpcActive(uuid, active)
end

---@desc 移除Npc
---@param uuid int
---@return void
function XDlcCSharpFuncs:DestroyNpc(uuid)
end

---@desc 延迟性移除 Npc
---@param uuid int
---@return void
function XDlcCSharpFuncs:DestroyNpcDelay(uuid)
end

---@desc 卸载关卡NPC
---@param placeId int 关卡NPC的PlaceId
---@return void
function XDlcCSharpFuncs:UnloadLevelNpc(placeId)
end

---@desc 使Npc死亡
---@param npcId int
---@param magicId int 默认值:0 致死Magic的ID，默认0。
---@param killerId int 默认值:0 击杀者UUID，默认0；未找到击杀者时使用死亡Npc自身。
---@return void
function XDlcCSharpFuncs:NpcDie(npcId, magicId, killerId)
end

---@desc 主控角色让自身或其子Npc死亡：客户端调用会校验角色为主控，在线时请求服务器执行、单机时直接处理；服务器调用直接执行死亡
---@param roleUUID int 角色UUID(须为主控)
---@param targetUUID int 目标UUID(须为角色的子Npc或角色自身)
---@return void
function XDlcCSharpFuncs:KillChildNpc(roleUUID, targetUUID)
end

---@desc 使Npc开始移动并看向lookPosition
---@param npcId int
---@param lookPosition Vector3
---@return void
function XDlcCSharpFuncs:NpcStartMove(npcId, lookPosition)
end

---@desc 使Npc开始移动并看向lookPosition
---@param npcUUID int
---@param destination Vector3
---@param moveType ENpcMoveType
---@return void
function XDlcCSharpFuncs:NpcMoveTo(npcUUID, destination, moveType)
end

---@desc Npc 以当前朝向为 z 轴，使用 MoveDirection 的方向移动
---@param npcUUID int
---@return void
function XDlcCSharpFuncs:NpcStartDirectionMove(npcUUID)
end

---@desc Npc 以自机当前朝向为 z 轴，使用 MoveDirection 的方向移动。同时以自身旋转速度向目标角色旋转
---@param npcUUID int
---@param targetNpcUUID int
---@return void
function XDlcCSharpFuncs:NpcDirectionMoveByNpc(npcUUID, targetNpcUUID)
end

---@desc Npc 以自机到目标方向为 z 轴，使用 MoveDirection 的方向移动。同时以自身旋转速度向目标角色旋转
---@param npcUUID int
---@param targetNpcUUID int
---@return void
function XDlcCSharpFuncs:NpcDirectionMoveByNpcIgnoreFacing(npcUUID, targetNpcUUID)
end

---@desc 使Npc开始沿着给定的路线移动
---@param npcUUID int
---@param routeId int
---@param moveType ENpcMoveType
---@return void
function XDlcCSharpFuncs:NpcMoveByRoute(npcUUID, routeId, moveType)
end

---@desc 使Npc停止移动
---@param npcId int
---@return void
function XDlcCSharpFuncs:NpcStopMove(npcId)
end

---@desc 【注意】要求存在寻路数据配置，
---@desc 文档:https://kurogame.feishu.cn/docx/JHIfd7qInosGvpxkgvwcDa0UnGc
---@desc 令Npc寻路到达某处
---@param npcUUID int 要寻路的NpcId
---@param position Vector3 目标地点
---@param moveType int 默认值:1 npc的移动方式(走、跑、疾跑)
---@return void
function XDlcCSharpFuncs:NpcNavigateTo(npcUUID, position, moveType)
end

---@desc 禁止频繁调用（会发送同步消息
---@desc 设置Npc坐标
---@param npcId int
---@param position Vector3
---@param resetNpcState bool 默认值:false
---@return void
function XDlcCSharpFuncs:SetNpcPosition(npcId, position, resetNpcState)
end

---@desc 禁止频繁调用（会发送同步消息
---@desc 设置Npc朝向（rotation为各轴旋转角度
---@param npcId int
---@param rotation Vector3
---@return void
function XDlcCSharpFuncs:SetNpcRotation(npcId, rotation)
end

---@desc 禁止频繁调用（会发送同步消息
---@desc 设置Npc坐标与朝向
---@desc rotation：各轴的旋转角度（单位：°，非弧度）
---@desc resetNpcState：是否重置Npc状态为待机状态
---@param npcId int
---@param position Vector3
---@param rotation Vector3
---@param resetNpcState bool 默认值:false
---@return void
function XDlcCSharpFuncs:SetNpcPosAndRot(npcId, position, rotation, resetNpcState)
end

---@desc 设置Npc移动方向
---@param npcId int
---@param direction int 参考枚举ENpcMoveDirection
---@return void
function XDlcCSharpFuncs:SetNpcMoveDirection(npcId, direction)
end

---@desc 设置Npc移动类型
---@param npcId int
---@param type int 参考枚举ENpcMoveType
---@return void
function XDlcCSharpFuncs:SetNpcMoveType(npcId, type)
end

---@desc 获取Npc移动类型
---@param npcId int
---@return int # 参考枚举ENpcMoveType
function XDlcCSharpFuncs:GetNpcMoveType(npcId)
end

---@desc Npc是否正在移动
---@param npcUUID int
---@return bool
function XDlcCSharpFuncs:IsNpcMoving(npcUUID)
end

---@desc 设置Npc看向坐标
---@param npcId int
---@param position Vector3
---@return void
function XDlcCSharpFuncs:SetNpcFaceToPosition(npcId, position)
end

---@desc 设置Npc看向索敌/锁定目标
---@param npcId int 要设置的npcUUID
---@param searchTargetUID long 索敌/锁定目标UID
---@return void
function XDlcCSharpFuncs:SetNpcFaceToSearchTarget(npcId, searchTargetUID)
end

---@desc 设置Npc看向目标。Npc会逐渐转向目标，直至角度差小于1度时停止。
---@desc 转向速度由IdleSpinningSpeed、RunSpinningSpeed等属性控制。
---@desc 如果控制的是玩家角色，则在此期间玩家角色不会使用摇杆输入的移动方向。
---@param npcId int
---@param targetNpcId int
---@return void
function XDlcCSharpFuncs:SetNpcFaceToNpc(npcId, targetNpcId)
end

---@desc 设置玩家Npc相机锁定目标
---@param npcId int 玩家NpcUUID
---@param targetId int 目标UUID
---@return bool
function XDlcCSharpFuncs:SetNpcFocusTarget(npcId, targetId)
end

---@desc 设置相机目标为当前Npc
---@param sourceUUID int 当前NpcUUID
---@return void
function XDlcCSharpFuncs:SetCameraCharacterTarget(sourceUUID)
end

---@desc 设置玩家Npc相机锁定目标权重
---@param npcId int 玩家NpcUUID
---@param targetId int 目标NpcUUID
---@param partId int 部件UUid
---@param partBoneUID int 骨骼ID
---@param targetWeight int 目标权重
---@param partWeight int 部件权重
---@return bool
function XDlcCSharpFuncs:SetFocusTargetPartBone(npcId, targetId, partId, partBoneUID, targetWeight, partWeight)
end

---@desc 移除玩家Npc相机锁定目标
---@param npcId int 玩家NpcUUID
---@return void
function XDlcCSharpFuncs:RemoveNpcFocusTarget(npcId)
end

---@desc 获取玩家Npc相机锁定目标UUID
---@param npcId int 玩家NpcUUID
---@return int # 玩家相机锁定的目标的UUID
function XDlcCSharpFuncs:GetNpcFocusTarget(npcId)
end

---@desc 获取本端玩家角色的Npc的UUID
---@return int
function XDlcCSharpFuncs:GetLocalPlayerNpcId()
end

---@desc 获取本段玩家指挥官NPC的UUID
---@return int
function XDlcCSharpFuncs:GetLocalPlayerSelfNpcId()
end

---@desc 检查是否存在对应npcUUID的Npc
---@param npcId int
---@return bool
function XDlcCSharpFuncs:CheckNpc(npcId)
end

---@desc 检查Npc动作状态机是否处于action
---@param npcId int
---@param action int
---@return bool
function XDlcCSharpFuncs:CheckNpcAction(npcId, action)
end

---@desc 检查Npc能否释放动作
---@desc --C#该接口判断了
---@desc --1 Npc是否死亡
---@desc --2 Npc是否拥有 Npc状态:无法释放动作
---@desc --3 Npc是否在受击
---@desc --4 空中组件判断是否能在空中放动作
---@param npcId int
---@return bool # Bool:能否释放动作
function XDlcCSharpFuncs:CheckCanCastSkill(npcId)
end

---@desc 检查Npc动作Condition是否满足 (Condition表格)
---@desc 表格位置："Share\StatusSyncFight\Skill\Condition"
---@param npcId int
---@param actionId int 要判断的动作Id
---@param searchTargetId long 默认值:0
---@return bool # Bool:是否满足
function XDlcCSharpFuncs:CheckNpcActionCondition(npcId, actionId, searchTargetId)
end

---@desc 专用破韧Lua按自己的技能配置查询目标；失败返回0，不改变锁定。
---@param actionId int
---@param searchConfigId int
---@return long
function XDlcCSharpFuncs:FindPoiseBreakStartTarget(actionId, searchConfigId)
end

---@desc 只检查Lua已选中的破韧目标，用于释放前确认。
---@param actionId int
---@param searchTargetId long
---@param searchConfigId int
---@return bool
function XDlcCSharpFuncs:CheckPoiseBreakStartTarget(actionId, searchTargetId, searchConfigId)
end

---@desc 获取指定Npc给定SkillAction的当前CastId，不存在时返回-1。
---@param npcId int Npc UUID
---@param skillActionId int 默认值:0 技能动作Id, 0表示当前动作
---@return int # 技能动作当前CastId
function XDlcCSharpFuncs:GetNpcSkillActionCastId(npcId, skillActionId)
end

---@desc 检查下一个动作是否能打断当前动作
---@desc 1 若当前没有在播放的动作，则返回True。
---@desc 2 先判断打断优先级，若优先级高于当前动作，返回True。
---@desc 3 再判断时间轴，若处于打断时间内，返回True。(填写了TimingID则以时间轴做判断，否则用当前动作的CastTime做通用后摇区间判断)
---@param npcId int
---@param nextActionId int
---@param timingId int 默认值:0
---@return bool # Bool:能否打断
function XDlcCSharpFuncs:CheckNpcCanAbortCurrentAction(npcId, nextActionId, timingId)
end

---@desc 根据 ReplaceParams 检查下一个技能是否能打断当前技能
---@param npcUUID int
---@param nextSkillId int
---@return bool # Bool:能否打断
function XDlcCSharpFuncs:CheckNpcCanAbortCurrentSkill(npcUUID, nextSkillId)
end

---@desc 检查Npc当前技能已经释放完或到后摇阶段（当前没有正在释放技能也算完成)
---@param npcId int 要检查的NpcUUID
---@return bool
function XDlcCSharpFuncs:CheckNpcCurActionIsDone(npcId)
end

---@desc 检测Npc与目标距离是否在指定值内
---@param npc int
---@param target int
---@param distance float
---@return bool
function XDlcCSharpFuncs:CheckNpcDistance(npc, target, distance)
end

---@desc 检测Npc与目标坐标是否在指定值内
---@param npc int
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@param distance float
---@return bool
function XDlcCSharpFuncs:CheckNpcDistanceWithPos(npc, targetPosX, targetPosY, targetPosZ, distance)
end

---@desc 计算Npc与目标坐标的距离
---@param npc int
---@param target int
---@return float
function XDlcCSharpFuncs:CalcNpcDistance(npc, target)
end

---@desc 计算Npc与目标的距离
---@param npc int
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@return float
function XDlcCSharpFuncs:CalcNpcDistanceWitchPos(npc, targetPosX, targetPosY, targetPosZ)
end

---@desc 检测pos和Npc的连线与Npc朝向的夹角是否在给定的angle角度内，angle单位为度。
---@param npcUUID int 指定 Npc UUID
---@param pos Vector3 目标位置
---@param angle float 角度限制
---@return bool
function XDlcCSharpFuncs:CheckNpcToPosInAngle(npcUUID, pos, angle)
end

---@desc 检测target和Npc的连线与Npc朝向的夹角是否在给定的angle角度内，angle单位为度。
---@param npc int
---@param target int
---@param angle float
---@return bool
function XDlcCSharpFuncs:CheckNpcInAngle(npc, target, angle)
end

---@desc 检测target和Npc的连线与Npc朝向的夹角是否在from和to的角度范围内，from和to单位为度。
---@param npc int 主体角色UUID
---@param target int 目标角色UUID
---@param from float 区间起始角度
---@param to float 区间结束角度，不能小于from
---@return bool # 是否在from和to构成的角度区间内
function XDlcCSharpFuncs:CheckNpcInAngleRangeHorizontal(npc, target, from, to)
end

---@desc 检测Npc是否在空中
---@param npcId int
---@return bool
function XDlcCSharpFuncs:CheckNpcOnAir(npcId)
end

---@desc 获取Npc坐标
---@param npcId int
---@return Vector3
function XDlcCSharpFuncs:GetNpcPosition(npcId)
end

---@desc 根据NpcUUID和PartId获取该部位的默认骨骼位置（该部位所有骨骼的中心）
---@param npcUUID int Npc的UUID
---@param partId int 部位Id
---@return Vector3
function XDlcCSharpFuncs:GetNpcPartBonePosition(npcUUID, partId)
end

---@desc 得到部位信息：根据部位Id和对应枚举得到当前部位对应信息（部位破坏）
---@param npcUUID int Npc的UUID
---@param partId int 部位Id
---@param attribType int 部位破坏属性枚举 参考EPartDestructionAttrib：0当前部位破坏血量 1最大部位破坏血量 2部位破坏系数 3部位伤害加成 4部位状态(参考XPartState)
---@return float # 对应属性值（部位或破坏组件无效时返回0）
function XDlcCSharpFuncs:GetPartAttribValue(npcUUID, partId, attribType)
end

---@desc 获取Npc朝向（返回各轴角度
---@param npcId int
---@return Vector3
function XDlcCSharpFuncs:GetNpcRotation(npcId)
end

---@desc attrib参考枚举ENpcAttrib
---@param npcId int
---@param attrib int
---@return float
function XDlcCSharpFuncs:GetNpcAttribRate(npcId, attrib)
end

---@desc 设置 Npc 装备隐藏
---@param npcUUID int
---@param equipUUID int
---@param isHide bool
---@return void
function XDlcCSharpFuncs:SetNpcEquipHide(npcUUID, equipUUID, isHide)
end

---@desc 获取 Npc 装备 UUID
---@param npcUUID int
---@param equipType int
---@param equipIndex int
---@return int
function XDlcCSharpFuncs:GetNpcEquipUUID(npcUUID, equipType, equipIndex)
end

---@desc 切换装备挂点
---@param npcUUID int 装备持有者实例ID
---@param equipType int 装备类型
---@param equipId int 装备配置ID
---@param nodeName string 挂点名
---@return void
function XDlcCSharpFuncs:SetNpcEquipNode(npcUUID, equipType, equipId, nodeName)
end

---@desc 获取Npc阵营（返回值参考ENpcCamp
---@param npcId int
---@return int
function XDlcCSharpFuncs:GetNpcCamp(npcId)
end

---@desc 设置Npc阵营
---@param npcId int
---@param camp ENpcCampType 目标阵营
---@return void
function XDlcCSharpFuncs:SetNpcCamp(npcId, camp)
end

---@desc 比较两个Npc的阵营是否相同
---@param npcA int
---@param npcB int
---@return bool
function XDlcCSharpFuncs:CompareNpcCamp(npcA, npcB)
end

---@desc 返回值参考枚举ENpcKind
---@param npc int
---@return int
function XDlcCSharpFuncs:GetNpcKind(npc)
end

---@desc 获取关卡内所有Npc组成的列表
---@return LuaTable
function XDlcCSharpFuncs:GetNpcList()
end

---@desc 获取玩家Npc对象列表
---@param includeBackgroundChar bool 默认值:false 是否包括编队中的后台角色
---@return LuaTable
function XDlcCSharpFuncs:GetPlayerNpcList(includeBackgroundChar)
end

---@desc 是否为玩家NPC
---@param npcId int
---@return bool
function XDlcCSharpFuncs:IsPlayerNpc(npcId)
end

---@desc NPC是否死亡
---@param uuid int
---@return bool
function XDlcCSharpFuncs:IsNpcDead(uuid)
end

---@desc 判断Actor是否还存在
---@param uuid int
---@return bool
function XDlcCSharpFuncs:CheckActorExist(uuid)
end

---@desc 复活Npc
---@param launcherId int
---@param targetId int
---@return void
function XDlcCSharpFuncs:ReviveNpc(launcherId, targetId)
end

---@desc 执行Magic
---@param launcherNpcUUID int
---@param targetNpcUUID int
---@param magicId int
---@param level int 默认值:1 Magic等级，省略时使用1级。
---@param contextId int 默认值:0 Magic上下文ID，0表示不附加上下文。
---@param count int 默认值:1 执行次数，默认1次；小于等于0时按1次处理。
---@return void
function XDlcCSharpFuncs:ApplyMagic(launcherNpcUUID, targetNpcUUID, magicId, level, contextId, count)
end

---@desc Npc给自己添加Buff(已经废弃)
---@param npcId int NpcUUID
---@param buffId int Buff的配置Id
---@return void
function XDlcCSharpFuncs:AddBuff(npcId, buffId)
end

---@desc Npc根据类型移除全部Buff
---@param npcId int NpcUUID
---@param kind int Buff的KindId
---@return void
function XDlcCSharpFuncs:RemoveBuff(npcId, kind)
end

---@desc Npc根据类型和数量移除Buff
---@param npcUUID int NpcUUID
---@param buffKind int Buff的KindId
---@param count int 默认值:0 移除数量，默认0表示移除全部同类Buff。
---@return void
function XDlcCSharpFuncs:RemoveBuffByKindAndCount(npcUUID, buffKind, count)
end

---@desc 检查Npc是否有指定buff
---@param npcId int
---@param kind int
---@return bool
function XDlcCSharpFuncs:CheckBuffByKind(npcId, kind)
end

---@desc 查询Buff等级
---@param npcUUID int 要查询的npcUUID
---@param buffTemplateId int buff配置Id
---@return bool # 是否成功返回
---@return int level # 第二返回值 等级
function XDlcCSharpFuncs:TryQueryBuffLevel(npcUUID, buffTemplateId)
end

---@desc 重置Npc到安全点（系统自动计算的安全点
---@param npcId int
---@return void
function XDlcCSharpFuncs:ResetNpcToSafePoint(npcId)
end

---@desc 重置Npc到已记录的检查点（自动选择检查点配置点位之一
---@param npcId int
---@return void
function XDlcCSharpFuncs:ResetNpcToCheckPoint(npcId)
end

---@desc 重置Npc到指定检查点（自动选择检查点配置点位之一
---@param npcId int
---@param checkPointPlaceId int
---@return void
function XDlcCSharpFuncs:ResetNpcToSpecificCheckPoint(npcId, checkPointPlaceId)
end

---@desc 设置Npc的检查点（本质是设置重生坐标
---@param npcId int
---@param checkPointPlaceId int
---@return void
function XDlcCSharpFuncs:SetNpcCheckPoint(npcId, checkPointPlaceId)
end

---@desc 添加技能球
---@param npcId int 目标NPC的UUID
---@param key int 三色球的ID
---@param count int 要添加的数量
---@return void
function XDlcCSharpFuncs:AddSkillBall(npcId, key, count)
end

---@desc 清除所有技能球
---@param npcId int 目标Npc的UUID
---@return int # 清除的球数量
function XDlcCSharpFuncs:ClearAllSkillBalls(npcId)
end

---@desc 获取所有球的类型列表
---@param npcId int 目标Npc的UUID
---@return LuaTable # int数组Table，包含了每个球的类型
function XDlcCSharpFuncs:GetBallKindsList(npcId)
end

---@desc 获取Npc技能球数量
---@param npcId int
---@param countBackend bool 是否将后台球也计算在内
---@return int
function XDlcCSharpFuncs:GetSkillBallCount(npcId, countBackend)
end

---@desc 获取指定层、类型的技能球数量。
---@param npcId int 目标Npc的UUID
---@param layer int 技能球层，非法值按1处理
---@param type int 技能球类型，参考ESkillBallType
---@return int # 技能球数量
function XDlcCSharpFuncs:GetChargeSkillBallCount(npcId, layer, type)
end

---@desc 获取指定层、类型的技能球数量上限。
---@param npcId int 目标Npc的UUID
---@param layer int 技能球层
---@param type int 技能球类型，参考ESkillBallType
---@return int # 技能球数量上限
function XDlcCSharpFuncs:GetChargeSkillBallMaxCount(npcId, layer, type)
end

---@desc 切换技能按钮绑定的技能球层，同时影响Haru2 3技能变身技能量外环来源。
---@param npcId int 目标Npc的UUID
---@param layer int 技能球层，非法值按1处理
---@return void
function XDlcCSharpFuncs:SetChargeSkillBallLayer(npcId, layer)
end

---@desc Haru2旧脚本入口兼容，切换技能按钮读取的技能球层和3技能变身技能量外环来源。
---@param npcId int 目标Npc的UUID
---@param layer int 技能球层，非法值按1处理
---@return void
function XDlcCSharpFuncs:SetHaru2SkillChargeLayer(npcId, layer)
end

---@desc 设置Haru2候补头像显示的重击能量属性。
---@desc 未调用时默认使用HeavyEnergy；阶段使用自定义能量时进入阶段设置，退出阶段恢复HeavyEnergy。
---@desc 属性状态由UI节点自持缓存，不落在Npc上。
---@param npcId int 目标Npc的UUID
---@param attribType ENpcAttrib 重击能量对应的能量属性
---@return void
function XDlcCSharpFuncs:SetHaru2PortraitHeavyEnergyAttribute(npcId, attribType)
end

---@desc 获取怪物指定交互球的信息，球序号从1开始。
---@param ballIndex int
---@param npcId int 默认值:0
---@return LuaTable
function XDlcCSharpFuncs:GetBallSlotContext(ballIndex, npcId)
end

---@desc 设置怪物指定交互球状态，球序号从1开始。
---@param state int
---@param ballIndex int
---@param npcId int 默认值:0
---@return bool
function XDlcCSharpFuncs:SetBallSlotState(state, ballIndex, npcId)
end

---@desc 按球库、数量、权重与随机方式给怪物添加交互球。
---@param ballPool string
---@param count int
---@param weights string
---@param randomType int
---@param npcId int 默认值:0
---@return int
function XDlcCSharpFuncs:RandomAddBalls(ballPool, count, weights, randomType, npcId)
end

---@desc 给怪物添加指定颜色的交互球。
---@param color int
---@param count int
---@param npcId int 默认值:0
---@return int
function XDlcCSharpFuncs:AddBall(color, count, npcId)
end

---@desc 删除怪物指定交互球并返回被删除的数据。
---@param ballIndex int
---@param npcId int 默认值:0
---@return LuaTable
function XDlcCSharpFuncs:DeleteBall(ballIndex, npcId)
end

---@desc 设置Haru2候补头像剧情表现状态。
---@param state int
---@param memberIndexOrUuid int
---@return void
function XDlcCSharpFuncs:SetNpcPortraitState(state, memberIndexOrUuid)
end

---@desc 设置Haru2候补头像剧情CD时长。
---@param duration float
---@param memberIndexOrUuid int
---@return void
function XDlcCSharpFuncs:SetNpcPortraitCdTime(duration, memberIndexOrUuid)
end

---@desc 控制主线独立PT开启按钮显隐。
---@param visible bool
---@return void
function XDlcCSharpFuncs:SetPtOpenButtonShow(visible)
end

---@desc 设置主线独立PT开启按钮可用态与能量比例。
---@param enabled bool
---@param currentValue int
---@param maxValue int
---@return void
function XDlcCSharpFuncs:SetPtOpenButtonState(enabled, currentValue, maxValue)
end

---@desc 设置主线技能按钮替换表现。
---@param npcId int
---@param operationKey ENpcOperationKey
---@param replaceState int
---@param skillId int
---@param iconUrl string
---@param remainTime float
---@return void
function XDlcCSharpFuncs:SetHaru2MainLineSkillReplaceState(npcId, operationKey, replaceState, skillId, iconUrl, remainTime)
end

---@desc 进入 / 退出主线瞄准态（当前操控角色）。瞄准态只由本接口控制。
---@desc 进入时同步创建准星、子弹面板等瞄准 UI，调用返回后即可使用 ShowMainLineAimBulletPanel 等瞄准子弹接口。
---@param isAiming bool true=进入瞄准，false=退出瞄准；重复设置同一状态无副作用
---@return void
function XDlcCSharpFuncs:SetMainLineAimState(isAiming)
end

---@desc 扣除主线道具数量（如子弹）。itemId &lt;= 0（默认子弹，无上限）不处理；
---@desc count 只做扣除（按绝对值），经现有道具使用协议交服务端背包扣减。
---@param itemId int
---@param count int
---@return void
function XDlcCSharpFuncs:ModifyMainLineItemCount(itemId, count)
end

---@desc 设置主线瞄准开火键的显示（当前操控角色）。
---@param keyIndex int 开火键索引（(int)ENpcOperationKey，映射到技能球开火键）
---@param itemId int 该键消耗的道具 Id（取背包持有量刷新数量）
---@param style int 按钮样式：1=显示当前子弹数+道具剩余数，0=只显示当前子弹数；同时切换 Aim 节点下可选子物体 "Style{style}"
---@return void
function XDlcCSharpFuncs:SetMainLineAimFireKeyShow(keyIndex, itemId, style)
end

---@desc 角色显影子弹面板显示（当前操控角色，需已进入瞄准态）。
---@param keyIndex int 面板所属开火键索引（(int)ENpcOperationKey，点击回调回传）
---@param itemIds List<int> 子弹消耗道具 Id 列表
---@param panelKey int 面板唯一 Key（存储，供区分面板 / 后续扩展）
---@param reveal bool 是否显影（展开 / 收起子弹列表）
---@return void
function XDlcCSharpFuncs:ShowMainLineAimBulletPanel(keyIndex, itemIds, panelKey, reveal)
end

---@desc 设置开火键选中子弹（当前操控角色，需已进入瞄准态）：按道具 Id 选中列表中对应子弹，只刷新列表装备态（不改开火键显示）。
---@param itemId int 选中的子弹道具 Id；<= 0 选中默认子弹
---@return void
function XDlcCSharpFuncs:SetMainLineAimBulletDefault(itemId)
end

---@desc 设置开火遮罩显示（当前操控角色）：左右两个发射按钮（UiHaru2ButtonShootLeft / UiHaru2ButtonShootRight）的
---@desc PanelCd 同步显隐 + ImgBar 换弹 CD 进度（两键共用一套计时）。
---@param show bool 遮罩显隐
---@param reloadCd float 开火换弹 CD（&gt;0 时驱动进度条并到时自动收起遮罩；&lt;=0 为静态遮罩）
---@return void
function XDlcCSharpFuncs:SetMainLineAimFireMask(show, reloadCd)
end

---@desc 获取子弹道具的背包数量（直接返回背包库存，不扣除弹夹存量）。
---@param itemId int 子弹道具 Id；传 0 表示默认子弹
---@return int # 默认子弹返回 -1（无穷）；否则返回背包数量（非法道具返回0）
function XDlcCSharpFuncs:GetMainLineAimBulletCount(itemId)
end

---@desc 显示 / 隐藏操作面板上常驻的子弹图标
---@param npcUUID int 图标归属角色的 Npc UUID
---@param isShow bool true=该角色显示图标；false=取消该角色的显示
---@return void
function XDlcCSharpFuncs:ShowMainLineBulletIcon(npcUUID, isShow)
end

---@desc 设置自定义交互按钮优先级（越高越优先显示，覆盖表格 Priority）。
---@param customButtonId int 自定义按钮id（同表格数据）
---@param priority int 显示优先级，数值越大越靠前
---@return void
function XDlcCSharpFuncs:SetCustomInteractButtonPriority(customButtonId, priority)
end

---@desc 设置玩家交互时是否可以转身面向交互目标
---@param enable bool 是否允许
---@return void
function XDlcCSharpFuncs:SetPlayerInteractTurnEnable(enable)
end

---@desc 设置Npc重力
---@param uuid int Npc对象的UUID
---@param jumpGravity float 跳跃重力
---@param freeFallGravity float 自由落体重力
---@return void
function XDlcCSharpFuncs:SetNpcGravity(uuid, jumpGravity, freeFallGravity)
end

---@desc 移动Npc（暂定）
---@param uuid int Npc对象的UUID
---@param vector Vector3 移动向量
---@return bool # 是否未受阻挡地移动（true表示没有受到阻挡）
function XDlcCSharpFuncs:MoveNpc(uuid, vector)
end

---@desc 设置NPC表现层偏移.重复调用时新覆盖旧.调用后记得最终要清零
---@param uuid int Npc对象的UUID
---@param offset Vector3 偏移向量
---@return void
function XDlcCSharpFuncs:SetNpcRLPositionOffset(uuid, offset)
end

---@desc 转向Npc
---@param npcUUID1 int 要转向的Npc对象的UUID
---@param npcUUID2 int 要朝向的Npc对象的UUID
---@param animName string 默认值:null 朝向后要播的动画
---@param onlyOnceAnim bool 默认值:false 非三段式动画
---@return void
function XDlcCSharpFuncs:TurnNpc(npcUUID1, npcUUID2, animName, onlyOnceAnim)
end

---@desc 转向SceneObj
---@param npcUUID int 要转向的Npc对象的UUID
---@param sceneObjectUUID int 要朝向的SceneObj对象的UUID
---@param animName string 默认值:null 朝向后要播的动画
---@param onlyOnceAnim bool 默认值:false 非三段式动画
---@return void
function XDlcCSharpFuncs:TurnSceneObject(npcUUID, sceneObjectUUID, animName, onlyOnceAnim)
end

---@desc 转向坐标
---@param npcUUID int 要转向的Npc对象的UUID
---@param pos Vector3 朝向坐标
---@param animName string 默认值:null 朝向后要播的动画
---@param onlyOnceAnim bool 默认值:false 非三段式动画
---@return void
function XDlcCSharpFuncs:TurnPos(npcUUID, pos, animName, onlyOnceAnim)
end

---@desc 按角度转向
---@param npcUUID int 要转向的Npc对象的UUID
---@param angle float 要旋转的角度
---@param animName string 默认值:null 朝向后要播的动画
---@param onlyOnceAnim bool 默认值:false 非三段式动画
---@return void
function XDlcCSharpFuncs:TurnAngle(npcUUID, angle, animName, onlyOnceAnim)
end

---@desc Npc 的水平方向上的角度差是否抵达视线角度最大值
---@param fstNpcUUID int
---@param sndNpcUUID int
---@return bool
function XDlcCSharpFuncs:IsNpcAngleReachMaxLookAtAngleOnHorizontal(fstNpcUUID, sndNpcUUID)
end

---@desc 向目标 Npc 位置旋转一次
---@param fstNpcUUID int 要转向的Npc对象的UUID
---@param sndNpcUUID int 要朝向的Npc对象的UUID
---@return void
function XDlcCSharpFuncs:TurnNpcOnce(fstNpcUUID, sndNpcUUID)
end

---@desc 开启注视
---@param fstNpcUUID int 要注视其它人的Npc对象的UUID
---@param sndNpcUUID int 被注视的Npc对象的UUID
---@param targetBoneName string 默认值:"LookAtNode" 目标骨骼名称
---@return void
function XDlcCSharpFuncs:EnableNpcLookAt(fstNpcUUID, sndNpcUUID, targetBoneName)
end

---@desc 关闭注视
---@param fstNpcUUID int 要注视其它人的Npc对象的UUID
---@return void
function XDlcCSharpFuncs:DisableNpcLookAt(fstNpcUUID)
end

---@desc 设置 Npc 指定目标型 IK 组的目标与权重，零权重表示完整取消。
---@param npcUUID int 承载 IK 的 Npc UUID
---@param ikKey string 区分大小写的 IK 组键
---@param weight float 组内每个 IK 使用的权重
---@param targetNpcUUID int 目标 Npc UUID；取消时传零
---@param targetBoneName string 目标 Npc 节点名
---@return void
function XDlcCSharpFuncs:SetNpcIKTarget(npcUUID, ikKey, weight, targetNpcUUID, targetBoneName)
end

---@desc 将 Npc 指定目标型 IK 组绑定到当前斩切相机正前方的运行时目标。
---@param npcUUID int 承载 IK 的 Npc UUID
---@param ikKey string 区分大小写的 IK 组键
---@param weight float 组内每个 IK 使用的权重，零权重表示完整取消
---@return void
function XDlcCSharpFuncs:SetNpcIKToSeverAttackCameraTarget(npcUUID, ikKey, weight)
end

---@param uuid int
---@param flag int
---@return void
function XDlcCSharpFuncs:AddNpcFlag(uuid, flag)
end

---@param uuid int
---@param flag int
---@return void
function XDlcCSharpFuncs:RemoveNpcFlag(uuid, flag)
end

---@desc 设置Npc忽略其他Npc的所有碰撞
---@desc 已包含同步和断线重连逻辑
---@param uuid int 设置的目标NpcUUID
---@param ignore bool true忽略，false取消忽略
---@return void
function XDlcCSharpFuncs:SetNpcIgnoreOtherNpcAllCollisions(uuid, ignore)
end

---@desc 检查Npc完整状态
---@desc 子状态填写-1 或 者当前主状态没有子状态时 子状态参数无效
---@desc 子状态ID请查阅“g工具表“的”NPC状态类型”子表
---@param uuid int
---@param mainState int 主状态 0待机 1移动 2跳跃 3技能 4受击 5濒死 6出生 7死亡 8被抓  9瘫痪 10乘骑
---@param subState int 默认值:-1 子状态，默认-1表示只检查主状态。
---@return bool # Npc状态和参数一致则返回true
function XDlcCSharpFuncs:CheckNpcFullActionState(uuid, mainState, subState)
end

---@desc 判断Npc的受击状态
---@param uuid int Npc对象的UUID
---@param state int 受击状态枚举，详见EHitType
---@return bool
function XDlcCSharpFuncs:CheckNpcBeHitState(uuid, state)
end

---@desc 获取Npc的受击状态
---@param uuid int Npc对象的UUID
---@return int # hitType #受击状态枚举，详见EHitType
function XDlcCSharpFuncs:GetNpcBeHitState(uuid)
end

---@desc 判断Npc是否处于后台
---@param uuid int
---@return bool
function XDlcCSharpFuncs:IsNpcBackState(uuid)
end

---@desc 切换玩家Npc
---@param uuid int 当前玩家NpcUuid
---@param operationKey int 切换的按键，参考 ENpcOperationKey.SwitchNpc1
---@return void
function XDlcCSharpFuncs:SwitchPlayerNpc(uuid, operationKey)
end

---@desc 按 NPC 配置新建并替换 Relink 玩家当前角色，保留玩家归属、阵营、位置和朝向。
---@param playerNpcUUID int 玩家当前受控角色 UUID
---@param npcId int 目标 NPC 配置 ID；使用一级基础属性、默认技能和出生效果
---@param resetCamera bool 默认值:false 是否将被替换玩家的镜头重置到默认角度，默认不重置
---@return bool # 是否受理；联机结果监听 RelinkPlayerNpcReplaced，新 UUID 为零表示失败
function XDlcCSharpFuncs:RequestReplaceRelinkPlayerNpc(playerNpcUUID, npcId, resetCamera)
end

---@desc 获取当前换人操作类型标志位
---@return int # 当前队伍换人类型位掩码（int，供 Lua 与 XDlcFightEnum 数字枚举比较）
function XDlcCSharpFuncs:GetSwitchType()
end

---@desc 设置当前换人操作类型标志位
---@param type ECharSwitchType 换人类型位掩码
---@param isOn bool 是否开启
---@return void
function XDlcCSharpFuncs:SetSwitchType(type, isOn)
end

---@desc 改变角色留场/离场状态。
---@desc 只能用于 Stay 与 Background 之间切换，不允许切到 Control。
---@desc 当前主控角色不能通过该接口退场；主控退场必须走换人流程。
---@desc 如果目标角色正在被换人流程或其他状态切换锁定，则返回 false。
---@param npcUuid int Npc对象的UUID
---@param state ECharState 目标状态，只允许 Stay 或 Background
---@param position Vector3 角色入场位置；切到 Stay 时生效，Lua 不应传 nil
---@return bool # 本地是否成功发起状态切换请求
function XDlcCSharpFuncs:ChangeCharStayState(npcUuid, state, position)
end

---@desc 启动策划驱动换人流程，创建换人锁、角色锁和换人上下文。
---@desc 返回的 LuaTable 只作为策划填充数据和上下文 handle，C# 侧仍保存权威绑定关系。
---@param keyId ENpcOperationKey 换人按钮的 keyId
---@return LuaTable # 换人上下文；当前不可换人时返回 nil
function XDlcCSharpFuncs:StartSwitchChar(keyId)
end

---@desc 放弃换人流程。switchContext 必须是 StartSwitchChar 返回的原上下文。
---@desc 校验失败时不会释放锁，避免误释放其他换人流程。
---@param switchContext LuaTable
---@return void
function XDlcCSharpFuncs:AbortSwitchChar(switchContext)
end

---@desc 执行换人流程。switchContext 必须匹配当前 C# 侧上下文。
---@desc 调用后进入异步执行阶段，等待服务端回包后释放换人锁和角色锁。
---@param switchContext LuaTable
---@param camBlendTime float
---@return void
function XDlcCSharpFuncs:ExecSwitchChar(switchContext, camBlendTime)
end

---@desc 查询本玩家有效换人模式。
---@return int # 换人模式枚举的整数值（int，供 Lua 与 XDlcFightEnum 数字枚举比较；无 Controller 时返回 Normal）
function XDlcCSharpFuncs:GetCharSwitchMode()
end

---@desc 设置换人规则；只有关卡逻辑或表现脚本允许修改默认规则。
---@param mode ECharSwitchMode
---@param setDefault bool 默认值:false
---@return bool
function XDlcCSharpFuncs:SetCharSwitchMode(mode, setDefault)
end

---@desc 查询当前玩法是否为指挥官PT。
---@return bool
function XDlcCSharpFuncs:Haru2IsCommanderPT()
end

---@desc 查询PT是否已正式生效；预激活不计入生效态。
---@return bool
function XDlcCSharpFuncs:Haru2IsPTActive()
end

---@desc 从现有Controller三态重建业务归属，不另存一份控制状态。
---@param npcUUID int
---@return ECharState
function XDlcCSharpFuncs:GetNpcCharState(npcUUID)
end

---@desc 快照当前Action；裸Action的Skill信息为0，无当前动作时返回false。
---@param npcUUID int
---@return bool
---@return int skillId
---@return int skillCastId
---@return int actionId
---@return int castId
function XDlcCSharpFuncs:TryGetNpcSkillLifecycle(npcUUID)
end

---@desc 玩家换人许可，包含玩法及现有系统禁用。
---@return bool
function XDlcCSharpFuncs:CanRequestPlayerSwitch()
end

---@desc 玩法回归专用入口，复用原执行/同步链，普通输入不可借用。
---@param npcUUID int
---@return LuaTable
function XDlcCSharpFuncs:StartGameplaySwitchChar(npcUUID)
end

---@desc 玩法初始化指挥官PT，指定结束后回归的固定主控Npc。
---@param npcUUID int
---@return bool
function XDlcCSharpFuncs:Haru2ConfigureCommanderPT(npcUUID)
end

---@desc 绑定本次启动技能释放并进入预激活，仅当前手操角色可发起。
---@param npcUUID int
---@param skillId int
---@param skillCastId int
---@return bool
function XDlcCSharpFuncs:Haru2BeginCommanderPT(npcUUID, skillId, skillCastId)
end

---@desc 消费启动动作帧事件，验证Npc、技能及动作释放代次。
---@param npcUUID int
---@param skillId int
---@param actionId int
---@param castId int
---@param eventName string
---@return bool
function XDlcCSharpFuncs:Haru2HandleCommanderPTFrame(npcUUID, skillId, actionId, castId, eventName)
end

---@desc 查询本关固定主控Npc的UUID。
---@return int
function XDlcCSharpFuncs:Haru2GetCommanderControlNpcUUID()
end

---@desc 查询PT结束后的回归请求是否仍未完成。
---@return bool
function XDlcCSharpFuncs:Haru2IsCommanderReturnPending()
end

---@desc 主控已回到固定角色后完成回归，并刷新下一轮准备条件。
---@return bool
function XDlcCSharpFuncs:Haru2CompleteCommanderReturn()
end

---@desc 获取Skill最近一次执行的CastId，延迟回调应保存该值以过滤旧批次。
---@param npcUUID int
---@param skillId int
---@return int
function XDlcCSharpFuncs:GetNpcSkillCastId(npcUUID, skillId)
end

---@desc 查询当前Action是否属于指定Skill执行；无动作的延迟或续段间隙返回false。
---@param npcUUID int
---@param skillId int
---@param skillCastId int
---@return bool
function XDlcCSharpFuncs:IsNpcSkillReleaseActive(npcUUID, skillId, skillCastId)
end

---@desc 获取某个坐标到地面的距离
---@param pos Vector3 世界坐标
---@param rayDist float 射线检测的最大距离, 超出此距离视为检测失败
---@return bool
---@return float dist # (第二个返回值)检测成功时返回距离值, 否则返回0
function XDlcCSharpFuncs:GetGroundDist(pos, rayDist)
end

---@desc 针对一个坐标进行NPC地面位置修正, 用于角色闪现
---@param startPos Vector3 位置矫正的起点参考坐标 (不是射线的起点位置)
---@param targetPos Vector3 位置矫正的目标参考坐标 (不是射线的终点位置)
---@param targetNpcUUID int targetNpcUUID 将要移动到该位置的目标npc,最终位置结果需要尽量保证可以容纳此npc
---@param rayDist float 向地面做射线检测的射线长度, 此长度内若未能找到地面, 则视为修正失败 可以理解为本次闪现所允许的向下位移的最大距离
---@param needRetreat bool targetPos处无法获取到地面时, 是否向startPos方向回退并继续尝试寻找地面
---@return bool # 位置修正是否成功
---@return Vector3 pos # (第二个返回值)修正成功时返回修正后的位置, 否则返回 startPos
function XDlcCSharpFuncs:FixGroundPosByNpc(startPos, targetPos, targetNpcUUID, rayDist, needRetreat)
end

---@desc 针对一个坐标进行NPC空中位置矫正, 用于角色闪现
---@param startPos Vector3 位置矫正的起点参考坐标 (不是射线的起点位置)
---@param targetPos Vector3 位置矫正的目标参考坐标 (不是射线的终点位置)
---@param targetNpcUUID int 将要移动到该位置的目标npc,最终位置结果需要尽量保证可以容纳此npc
---@param minHeight float 位置修正需要满足的最低浮空高度
---@return bool # 位置修正是否成功
---@return Vector3 pos # (第二个返回值)修正成功时返回修正后的位置, 否则返回 startPos
function XDlcCSharpFuncs:FixAirPosByNpc(startPos, targetPos, targetNpcUUID, minHeight)
end

---@desc 获取 Action 对应的离场动作列表
---@param npcUuid int Npc对象的UUID
---@param actionId int 默认值:0 ActionId，不传时使用单位当前Action
---@return List<int> # 离场动作列表
function XDlcCSharpFuncs:GetSwitchOutActionList(npcUuid, actionId)
end

---@desc 获取单位当前三态
---@param npcUUID int Npc对象的UUID
---@return int # 单位当前三态
function XDlcCSharpFuncs:GetCharState(npcUUID)
end

---@desc 根据 keyId 获取对应角色的 UUID
---@param keyId ENpcOperationKey 换人按钮的 keyId
---@return int # 对应角色的 UUID；无效 keyId 返回 0
function XDlcCSharpFuncs:GetCharByKey(keyId)
end

---@desc 获取当前在场角色的UUID
---@return int
function XDlcCSharpFuncs:GetCurChar()
end

---@desc 获取单位指定类型的全部登场技能配置
---@param npcUuid int Npc对象的UUID
---@param type ESwitchInActionType 登场技类型
---@param isInAir bool 是否为空中释放（按登场技表 AirGroundLimit 列过滤空地可用配置）
---@return List<XTableSwitchInSkillConfig> # 登场技能配置列表
function XDlcCSharpFuncs:GetSuperQteCfg(npcUuid, type, isInAir)
end

---@desc 设置本地主玩家的战斗状态
---@param isInCombat bool 是否进入战斗，true 入战，false 脱战
---@return void
function XDlcCSharpFuncs:SetCombatState(isInCombat)
end

---@desc 设置是否禁止玩家进行 3c 控制输入（仅客户端执行）
---@param forbid bool
---@return void
function XDlcCSharpFuncs:SetPlayerForbidControlInput(forbid)
end

---@desc 本地控制角色跳跃
---@desc TODO 目前仅用于本地控制角色使用, 待优化
---@param uuid int Npc对象的UUID
---@param isMoving bool 是否为跑跳
---@return void
function XDlcCSharpFuncs:Jump(uuid, isMoving)
end

---@desc 判断Npc的跳跃状态
---@param uuid int Npc对象的UUID
---@param state int 跳跃状态枚举，详见ENpcJumpState
---@return bool
function XDlcCSharpFuncs:CheckNpcJumpState(uuid, state)
end

---@desc 请找程序 ，没注释
---@param uuid int
---@param speed float
---@return void
function XDlcCSharpFuncs:SetNpcJumpLookAtSpeed(uuid, speed)
end

---@desc 用于传送后设置Npc为在地面(防止空中状态动量残留)
---@param uuid int
---@return void
function XDlcCSharpFuncs:TeleportResetNpcOnGround(uuid)
end

---@desc 带黑幕传送NPC(仅客户端使用)
---@param npcId int NpcUUID
---@param position Vector3 目标地点
---@param rotation Vector3 传送后朝向
---@param cb Action 传送后回调
---@return void
function XDlcCSharpFuncs:TeleportWithBlackUi(npcId, position, rotation, cb)
end

---@desc 设置Npc动画控制器层
---@param uuid int npc对象的UUID
---@param layerIndex int 动画层级
---@return void
function XDlcCSharpFuncs:SetNpcAnimationLayer(uuid, layerIndex)
end

---@desc 设置Actor是否可交互，目前支持NPC和SceneObject
---@param uuid int Actor对象的UUID
---@param enable bool 是否可交互
---@return void
function XDlcCSharpFuncs:SetActorInteractableComponentEnable(uuid, enable)
end

---@desc 通过PlaceId设置Actor是否可交互，目前支持NPC和SceneObject
---@param actorType int Actor对象类型枚举，参考ETargetActorType
---@param placeId int Actor对象的PlaceId
---@param enable bool 是否可交互
---@return void
function XDlcCSharpFuncs:SetActorInteractableComponentEnableByPlaceId(actorType, placeId, enable)
end

---@desc Actor是否可交互，目前支持NPC和SceneObject
---@param actorType int Actor对象类型枚举，参考ETargetActorType
---@param placeId int Actor对象的PlaceId
---@return bool
function XDlcCSharpFuncs:IsActorInteractableComponentByPlaceId(actorType, placeId)
end

---@desc 设置Npc FightTarget
---@param uuid int 要锁定npc的npc对象Uuid
---@param targetUuid int 被锁定的npc对象UUid
---@return void
function XDlcCSharpFuncs:SetFightTarget(uuid, targetUuid)
end

---@desc 获取Npc的 FightTarget的 uuid
---@param uuid int Npc对象的UUID
---@return int # FightTarget的UUID
function XDlcCSharpFuncs:GetFightTargetId(uuid)
end

---@desc 检查Npc是否存在FightTarget
---@param uuid int Npc对象的UUID
---@return bool # 存在返回true
function XDlcCSharpFuncs:CheckFightTarget(uuid)
end

---@desc 移出Npc的FightTarget
---@param uuid int Npc对象的UUID
---@return void
function XDlcCSharpFuncs:RemoveFightTarget(uuid)
end

---@desc 获取相对于Npc的偏移坐标位置
---@param uuid int Npc对象的UUID
---@param position Vector3 计算方向的位置坐标
---@param euler Vector3 偏移的角度
---@param distance float 偏移的长度
---@return Vector3 # 最终偏移的世界坐标
function XDlcCSharpFuncs:GetNpcOffsetPosition(uuid, position, euler, distance)
end

---@desc 获取Npc朝向目标位置世界坐标系的旋转
---@param uuid int Npc对象的UUID
---@param position Vector3 计算方向的位置坐标
---@param eulerOffset Vector3 偏移的角度
---@param isOnlyY bool 是否只是Y轴旋转
---@return Vector3 # 世界坐标下旋转的欧拉角
function XDlcCSharpFuncs:GetNpcOffsetRotation(uuid, position, eulerOffset, isOnlyY)
end

---@desc 获取相对于Npc的偏移向量（忽略npc自身旋转）
---@param uuid int Npc对象的UUID
---@param position Vector3 偏移的位置坐标
---@param euler Vector3 偏移的角度
---@param distance float 偏移的长度
---@return Vector3 # 最终偏移向量
function XDlcCSharpFuncs:GetNpcOffset(uuid, position, euler, distance)
end

---@desc 获取相对于Npc朝向的偏移坐标
---@param uuid int Npc对象的UUID
---@param euler Vector3 偏移的角度
---@param distance float 偏移的长度
---@return Vector3 # 最终偏移的世界坐标
function XDlcCSharpFuncs:GetNpcOffsetPositionByFacing(uuid, euler, distance)
end

---@desc 获得世界坐标系中的点在目标角色本地坐标系中的本地坐标
---@param pointInWorldSpace Vector3 世界坐标系中的点
---@param targetNpcUUID int 目标Npc的UUID
---@return Vector3
function XDlcCSharpFuncs:GetLocalPosInNpcLocalSpace(pointInWorldSpace, targetNpcUUID)
end

---@desc 移动Npc到指定位置
---@param uuid int Npc对象的UUID
---@param position Vector3 移动到的位置
---@return void
function XDlcCSharpFuncs:MoveToPosition(uuid, position)
end

---@desc Npc朝向指定位置
---@param uuid int Npc对象的UUID
---@param position Vector3 朝向的位置
---@return void
function XDlcCSharpFuncs:LookAtPositionImmediately(uuid, position)
end

---@desc 获取与目标的距离
---@param uuid int Npc对象的UUID
---@param targetUuid int 目标对象的UUID
---@param ignoreY bool 默认值:false 是否忽略Y轴，默认false，计算三维距离。
---@return float # 距离
function XDlcCSharpFuncs:GetNpcDistance(uuid, targetUuid, ignoreY)
end

---@desc 获取Npc的时间
---@param uuid int Npc对象的UUID
---@return float
function XDlcCSharpFuncs:GetNpcTime(uuid)
end

---@desc 检查Npc的时间是否大于指定时间加上额外时间的总和
---@param uuid int Npc对象的UUID
---@param time float 时间
---@param extraTime float 额外时间
---@return bool
function XDlcCSharpFuncs:CheckNpcTime(uuid, time, extraTime)
end

---@desc 设置Npc输入行为组
---@param uuid int Npc对象的UUID
---@param id int 输入行为组Id
---@return bool # 是否设置成功
function XDlcCSharpFuncs:SetNpcInputActionGroup(uuid, id)
end

---@desc 添加连线特效
---@param launcherNpcUUID int 释放者UUID
---@param fromUUID int 被连接的ActorA的UUID
---@param toUUID int 被连接的ActorB的UUID
---@param fromJoint string ActorA被连接的部位
---@param toJoint string ActorB被连接的部位
---@param effectName string 特效名
---@param updateAlways bool 默认值:false 是否一直更新，默认false，特效隐藏时不更新。
---@return int # 返回链接的Id
function XDlcCSharpFuncs:AddLink(launcherNpcUUID, fromUUID, toUUID, fromJoint, toJoint, effectName, updateAlways)
end

---@desc 根据位置添加连线特效
---@param from Vector3 链接的起始位置
---@param to Vector3 链接的终点位置
---@param effectName string 特效名
---@param launcherNpcUUID int 释放者UUID
---@param updateAlways bool 是否一直更新(否则隐藏不更新)
---@return int # 返回链接的Id
function XDlcCSharpFuncs:AddPosLink(from, to, effectName, launcherNpcUUID, updateAlways)
end

---@desc 检查连线特效是否存在
---@param linkId int 连接的Id
---@return bool # 是否存在该链接
function XDlcCSharpFuncs:CheckLink(linkId)
end

---@desc 查询连线特效的ActorA和B的UUID
---@param linkId int 连接的Id
---@return int # ActorA的Id
---@return int actorBUUID # ActorB的Id
function XDlcCSharpFuncs:QueryLinkActor(linkId)
end

---@desc 移除指定的连线特效
---@param launcherNpcUUID int 施放者的UUID
---@param linkId int 链接的Id
---@return void
function XDlcCSharpFuncs:RemoveLink(launcherNpcUUID, linkId)
end

---@desc 移除指定Actor的所有连线特效
---@param launcherNpcUUID int 施放者的UUID
---@param actorUUID int Actor的UUID
---@return void
function XDlcCSharpFuncs:RemoveAllActorLink(launcherNpcUUID, actorUUID)
end

---@desc 移除指定Npc创造的所有PosLink
---@param launcherNpcUUID int 施放者的UUID
---@return void
function XDlcCSharpFuncs:RemoveAllNpcPosLink(launcherNpcUUID)
end

---@desc 添加多段曲线连线特效
---@param launcherNpcUUID int 释放者UUID
---@param effectName string 特效名
---@param curvature float 特效曲率
---@param npcUUIDs List<int> 按连接顺序排列的Npc UUID列表，至少2个
---@param joint string 连接骨骼(找不到骨骼时用根点 + 高度偏移)
---@param heightOffset float 无骨骼时的高度偏移
---@param effectNpcUUID int 添加特效发起人的Npc UUID，加载特效时取其ModelHash，0表示不指定
---@return int # 返回链接的Id，失败时为0
function XDlcCSharpFuncs:DoAddParagraphsCurveEffect(launcherNpcUUID, effectName, curvature, npcUUIDs, joint, heightOffset, effectNpcUUID)
end

---@desc 创建定时骨骼间移动特效：从 npc 的起点骨骼移动到 target 的终点骨骼，耗时 time 秒。
---@param effectName string 特效名
---@param npcUUID int 起点Npc的UUID
---@param npcBone string 起点骨骼名
---@param targetUUID int 终点Npc的UUID
---@param targetBone string 终点骨骼名
---@param time float 从起点移动到终点的耗时（秒）
---@param endTime float 到达终点后继续存在的时间，-1 表示走特效自身生命周期
---@param scale float 目标缩放
---@param fadeTime float 缩放从 1 渐变到 scale 的时长，&lt;=0 表示直接使用 scale
---@return int # 可用于 RemoveBoneEffect 移除的 id（失败返回 0）
function XDlcCSharpFuncs:DoCreateBoneEffectByTime(effectName, npcUUID, npcBone, targetUUID, targetBone, time, endTime, scale, fadeTime)
end

---@desc 创建速度型骨骼间移动特效：以初速度 speed、加速度 acceleration 从 npc 的起点骨骼移动到 target 的终点骨骼。
---@param effectName string 特效名
---@param npcUUID int 起点Npc的UUID
---@param npcBone string 起点骨骼名
---@param targetUUID int 终点Npc的UUID
---@param targetBone string 终点骨骼名
---@param speed float 初速度
---@param acceleration float 加速度
---@param endTime float 到达终点后继续存在的时间，-1 表示走特效自身生命周期
---@param scale float 目标缩放
---@param fadeTime float 缩放从 1 渐变到 scale 的时长，&lt;=0 表示直接使用 scale
---@return int # 可用于 RemoveBoneEffect 移除的 id（失败返回 0）
function XDlcCSharpFuncs:DoCreateBoneEffectBySpeed(effectName, npcUUID, npcBone, targetUUID, targetBone, speed, acceleration, endTime, scale, fadeTime)
end

---@desc 移除骨骼间移动特效
---@param id int DoCreateBoneEffectByTime / DoCreateBoneEffectBySpeed 返回的 id
---@return void
function XDlcCSharpFuncs:RemoveBoneEffect(id)
end

---@desc 获取Npc的属性值
---@param uuid int Npc的UUID
---@param attribType ENpcAttrib Npc属性类型枚举
---@return int
function XDlcCSharpFuncs:GetNpcAttribValue(uuid, attribType)
end

---@desc 获取Npc的属性最大值
---@param uuid int Npc的UUID
---@param attribType ENpcAttrib Npc属性类型枚举
---@return int
function XDlcCSharpFuncs:GetNpcAttribMaxValue(uuid, attribType)
end

---@desc 增加Npc属性的加成值
---@param uuid int npcid
---@param attribType ENpcAttrib 属性类型
---@param value int 基础值
---@param percent int 万分比加成
---@return void
function XDlcCSharpFuncs:AddNpcAttribAdditive(uuid, attribType, value, percent)
end

---@desc 修改NPC当前属性 战斗2.0需求
---@param npcUUid int NPCUUid
---@param attribType int 属性枚举
---@param value int 数值
---@param percent int 万分比
---@return void
function XDlcCSharpFuncs:ChangeAttribValue(npcUUid, attribType, value, percent)
end

---@desc Relink固定值治疗Npc
---@param launcherNpcUUID int
---@param targetNpcUUID int
---@param value int
---@param magicId int
---@param skillActionId int
---@return void
function XDlcCSharpFuncs:NpcCureRelinkByValue(launcherNpcUUID, targetNpcUUID, value, magicId, skillActionId)
end

---@desc 检查Npc与位置的距离是否小于指定距离
---@param uuid int Npc的UUID
---@param position Vector3 指定位置
---@param distance float 指定距离
---@param ignoreY bool 是否忽略Y轴
---@return bool
function XDlcCSharpFuncs:CheckNpcPositionDistance(uuid, position, distance, ignoreY)
end

---@desc 获取Npc与位置的距离
---@param uuid int Npc的UUID
---@param position Vector3 指定位置
---@param ignoreY bool 是否忽略Y轴
---@return float
function XDlcCSharpFuncs:GetNpcToPositionDistance(uuid, position, ignoreY)
end

---@desc 3.6自走棋造成伤害（仅单机使用）
---@param launcherNpcUUID int 施放者NpcUUID
---@param targetNpcUUID int 目标NpcUUID
---@param partId int 受击部位Id
---@param magicId int MagicId
---@param kind int 伤害类型(由策划配表定义）
---@param permyriad int 伤害万分比
---@param elementType int 元素类型
---@param hackValue int 骇破伤害
---@param hackPermyriad int 骇破伤害万分比
---@param skillCap int 技能伤害上限
---@return void
function XDlcCSharpFuncs:DamageRelinkStandalone(launcherNpcUUID, targetNpcUUID, partId, magicId, kind, permyriad, elementType, hackValue, hackPermyriad, skillCap)
end

---@desc 3.6自走棋造成治疗（仅单机使用）
---@param launcherNpcUUID int 施放者NpcUUID
---@param targetNpcUUID int 目标NpcUUID
---@param magicId int MagicId
---@param attribType int 属性类型
---@param type int 治疗类型
---@param value int 治疗量
---@param permyriad int 技能恢复倍率万分比
---@param useTargetAttrib bool 是否使用目标属性
---@param useHealAmpP bool 使用恢复强度
---@return void
function XDlcCSharpFuncs:CureRelinkStandalone(launcherNpcUUID, targetNpcUUID, magicId, attribType, type, value, permyriad, useTargetAttrib, useHealAmpP)
end

---@desc 获取Npc护盾总值
---@param uuid int
---@return int
function XDlcCSharpFuncs:GetNpcProtector(uuid)
end

---@desc 根据类型获取Npc护盾值
---@param uuid int
---@param type int 护盾类型
---@return int
function XDlcCSharpFuncs:GetNpcProtectorByType(uuid, type)
end

---@desc 添加护盾 (Buff脚本限定)
---@param value int 值
---@param type EDamageType 护盾类型
---@param priority int 优先级
---@return void
function XDlcCSharpFuncs:AddProtector(value, type, priority)
end

---@desc 移除护盾 (Buff脚本限定)
---@return void
function XDlcCSharpFuncs:RemoveProtector()
end

---@desc 检测基于Npc计算出的射线是否命中静态碰撞体（地形 & 场景物体 & 关卡障碍）
---@param npcUUID int NPC的UUID
---@param posOffset Vector3 射线原点基于NPC位置的偏移
---@param rotOffset Vector3 射线方向基于NPC朝向的旋转偏移
---@param distance float 射线长度
---@return bool # 是否命中碰撞体
---@return Vector3 hitPos # (第二个返回值)命中的障碍位置
function XDlcCSharpFuncs:CheckNpcRayCastStaticCollider(npcUUID, posOffset, rotOffset, distance)
end

---@desc 检测基于Npc计算出的射线是否命中关卡障碍
---@param npcUUID int NPC的UUID
---@param posOffset Vector3 射线原点基于NPC位置的偏移
---@param rotOffset Vector3 射线方向基于NPC朝向的旋转偏移
---@param distance float 射线长度
---@return bool # 是否命中障碍
---@return Vector3 hitPos # (第二个返回值)命中的障碍位置
function XDlcCSharpFuncs:CheckNpcRayCastObstacle(npcUUID, posOffset, rotOffset, distance)
end

---@desc 检测基于Npc计算出的球体是否碰撞到关卡障碍
---@param npcUUID int NPC的UUID
---@param posOffset Vector3 计算球体最终位置的射线原点基于NPC位置的偏移
---@param rotOffset Vector3 计算球体最终位置的射线方向基于NPC朝向的旋转偏移
---@param distance float 计算球体最终位置的射线长度
---@param radius float 球体半径
---@return bool # 是否碰撞到关卡障碍
function XDlcCSharpFuncs:CheckNpcSphereObstacle(npcUUID, posOffset, rotOffset, distance, radius)
end

---@desc 检测世界坐标系下的射线是否命中关卡障碍
---@param npcUUID int NPC的UUID
---@param pos Vector3 射线原点世界坐标系位置
---@param rot Vector3 射线世界坐标系旋转
---@param distance float 射线距离
---@return bool # 是否命中障碍
---@return Vector3 hitPos # (第二个返回值)命中的障碍位置
function XDlcCSharpFuncs:CheckRayCastObstacle(npcUUID, pos, rot, distance)
end

---@desc 检测世界坐标系下的球体是否碰撞到关卡障碍
---@param npcUUID int NPC的UUID
---@param pos Vector3 球体世界坐标系位置
---@param radius float 球体半径
---@return bool # 球体是否碰到障碍
function XDlcCSharpFuncs:CheckSphereObstacle(npcUUID, pos, radius)
end

---@desc 获取Npc最大仇恨的目标NPC的UUID
---@param uuid int 当前Npc的UUID
---@return int # 最大仇恨的NpcUUID（返回0没有）
function XDlcCSharpFuncs:GetMaxThreatNpc(uuid)
end

---@desc 获取Npc最小仇恨的目标NPC的UUID
---@param uuid int 当前Npc的UUID
---@return int # 最小仇恨的NpcUUID（返回0没有）
function XDlcCSharpFuncs:GetMinThreatNpc(uuid)
end

---@desc 检查Npc仇恨列表是否为空（不为空返回true）
---@param uuid int 当前Npc的UUID
---@return bool
function XDlcCSharpFuncs:CheckThreatList(uuid)
end

---@desc 检查Npc仇恨值列表是否为空（不为空返回true）
---@param uuid int 当前Npc的UUID
---@return bool
function XDlcCSharpFuncs:CheckThreatValueList(uuid)
end

---@desc 检查Npc强仇恨列表是否为空（不为空返回true）
---@param uuid int 当前Npc的UUID
---@return bool
function XDlcCSharpFuncs:CheckForceThreatList(uuid)
end

---@desc 检查目标Npc是否在当前Npc的仇恨列表中
---@param uuid int 当前Npc的UUID
---@param targetUUID int 目标Npc的UUID
---@return bool
function XDlcCSharpFuncs:CheckNpcInThreatList(uuid, targetUUID)
end

---@desc 获取当前Npc对目标NPC的仇恨值
---@desc 如果目标不在仇恨列表返回 0
---@param uuid int 当前Npc的UUID
---@param targetUUID int 目标Npc的UUID
---@return int
function XDlcCSharpFuncs:GetThreatValue(uuid, targetUUID)
end

---@desc 检查目标Npc是不是最高仇恨目标
---@param uuid int 要检查的NpcUUID
---@param targetUUID int 目标NpcUUID
---@return bool
function XDlcCSharpFuncs:CheckNpcIsIsFirstThreat(uuid, targetUUID)
end

---@desc 获取最高仇恨值的Npc
---@param uuid int 要查询的NpcUUID
---@return int # 最高仇恨值的Npc的UUID
function XDlcCSharpFuncs:GetMaxThreatValueNpc(uuid)
end

---@desc 获取最低仇恨值的Npc
---@param uuid int 要查询的NpcUUID
---@return int # 最低仇恨值的Npc的UUID
function XDlcCSharpFuncs:GetMinThreatValueNpc(uuid)
end

---@desc 添加仇恨值
---@param uuid int 要添加仇恨的NpcUUID
---@param targetUUID int 目标的Npc的UUID
---@param ratioValue int 仇恨值比例
---@param value int 仇恨值
---@return void
function XDlcCSharpFuncs:AddThreat(uuid, targetUUID, ratioValue, value)
end

---@desc 设置目标Npc为最高仇恨值Npc
---@param uuid int Npc的UUID
---@param targetNpcUUID int 目标NpcUUID
---@return void
function XDlcCSharpFuncs:SetMaxThreatValueNpc(uuid, targetNpcUUID)
end

---@desc 检查目标Npc是否在仇恨值列表中
---@param uuid int NpcUUID
---@param targetUUID int 目标NpcUUID
---@return bool
function XDlcCSharpFuncs:CheckNpcInThreatValueList(uuid, targetUUID)
end

---@desc 检查目标Npc是否在强仇列表中
---@param uuid int NpcUUID
---@param targetUUID int 目标NpcUUID
---@return bool
function XDlcCSharpFuncs:CheckNpcInThreatForceList(uuid, targetUUID)
end

---@desc 带有过渡的进入自定义表演流程
---@param uuid int npcUUid
---@param animName string 自定义表演动画
---@param inTransitionDuration float 进入表演前的过渡时间
---@param outTransitionDuration float 离开表演后的过渡时间
---@param needTurn bool 默认值:false 是否需要旋转
---@param interactFacePos Vector3 默认值:default 旋转后面向的目标位置
---@param onlyOnceAnim bool 默认值:false 非三段式
---@return void
function XDlcCSharpFuncs:PlayNpcCustomPerformAnim(uuid, animName, inTransitionDuration, outTransitionDuration, needTurn, interactFacePos, onlyOnceAnim)
end

---@desc 中止当前表演状态
---@param uuid int
---@return void
function XDlcCSharpFuncs:StopNpcPerformAnim(uuid)
end

---@desc 设置Npc部位忽略所有Npc碰撞
---@param uuid int 要设置的NpcUUID
---@param partId int 部位Id
---@param ignore bool 是否忽略
---@return void
function XDlcCSharpFuncs:SetNpcPartCollidersIgnoreAllOtherNpc(uuid, partId, ignore)
end

---@desc 开关Npc的单个部位配置组。配置组同时影响碰撞盒显隐与部位生效Tag，内部会同步到镜像端
---@param npcUUID int 要操作的NpcUUID
---@param groupId int 配置组Id，Npc内唯一
---@param activeMode EPartConfigGroupActiveMode 激活模式：0全部关闭 1全部打开 2使用配置组内的Operation
---@return void
function XDlcCSharpFuncs:PartConfigGroupOperateNpc(npcUUID, groupId, activeMode)
end

---@desc 设置Npc骨骼抖动时间缩放
---@param uuid int 要设置的NpcUUID
---@param isGetFromNpc bool 时间缩放是否依赖Npc的时间缩放
---@return void
function XDlcCSharpFuncs:SetNpcBoneShakeTimeScale(uuid, isGetFromNpc)
end

---@desc 设置Npc透视
---@param npcUUID int 要设置的NpcUUID
---@param enable bool 是否开启透视效果
---@return void
function XDlcCSharpFuncs:SetNpcDither(npcUUID, enable)
end

---@desc 设置Npc模型节点显隐(不同步)
---@param npcUUID int 要设置的NpcUUID
---@param jointName string 节点名（为空时为根节点）
---@param active bool 是否显示模型
---@return void
function XDlcCSharpFuncs:SetNpcJointActive(npcUUID, jointName, active)
end

---@desc 设置 Npc 锁定骨骼点跟随目标 Npc，仅客户端使用
---@param npcPlaceId int 要进行跟随的 Npc PlaceId
---@param lockJointName string 锁定的骨骼名
---@param posOffset Vector3 坐标偏移量
---@param isFollowMasterPlayer bool 跟随目标是否是主玩家
---@param followTargetNpcPlaceId int 默认值:0
---@return void
function XDlcCSharpFuncs:SetNpcNodeLockFollow(npcPlaceId, lockJointName, posOffset, isFollowMasterPlayer, followTargetNpcPlaceId)
end

---@desc 设置 Npc 直接跟随目标 Npc，仅客户端使用
---@param npcUUID int 要进行跟随的 Npc UUID
---@param maxIdleRange float 最大闲置半径
---@param startFollowRange float 开始跟随半径
---@param useNavMesh bool 是否使用网格寻路
---@param idleLookAtTarget bool 闲置时注视玩家
---@param enableForceTeleport bool 是否开启范围外传送
---@param teleportRange float 触发传送的距离
---@param isFollowMasterPlayer bool 跟随目标是否是主玩家
---@param followTargetNpcUUID int 默认值:0 若不跟随主玩家，要跟随的 Npc UUID
---@param expectedMovingRotateAngularSpeed float 默认值:0 预期移动旋转速度（仅在不使用寻路时生效）
---@return void
function XDlcCSharpFuncs:SetNpcDirectlyFollow(npcUUID, maxIdleRange, startFollowRange, useNavMesh, idleLookAtTarget, enableForceTeleport, teleportRange, isFollowMasterPlayer, followTargetNpcUUID, expectedMovingRotateAngularSpeed)
end

---@desc 设置 Npc 停止跟随
---@param npcUUID int 要进行跟随的 Npc UUID
---@return void
function XDlcCSharpFuncs:SetNpcStopFollow(npcUUID)
end

---@desc 使Npc从坐下
---@param npcUUID int npcUUID
---@param position Vector3 座位坐标
---@param rotation Vector3 坐下朝向
---@return void
function XDlcCSharpFuncs:DoNpcSitDown(npcUUID, position, rotation)
end

---@desc 通过PlaceId使得LevelNpc从坐下
---@param npcPlaceId int level配置组的Npc placeId
---@param position Vector3 座位坐标
---@param rotation Vector3 坐下朝向
---@return void
function XDlcCSharpFuncs:DoNpcSitDownByPlaceId(npcPlaceId, position, rotation)
end

---@desc 令Npc从坐下状态转为站起，需要先让NpcSitDown
---@param npcUUID int
---@return void
function XDlcCSharpFuncs:DoNpcSitUp(npcUUID)
end

---@desc 通过PlaceId使得LevelNpc从坐下状态转为站起，需要先让NpcSitDown
---@param npcPlaceId int level配置组的Npc placeId
---@return void
function XDlcCSharpFuncs:DoNpcSitUpByPlaceId(npcPlaceId)
end

---@desc 检查Npc是否有指定Flag
---@param npcUUID int
---@param flag ENpcFlag
---@return bool
function XDlcCSharpFuncs:CheckNpcFlag(npcUUID, flag)
end

---@desc 设置Npc淡入淡出
---@param npcUUID int
---@param isFadeIn bool
---@param duration float
---@return void
function XDlcCSharpFuncs:SetNpcFade(npcUUID, isFadeIn, duration)
end

---@desc 生态构造体AI - 当状态切换时组件变化
---@param placeId int
---@param stateId int
---@return bool
function XDlcCSharpFuncs:OnEcologyConstructCmpChangeState(placeId, stateId)
end

---@desc 生态构造体AI - 读取寻路路径数据
---@param uuid int npc uid
---@param startStateId int 路径起点状态Id
---@param endStateId int 路径终点状态Id
---@return List<List<Vector3>>
function XDlcCSharpFuncs:GetEcologyConstructStateRouteData(uuid, startStateId, endStateId)
end

---@desc 生态构造体AI - 读取状态初始坐标
---@param uuid int npc uid
---@param stateId int
---@return Vector3
function XDlcCSharpFuncs:GetEcologyConstructStateInitPos(uuid, stateId)
end

---@desc 通过PlaceId设置npc的交互选项开启状态
---@desc 无法和选项的显示条件组兼容
---@param placeId int
---@param optionId int
---@param active bool
---@return bool
function XDlcCSharpFuncs:SetNpcInteractOptionActive(placeId, optionId, active)
end

---@desc 通过PlaceId设置npc的交互选项仅有OptionId显示
---@desc 无法和选项的显示条件组兼容
---@param placeId int
---@param optionId int
---@return bool
function XDlcCSharpFuncs:SetNpcInteractOneOptionActive(placeId, optionId)
end

---@desc 判断npc是否在与玩家交互中
---@param placeId int
---@return bool
function XDlcCSharpFuncs:CheckNpcIsInInteract(placeId)
end

---@desc 通过PlaceId设置场景物件的交互选项开启状态
---@param placeId int
---@param optionId int
---@param active bool
---@return bool
function XDlcCSharpFuncs:SetSceneObjectInteractOptionActive(placeId, optionId, active)
end

---@desc 通过PlaceId设置sceneObject的交互选项仅有OptionId显示
---@param placeId int
---@param optionId int
---@return bool
function XDlcCSharpFuncs:SetSceneObjectInteractOneOptionActive(placeId, optionId)
end

---@desc 判断sceneObject是否在交互中
---@param placeId int
---@return bool
function XDlcCSharpFuncs:CheckSceneObjectIsInInteract(placeId)
end

---@desc 设置玩家级屏幕瞄准交互的判定框半径
---@desc 该值为玩家全局通用值，对 ScreenAim 模式的可交互对象生效；传入小于等于 0 的值时恢复为默认值，在离开关卡后恢复为默认值
---@desc 默认值配置位于 \Table\Client\StatusSyncFight\FightConfig.tab
---@param rect Vector2 判定框尺寸（单位像素，以 1920*1080 分辨率为基准自动缩放）
---@return void
function XDlcCSharpFuncs:SetInteractScreenAimRadius(rect)
end

---@desc 设置状态树任务上下文
---@param contextId int
---@param status EStateTreeRunStatus EStateTreeRunStatus
---@return bool
function XDlcCSharpFuncs:SetStateTreeTaskContext(contextId, status)
end

---@desc 设置计算伤害前上下文
---@param contextId int 上下文Id
---@param PhysicalPermyriad double 物理倍率
---@param ElementPermyriad double 元素倍率
---@param hackDamage int hack伤害
---@param HackPermyriad int hack倍率
---@param isCrit bool 默认值:false 是否暴击，默认false。
---@return void
function XDlcCSharpFuncs:SetBeforeDamageMagicContext(contextId, PhysicalPermyriad, ElementPermyriad, hackDamage, HackPermyriad, isCrit)
end

---@desc 设置计算伤害前上下文 韧性倍率
---@param contextId int 上下文Id
---@param breakPermyraid int 韧性倍率
---@return void
function XDlcCSharpFuncs:SetBeforeDamageMagicContextBreak(contextId, breakPermyraid)
end

---@desc 设置计算伤害后上下文
---@param contextId int 上下文Id
---@param physicalDamage double 最终物理伤害
---@param elementDamage double 最终元素伤害
---@param finalHackDamage double 最终Hack伤害
---@return void
function XDlcCSharpFuncs:SetAfterDamageMagicContext(contextId, physicalDamage, elementDamage, finalHackDamage)
end

---@desc 设置计算伤害后上下文 韧性倍率
---@param contextId int 上下文Id
---@param finalBreakDamage int 最终韧性倍率
---@return void
function XDlcCSharpFuncs:SetAfterDamageMagicContextBreak(contextId, finalBreakDamage)
end

---@desc 设置计算治疗前上下文
---@param contextId int 上下文Id
---@param value double 基础值
---@param permyraid double 万分比
---@return void
function XDlcCSharpFuncs:SetBeforeCureMagicContext(contextId, value, permyraid)
end

---@desc 设置计算治疗后上下文
---@param contextId int 上下文Id
---@param finalValue double 最终值
---@return void
function XDlcCSharpFuncs:SetAfterCureMagicContext(contextId, finalValue)
end

---@desc 添加伤害上下文附加值
---@param contextId int contextId
---@param attrType int 属性枚举
---@param v int 固定值
---@param p int 万分比
---@return void
function XDlcCSharpFuncs:AddDamageMagicContextValue(contextId, attrType, v, p)
end

---@desc 设置伤害上下文附加值
---@param contextId int contextId
---@param attrType int 属性枚举
---@param v int 固定值
---@param p int 万分比
---@return void
function XDlcCSharpFuncs:SetDamageMagicContextValue(contextId, attrType, v, p)
end

---@desc 添加治疗上下文附加值
---@param contextId int contextId
---@param attrType int 属性枚举
---@param v int 固定值
---@param p int 万分比
---@return void
function XDlcCSharpFuncs:AddCureMagicContextValue(contextId, attrType, v, p)
end

---@desc 设置治疗上下文附加值
---@param contextId int contextId
---@param attrType int 属性枚举
---@param v int 固定值
---@param p int 万分比
---@return void
function XDlcCSharpFuncs:SetCureMagicContextValue(contextId, attrType, v, p)
end

---@desc 修改技能预输入上下文
---@param contextId int 上下文Id
---@param targetType int 目标类型
---@param targetUUID int 目标UUID
---@param targetPos Vector3 目标位置
---@param searchTargetUID long 索敌目标UID
---@return void
function XDlcCSharpFuncs:SetCastSkillByInputActionBeforeValue(contextId, targetType, targetUUID, targetPos, searchTargetUID)
end

---@desc 修改弹刀上下文
---@param contextId int 上下文Id
---@param success bool 弹刀是否成功
---@return void
function XDlcCSharpFuncs:SetTriggerCounterContextValue(contextId, success)
end

---@desc 以Npc为半径搜索符合条件的Npc
---@param centerNpcUuid int Npc对象的UUID
---@param campValue int 阵营，详细见枚举ENpcCampType
---@param typeValue int npc类型，详细见枚举ENpcTargetType
---@param range float 半径范围
---@param rangeCoe int 范围系数
---@return int # Npc对象的UUID
function XDlcCSharpFuncs:SearchNpc(centerNpcUuid, campValue, typeValue, range, rangeCoe)
end

---@desc 【使用了相机方向，仅限玩家npc调用】搜索npc
---@param selfNpcUuid int 玩家操控的Npc对象UUID
---@param campValue int 阵营，详细见枚举ENpcCampType
---@param typeValue int npc类型，详细见枚举ENpcTargetType
---@param range float 半径范围
---@param rangeCoe int 范围系数
---@param angleCoe int 范围系数
---@return int # Npc对象的UUID
function XDlcCSharpFuncs:SearchNpcForRole(selfNpcUuid, campValue, typeValue, range, rangeCoe, angleCoe)
end

---@desc 【使用了相机方向，仅限玩家npc调用】搜索npc部位
---@param selfNpcUuid int 玩家操控的Npc对象UUID
---@param campValue int 阵营，详细见枚举ENpcCampType
---@param typeValue int npc类型，详细见枚举ENpcTargetType
---@param range float 半径范围
---@param rangeCoe int 范围系数
---@param angleCoe int 范围系数
---@return LuaTable # { NpcUUID:目标NpcId PartId:部位Id PartBoneUID:部位骨骼id}
function XDlcCSharpFuncs:SearchNpcPartForRole(selfNpcUuid, campValue, typeValue, range, rangeCoe, angleCoe)
end

---@desc 获取首个搜索目标的UID并输出其是否在索敌几何范围内，若无目标则返回0。
---@desc Lua侧: out参数不占实参, isInArea作为第二返回值(false=因[索敌无视几何范围]状态在范围外入选); 无目标时为true。
---@desc 存量2参调用 local uid = proxy:GetFirstSearchTarget(uuid, type) 不受影响, 需要时可 local uid, isInArea = ... 取第二返回值。
---@param uuid int 当前Npc的uuid
---@param npcTargetType int Npc目标类型(ENpcTargetType)
---@param configOverride int 默认值:-1 configId
---@param searcheMode int 默认值:0 搜索模式(0和1都是默认，2是三级索敌)
---@return long
---@return bool isInArea # 目标是否在索敌几何范围内
function XDlcCSharpFuncs:GetFirstSearchTarget(uuid, npcTargetType, configOverride, searcheMode)
end

---@desc 获取搜索目标列表，若无则返回null。
---@param uuid int 当前Npc的uuid
---@param npcTargetType int Npc目标类型(ENpcTargetType)
---@param configOverride int 默认值:-1
---@return LuaTable
function XDlcCSharpFuncs:GetSearchTargetList(uuid, npcTargetType, configOverride)
end

---@desc 获取索敌/锁定目标的位置
---@param searchTargetUID long 索敌/锁定目标的UID
---@return Vector3
function XDlcCSharpFuncs:GetSearchTargetPosition(searchTargetUID)
end

---@desc 切换当前单位的索敌权重模式
---@param uuid int 当前单位的uuid
---@param mode ESearchTargetMode
---@param searchConfigId int 权重模式配置Id
---@return void
function XDlcCSharpFuncs:SwitchSearchMode(uuid, mode, searchConfigId)
end

---@desc 获取当前锁定的目标（优先级 强制>硬锁>软锁）
---@return long # 返回锁定目标的UID
---@return int actorUUID # 返回锁定目标所属的ActorUUID
function XDlcCSharpFuncs:GetLockTarget()
end

---@desc 获取当前锁定的目标类型
---@return int # 锁定目标类型 ELockTargetType
function XDlcCSharpFuncs:GetCurLockTargetType()
end

---@desc 设置软锁基础配置
---@param configId int 软锁配置Id
---@return void
function XDlcCSharpFuncs:SetBaseSoftLockTargetConfig(configId)
end

---@desc 设置指定NPC软锁配置
---@param npcUUID int NpcUUID
---@param configId int 软锁配置Id
---@return void
function XDlcCSharpFuncs:SetNpcSoftLockTargetConfig(npcUUID, configId)
end

---@desc 设置软锁目标
---@param npcUUID int 要锁定的NpcUUID
---@param targetUID long 锁定目标的UID
---@return void
function XDlcCSharpFuncs:SetSoftLock(npcUUID, targetUID)
end

---@desc 设置软锁目标到指定部位
---@param npcUUID int 要锁的NpcUUID
---@param targetNpcUUID int 要锁的NpcUUID
---@param partId int 部位Id，传入 0 且目标没有 0 部位时使用配置的默认部位
---@return void
function XDlcCSharpFuncs:SetSoftLockToPart(npcUUID, targetNpcUUID, partId)
end

---@desc 取消软锁目标
---@param npcUUID int 要解锁的NpcUUID
---@return void
function XDlcCSharpFuncs:CancelSoftLockTarget(npcUUID)
end

---@desc 设置硬锁锁目标
---@param npcUUID int 要锁的NpcUUID
---@param targetUID long 锁定目标的UID
---@return void
function XDlcCSharpFuncs:SetHardLock(npcUUID, targetUID)
end

---@desc 通过索敌设置硬锁目标：无硬锁目标时取权重最高者，已有硬锁目标时切换到第一个非当前目标
---@param npcUUID int 执行锁定的NpcUUID
---@return void
function XDlcCSharpFuncs:SetHardLockBySearch(npcUUID)
end

---@desc 设置硬锁锁目标到指定部位
---@param npcUUID int 执行锁定的NpcUUID
---@param targetNpcUUID int 被锁的NpcUUID
---@param partId int 部位Id
---@return void
function XDlcCSharpFuncs:SetHardLockToPart(npcUUID, targetNpcUUID, partId)
end

---@desc 取消硬锁目标
---@param npcUUID int 要锁的NpcUUID
---@return void
function XDlcCSharpFuncs:CancelHardLockTarget(npcUUID)
end

---@desc 通知 Relink 目标血条的增伤统计变化
---@param targetUUID int 增伤所属目标的UUID
---@param boostPercent int 增伤百分比(直接用于显示)
---@return void
function XDlcCSharpFuncs:NotifyRelinkDamageBoostChanged(targetUUID, boostPercent)
end

---@desc 设置强制锁定到指定Npc的部位
---@param npcUUID int 要锁定的NpcUUID
---@param partId int 部位Id
---@return void
function XDlcCSharpFuncs:SetAllPlayerForceLockToPart(npcUUID, partId)
end

---@desc 取消强制锁定
---@return void
function XDlcCSharpFuncs:CanceAllPlayerForceLockTarget()
end

---@desc 设置破韧锁(强制锁)定到指定Npc的部位
---@param npcUUID int 要锁定的NpcUUID
---@param partId int 部位Id
---@return void
function XDlcCSharpFuncs:SetAllPlayerBreakResilienceLockToPart(npcUUID, partId)
end

---@desc 取消破韧锁(强制锁)
---@return void
function XDlcCSharpFuncs:CanceAllPlayerBreakResilienceLockTarget()
end

---@desc 获取Npc当前锁定部位的挂点名字
---@param npcUUID int 执行锁定的NpcUUID
---@return string # 锁定部位UPartBone的GameObject名字，未锁定或锁定目标不是部位时返回空字符串
function XDlcCSharpFuncs:GetNpcLockPartBoneName(npcUUID)
end

---@desc 检查Npc对应key的Int类型字典值是否存在
---@param npcId int
---@param key int
---@return bool
function XDlcCSharpFuncs:CheckNpcNoteInt(npcId, key)
end

---@desc 检查Npc对应key的float类型字典值是否存在
---@param npcId int
---@param key int
---@return bool
function XDlcCSharpFuncs:CheckNpcNoteFloat(npcId, key)
end

---@desc 检查Npc对应key的bool类型字典值是否存在
---@param npcId int
---@param key int
---@return bool
function XDlcCSharpFuncs:CheckNpcNoteBool(npcId, key)
end

---@desc 检查Npc对应key的float3类型字典值是否存在
---@param npcId int
---@param key int
---@return bool
function XDlcCSharpFuncs:CheckNpcNoteFloat3(npcId, key)
end

---@desc 获取Npc对应key的Int类型字典值
---@param npcId int
---@param key int
---@return int
function XDlcCSharpFuncs:GetNpcNoteInt(npcId, key)
end

---@desc 获取Npc对应key的float类型字典值
---@param npcId int
---@param key int
---@return float
function XDlcCSharpFuncs:GetNpcNoteFloat(npcId, key)
end

---@desc 获取Npc对应key的float3类型字典值
---@param npcId int
---@param key int
---@return Vector3
function XDlcCSharpFuncs:GetNpcNoteFloat3(npcId, key)
end

---@desc 修改Npc对应key的Int类型字典值
---@param npcId int
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetNpcNoteInt(npcId, key, value)
end

---@desc 修改Npc对应key的float类型字典值
---@param npcId int
---@param key int
---@param value float
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat(npcId, key, value)
end

---@desc 修改Npc对应key的float2类型字典值
---@param npcId int
---@param key int
---@param v1 float
---@param v2 float
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat2(npcId, key, v1, v2)
end

---@desc 修改Npc对应key的float3类型字典值
---@param npcId int
---@param key int
---@param v1 float
---@param v2 float
---@param v3 float
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat3(npcId, key, v1, v2, v3)
end

---@param npcId int
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetNpcNoteIntByServer(npcId, key, value)
end

---@param npcId int
---@param key int
---@param value float
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloatByServer(npcId, key, value)
end

---@param npcId int
---@param key int
---@param value Vector2
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat2ByServer(npcId, key, value)
end

---@param npcId int
---@param key int
---@param value Vector3
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat3ByServer(npcId, key, value)
end

---@desc 注册黑板同步值
---@param domain int
---@param id int
---@param key int
---@return void
function XDlcCSharpFuncs:RegisterBBSync(domain, id, key)
end

---@desc 取消黑板同步值
---@param domain int
---@param id int
---@param key int
---@return void
function XDlcCSharpFuncs:UnregisterBBSync(domain, id, key)
end

---@desc 设置黑板值Bool
---@param domain int
---@param id int
---@param key int
---@param value bool
---@return void
function XDlcCSharpFuncs:SetBBBoolean(domain, id, key, value)
end

---@desc 获取黑板值Bool
---@param domain int
---@param id int
---@param key int
---@return bool
---@return bool result
function XDlcCSharpFuncs:TryGetBBBoolean(domain, id, key)
end

---@desc 设置黑板值Int
---@param domain int
---@param id int
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetBBInt(domain, id, key, value)
end

---@desc 获取黑板值Int
---@param domain int
---@param id int
---@param key int
---@return bool
---@return int result
function XDlcCSharpFuncs:TryGetBBInt(domain, id, key)
end

---@desc 设置黑板值Float
---@param domain int
---@param id int
---@param key int
---@param value float
---@return void
function XDlcCSharpFuncs:SetBBFloat(domain, id, key, value)
end

---@desc 获取黑板值Float
---@param domain int
---@param id int
---@param key int
---@return bool
---@return float result
function XDlcCSharpFuncs:TryGetBBFloat(domain, id, key)
end

---@desc 设置黑板值Vector2
---@param domain int
---@param id int
---@param key int
---@param value Vector2
---@return void
function XDlcCSharpFuncs:SetBBVector2(domain, id, key, value)
end

---@desc 获取黑板值Vector2
---@param domain int
---@param id int
---@param key int
---@return bool
---@return Vector2 result
function XDlcCSharpFuncs:TryGetBBVector2(domain, id, key)
end

---@desc 设置黑板值Vector3
---@param domain int
---@param id int
---@param key int
---@param value Vector3
---@return void
function XDlcCSharpFuncs:SetBBVector3(domain, id, key, value)
end

---@desc 获取黑板值Vector3
---@param domain int
---@param id int
---@param key int
---@return bool
---@return Vector3 result
function XDlcCSharpFuncs:TryGetBBVector3(domain, id, key)
end

---@desc 创建子子弹
---@desc 仅权威端（子弹 IsLocalControl）可调用，创建出的子弹靠 Actor 复制机制自动同步到其他端；非权威端调用直接返回 false。
---@param parentMissileUUID int 父子弹的 UUID
---@return bool # 是否成功执行（父子弹不存在或非权威端时返回 false）
---@return IReadOnlyList<int> createdUUIDs # (返回值)本次创建出的子子弹 UUID 列表（失败时为空列表）
function XDlcCSharpFuncs:DoCreateChildMissile(parentMissileUUID)
end

---@desc 通过子弹 UUID 查找其配置 Id
---@param uuid int UUID
---@return bool
---@return int templateId # 返回出的配置 Id
function XDlcCSharpFuncs:MissileUUIDToTemplateId(uuid)
end

---@desc 使一Npc向另一Npc发射子弹
---@param launcherNpcUUID int 发射Npc的uuid
---@param targetNpcUUID int 目标Npc的uuid
---@param launchId int 子弹发射参数id，与子弹帧事件id相同
---@param missileId int 子弹配置id
---@param level int 默认值:1 子弹等级，默认1级；用于子弹命中目标时执行的Magic。
---@return bool # 发射是否成功
---@return int missileUUID # (第二返回值)子弹ActorUUID
function XDlcCSharpFuncs:LaunchMissile(launcherNpcUUID, targetNpcUUID, launchId, missileId, level)
end

---@desc 使Npc向SceneObject发射子弹
---@param launcherNpcUUID int 发射Npc的UUID
---@param targetSceneObjectUUID int 目标SceneObject的UUID
---@param launchId int 子弹发射参数Id，与子弹帧事件Id相同
---@param missileId int 子弹配置Id
---@param level int 子弹等级，作为子弹击中目标时执行的Magic等级，一般默认为1
---@return bool # 发射是否成功
---@return int missileUUID # 第二返回值，子弹Actor UUID
function XDlcCSharpFuncs:LaunchMissileToSceneObject(launcherNpcUUID, targetSceneObjectUUID, launchId, missileId, level)
end

---@desc 将 Npc 指定目标型 IK 组绑定到当前指挥官射击相机正前方的运行时目标。
---@param npcUUID int 承载 IK 的 Npc UUID
---@param ikKey string 区分大小写的 IK 组键
---@param weight float 组内每个 IK 使用的权重，零权重表示完整取消
---@param syncWeaponMounts bool 默认值:true 是否让当前武器挂点跟随 IK，并在 IK 后追加一次同步，默认关闭
---@return void
function XDlcCSharpFuncs:SetNpcIKToCommanderShootingCameraTarget(npcUUID, ikKey, weight, syncWeaponMounts)
end

---@desc 使一Npc向指定搜索或锁定目标发射子弹
---@param launcherNpcUUID int 发射Npc的uuid
---@param searchTargetId long 搜索或锁定目标的UID
---@param launchId int 子弹发射参数id，与子弹帧事件id相同
---@param missileId int 子弹配置id
---@param level int 默认值:1 子弹等级，默认1级；用于子弹命中目标时执行的Magic。
---@return bool # 发射是否成功
---@return int missileUUID # (第二返回值)子弹ActorUUID
function XDlcCSharpFuncs:LaunchMissileToSearchTarget(launcherNpcUUID, searchTargetId, launchId, missileId, level)
end

---@desc 从指定坐标向另一指定坐标发射线性子弹
---@param launcherNpcUUID int 发射Npc的uuid
---@param launchId int 子弹发射参数id，与子弹帧事件id相同
---@param missileId int 子弹配置id
---@param launchPos Vector3 发射坐标
---@param targetPos Vector3 目标坐标
---@param level int 子弹等级，作为子弹击中目标时执行的magic的等级，一般默认为1
---@return bool # 发射是否成功
---@return int missileUUID # (第二返回值)子弹ActorUUID
function XDlcCSharpFuncs:LaunchMissileFromPosToPos(launcherNpcUUID, launchId, missileId, launchPos, targetPos, level)
end

---@desc 从指定Npc向另一指定坐标发射线性子弹
---@param launcherNpcUUID int 发射Npc的uuid
---@param targetPos Vector3 目标坐标
---@param launchId int 子弹发射参数id，与子弹帧事件id相同
---@param missileId int 子弹配置id
---@param level int 子弹等级，作为子弹击中目标时执行的magic的等级，一般默认为1
---@return bool # 发射是否成功
---@return int missileUUID # (第二返回值)子弹ActorUUID
function XDlcCSharpFuncs:LaunchMissileFromNpcToPos(launcherNpcUUID, targetPos, launchId, missileId, level)
end

---@desc 移除所有指定发射者的子弹
---@param launcherId int 发射Npc的uuid
---@return bool # 移除是否执行成功
function XDlcCSharpFuncs:DestroyAllMissileDependOnLauncher(launcherId)
end

---@desc 移除指定UUID的子弹
---@param missileUUID int 发射Npc的uuid
---@return bool # 移除是否执行成功
function XDlcCSharpFuncs:DestroyMissileByUUID(missileUUID)
end

---@desc 根据子弹UUID获取子弹当前位置
---@param missileUUID int 子弹UUID
---@return bool # 是否获取成功
---@return Vector3 pos # 子弹位置
function XDlcCSharpFuncs:TryGetMissilePositionByUUID(missileUUID)
end

---@desc 根据子弹配置移除当前Npc子弹
---@param templateId int 子弹配置ID
---@return bool
function XDlcCSharpFuncs:RemoveCurrentNpcMissileByTemplateId(templateId)
end

---@desc 设置子弹碰撞Npc上下文
---@param contextId int 上下文ID
---@param colliderResult EMissileCollideNpcResult 碰撞结果
---@param type int 闪避或格挡类型
---@return void
function XDlcCSharpFuncs:SetMissileCollideNpcContext(contextId, colliderResult, type)
end

---@desc 获取子弹配置标签
---@param missileTemplateId int 子弹配置Id
---@return IReadOnlyList<int> # 子弹配置标签
function XDlcCSharpFuncs:GetMissileTemplateTags(missileTemplateId)
end

---@desc 获取子弹skillActionId
---@param missileUUID int
---@return bool
---@return int actionId
---@return int castId
function XDlcCSharpFuncs:GetMissileActionId(missileUUID)
end

---@desc 设置子弹位置
---@param missileUUID int 子弹UUID
---@param position Vector3 子弹位置
---@return void
function XDlcCSharpFuncs:SetMissilePosition(missileUUID, position)
end

---@desc 为本地玩家激活斩切镜头，并自动选择目标当前最优弱点。
---@param cameraConfigId int 独立斩切镜头模板 Id
---@param targetNpcUUID int 斩切目标 Npc UUID
---@param shoulderOffsetX float 带符号水平肩位，负值为左肩，正值为右肩
---@param initialYawOffset float 相对角色朝向的初始水平角
---@param initialPitch float 初始俯仰角
---@return bool # 客户端是否成功建立斩切镜头；服务端固定返回 false
function XDlcCSharpFuncs:ActivateSeverAttackCamera(cameraConfigId, targetNpcUUID, shoulderOffsetX, initialYawOffset, initialPitch)
end

---@desc 取消本地玩家当前的斩切镜头。
---@return void
function XDlcCSharpFuncs:DeactivateSeverAttackCamera()
end

---@desc 为本地玩家激活指挥官第三人称越肩射击瞄准相机。
---@param cameraConfigId int ThirdPersonAim 相机配置 Id
---@param aimIKTargetDistance float 实际输出相机前方的 AimIK 目标距离
---@param npcUUID int 默认值:0 激活前立即转向当前相机朝向的 Npc UUID，必须为本地玩家；0 表示不转身
---@return bool # 客户端是否成功建立射击相机会话；服务端固定返回 false
function XDlcCSharpFuncs:ActivateCommanderShootingCamera(cameraConfigId, aimIKTargetDistance, npcUUID)
end

---@desc 取消本地玩家当前的指挥官射击相机。
---@return void
function XDlcCSharpFuncs:DeactivateCommanderShootingCamera()
end

---@desc 激活虚拟相机
---@desc （激活指定玩家npc对应端的虚拟相机
---@desc （priority为优先级，一般取100，上限9999
---@desc 激活一个固定的虚拟相机的方式，referenceId填0、followId填0、lookAtId填0
---@param playerNpcId int
---@param vCam string
---@param blendIn float
---@param blendOut float
---@param referenceId int
---@param x float
---@param y float
---@param z float
---@param eulerX float
---@param eulerY float
---@param eulerZ float
---@param followId int
---@param lookAtId int
---@param priority int
---@param allClients bool
---@return void
function XDlcCSharpFuncs:ActivateVCam(playerNpcId, vCam, blendIn, blendOut, referenceId, x, y, z, eulerX, eulerY, eulerZ, followId, lookAtId, priority, allClients)
end

---@desc 关闭虚拟相机 （关闭指定玩家npc对应端的虚拟相机
---@param playerNpcId int
---@param vCam string
---@param allClients bool
---@return void
function XDlcCSharpFuncs:DeactivateVCam(playerNpcId, vCam, allClients)
end

---@desc 获取相机当前朝向
---@return Vector3
function XDlcCSharpFuncs:GetCameraForwardDir()
end

---@desc 获取目标点和相机坐标连线到相机朝向的夹角
---@param position Vector3
---@param ignoreY bool
---@return float
function XDlcCSharpFuncs:GetCameraAngleFromPos(position, ignoreY)
end

---@desc 添加自定义相机旋转
---@param id int
---@param x float
---@param y float
---@param z float
---@param blendIn float
---@param blendOut float
---@param relative bool
---@param bind bool
---@return void
function XDlcCSharpFuncs:AddCustomCameraRotation(id, x, y, z, blendIn, blendOut, relative, bind)
end

---@desc 移除自定义相机旋转
---@param id int
---@return void
function XDlcCSharpFuncs:RemoveCustomCameraRotation(id)
end

---@desc 开关低饱和度屏幕效果（黑白滤镜
---@param target XNpc
---@param enabled bool
---@param allClients bool
---@return void
function XDlcCSharpFuncs:SetLowSaturation(target, enabled, allClients)
end

---@desc 让程序补注释！
---@param ignoreHeightLerpOnAir bool
---@return void
function XDlcCSharpFuncs:SetCameraIgnoreHeightLerpOnAir(ignoreHeightLerpOnAir)
end

---@desc 播放本端指定实例 id 的相机呼吸效果，直到主动停止或离开关卡。
---@param swayHandleId int 实例 id，大于0；传入已有的实例 id 时再次播放会替换原效果
---@param viewSwayId int CameraViewSway表的配置Id
---@param blendInTime float 淡入时间，秒，不小于0
---@param suppressAutoSway bool 是否屏蔽第一人称自动晃动
---@return bool # 是否成功启动；非客户端返回false
function XDlcCSharpFuncs:PlayCameraViewSway(swayHandleId, viewSwayId, blendInTime, suppressAutoSway)
end

---@desc 停止本端指定实例的相机呼吸效果
---@param swayHandleId int 启动时使用的播放实例 id
---@param blendOutTime float 淡出时间，秒；0表示立即停止
---@return bool # 停止请求是否成功；非客户端返回false
function XDlcCSharpFuncs:StopCameraViewSway(swayHandleId, blendOutTime)
end

---@desc 重置相机位置
---@param resetAngleX bool 是否重置相机X轴
---@param rotYEulerOffset float 重置Y轴后的偏移
---@param isEndRotationOverride bool 是否强制重置（忽略玩家正在操作相机）
---@param cameraViewType ELevelActionCameraViewType 默认值:ELevelActionCameraViewType.All
---@return void
function XDlcCSharpFuncs:ResetCamera(resetAngleX, rotYEulerOffset, isEndRotationOverride, cameraViewType)
end

---@desc 获取相机位置信息（相对于npc1和npc2构成的坐标系）
---@param npc1UUID int Npc1的UUID
---@param npc2UUID int Npc2的UUID
---@return Vector2 # 相对于新坐标系的位置
---@return float angleOffset # 第二返回值（角度偏移）
function XDlcCSharpFuncs:GetCameraPosInfo(npc1UUID, npc2UUID)
end

---@desc 获取相机位置信息（相对于npc1和索敌目标构成的坐标系）
---@param npc1UUID int Npc1的UUID
---@param unifiedTargetUUid long
---@return Vector2 # 相对于新坐标系的位置
---@return float angleOffset # 第二返回值（角度偏移）
function XDlcCSharpFuncs:GetCameraPosInfoBySearchTarget(npc1UUID, unifiedTargetUUid)
end

---@desc 检测基于相机计算出的射线是否命中碰撞体（地形 & 场景物体 & Npc & 关卡障碍），仅客户端使用
---@param length float 射线长度
---@return bool # 是否命中碰撞体
---@return Vector3 hitPos # (第二个返回值)命中的障碍位置
function XDlcCSharpFuncs:CheckCameraRayCastCollider(length)
end

---@desc 设置相机操作是否可用（仅客户端）
---@param enable bool 是否可用
---@return void
function XDlcCSharpFuncs:SetCameraOpEnable(enable)
end

---@desc 再聚焦相机最大最小角度限制下，再挖空一个区间 填0则为关闭 按要求填写，否则失无效 https://kurogame.feishu.cn/wiki/LBlowROsciO3nrkiuRXcJT3bnWe
---@param limitFocusMinAngle float 最小角度 必须大于锁定状态下摄像机与参考方向的最小角度
---@param limitFocusMaxAngle float 最大角度 必须小于锁定状态下摄像机与参考方向的最大角度
---@return void
function XDlcCSharpFuncs:SetInternalLimitFocusAngle(limitFocusMinAngle, limitFocusMaxAngle)
end

---@desc 设置锁定相机目标
---@param sourceUUID int 当前NpcUUID
---@param targetUUID int 目标NpcUUID
---@return void
function XDlcCSharpFuncs:SetCameraFocusTarget(sourceUUID, targetUUID)
end

---@desc 判断鼠标拖拽镜头的操作模式是否为自由模式. 如果当前操作设备并非键鼠则返回false
---@return bool
function XDlcCSharpFuncs:IsCameraControlInFreeDragMode()
end

---@desc 判断镜头当前是否处于锁定镜头模式
---@return bool
function XDlcCSharpFuncs:IsCameraInFocusMode()
end

---@desc 获取当前世界ID
---@return int
function XDlcCSharpFuncs:GetWorldId()
end

---@desc 获取当前关卡ID
---@return int
function XDlcCSharpFuncs:GetCurrentLevelId()
end

---@desc 切换Level
---@param nextLevelId int 下一个进入的LevelId
---@param position Vector3 目标坐标
---@param inheritList List<int> 默认值:null 需要继承的能量枚举(ENpcEnergy)int列表，nil或空表示不继承
---@return void
function XDlcCSharpFuncs:SwitchLevel(nextLevelId, position, inheritList)
end

---@desc 切换Level
---@param nextLevelId int 下一个进入的LevelId
---@param position Vector3 目标坐标
---@param rotation Vector3 目标旋转度
---@param inheritList List<int> 默认值:null 需要继承的能量枚举(ENpcEnergy)int列表，nil或空表示不继承
---@return void
function XDlcCSharpFuncs:SwitchLevelWitchRot(nextLevelId, position, rotation, inheritList)
end

---@desc 将当前关卡的所有玩家切换至目标关卡；Relink 联机客户端请求服务器执行，单机在本地切换。
---@param nextLevelId int 下一个进入的LevelId
---@param position Vector3 首个玩家的目标坐标，后续玩家依次增加2米Y轴偏移
---@param inheritList List<int> 默认值:null 需要继承的能量枚举(ENpcEnergy)int列表，nil或空表示不继承
---@param inheritLevelBlackboard bool 默认值:false 是否把当前Level黑板继承到目标Level，默认不继承
---@return void
function XDlcCSharpFuncs:SwitchLevelForAllPlayers(nextLevelId, position, inheritList, inheritLevelBlackboard)
end

---@desc 进入副本Level，要和RequestLeaveInstanceLevel()成对使用
---@param nextLevelId int 要进入的副本LevelId
---@param position Vector3 目标坐标
---@param rotation Vector3 目标旋转度
---@return void
function XDlcCSharpFuncs:RequestEnterInstLevel(nextLevelId, position, rotation)
end

---@desc 退出副本Level，要和RequestEnterInstLevel()成对使用
---@param resetSaveDataExit bool 是否保存数据退出
---@return void
function XDlcCSharpFuncs:RequestLeaveInstanceLevel(resetSaveDataExit)
end

---@desc 设置关卡存储值Int
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetLevelMemoryInt(key, value)
end

---@desc 设置关卡存储值Float
---@param key int
---@param value float
---@return void
function XDlcCSharpFuncs:SetLevelMemoryFloat(key, value)
end

---@desc 移除关卡存储值Int
---@param key int
---@return void
function XDlcCSharpFuncs:RemoveLevelMemoryInt(key)
end

---@desc 移除关卡存储值Float
---@param key int
---@return void
function XDlcCSharpFuncs:RemoveLevelMemoryFloat(key)
end

---@desc 获取关卡存储值Int
---@param key int
---@return int
function XDlcCSharpFuncs:GetLevelMemoryInt(key)
end

---@desc 获取关卡存储值Float
---@param key int
---@return float
function XDlcCSharpFuncs:GetLevelMemoryFloat(key)
end

---@desc 检查关卡Int存储值是否存在
---@param key int
---@return bool
function XDlcCSharpFuncs:CheckLevelMemoryInt(key)
end

---@desc 检查关卡Float存储值是否存在
---@param key int
---@return bool
function XDlcCSharpFuncs:CheckLevelMemoryFloat(key)
end

---@desc 获取关卡点位
---@param id int
---@return Vector3
function XDlcCSharpFuncs:GetSpot(id)
end

---@desc 通过点位名称获取关卡点位
---@param name string
---@return Vector3
function XDlcCSharpFuncs:GetSpotByName(name)
end

---@desc 创建一个挂载到指定Actor的触发器（Npc或SceneObject）
---@param uuid int
---@param touchType int 触发器接触类型，参考ESceneObjectTouchType
---@param shapeType int 触发器的形状，参考ETriggerShapeType
---@param triggerName string 触发器的内部名称
---@param localPosition Vector3 trigger在Actor局部坐标系下的坐标
---@param eulerAngles Vector3 trigger的朝向（欧拉角，单位：度）
---@param size Vector3 尺寸/大小，仅当类型为Box时有效
---@param radius float 半径，仅当类型为Sphere或Capsule时有效
---@param height float 高度，仅当类型为Capsule时有效
---@param direction int 胶囊体延展轴向，仅当类型为Capsule时有效
---@param vertexList List<Vector3> 默认值:null 【可选参数】网格顶点列表，用于网格类型，包括 EnclosureBox
---@return int # 返回TriggerId（成功时大于0，失败为0）
function XDlcCSharpFuncs:CreateActorTrigger(uuid, touchType, shapeType, triggerName, localPosition, eulerAngles, size, radius, height, direction, vertexList)
end

---@desc 启动关卡玩法计时器
---@param time float 需计时间（单位：秒）
---@param isCountDown bool 默认值:false 是否为倒计时
---@param imminentEndTimeS float 默认值:10f 倒计时完毕前提醒的时间
---@return bool
function XDlcCSharpFuncs:StartLevelPlayTimer(time, isCountDown, imminentEndTimeS)
end

---@desc 获取关卡玩法计时器当前时间（单位：秒）
---@return float
function XDlcCSharpFuncs:GetLevelPlayTimerCurTime()
end

---@desc 给关卡玩法计时器增加时间（单位：秒），负数为扣时
---@param deltaS float 增加的秒数
---@return bool
function XDlcCSharpFuncs:AddLevelPlayTimerTime(deltaS)
end

---@desc 暂停关卡玩法计时器
---@return bool
function XDlcCSharpFuncs:PauseLevelPlayTimer()
end

---@desc 恢复关卡玩法计时器
---@return bool
function XDlcCSharpFuncs:ResumeLevelPlayTimer()
end

---@desc 终止关卡玩法计时器
---@return bool
function XDlcCSharpFuncs:StopLevelPlayTimer()
end

---@desc 设置战斗演出时间缩放（永久乘区，结束演出把scale设回1即可）。
---@desc 服务器（关卡主控端）直接应用并广播，联机客户端自动请求服务器执行
---@param scale float 目标缩放系数
---@param easeIn float 淡入时长（从1过渡到目标值），0为立即生效
---@param easeOut float 淡出时长（从目标值过渡回1）
---@param affectLevel bool 是否同时影响关卡自身逻辑（false时只影响关卡内Npc）
---@param whiteListNpcs List<int> 默认值:null 加入忽略缩放白名单的NpcUUID列表（不受战斗演出缩放影响），nil或空表示不加
---@return void
function XDlcCSharpFuncs:SetFightPerformTimeScale(scale, easeIn, easeOut, affectLevel, whiteListNpcs)
end

---@desc 修改战斗演出时间缩放的影响范围
---@param opType int 操作类型：0=将Npc加入忽略缩放白名单 1=将Npc移出白名单 2=排除战斗演出对关卡自身的影响 3=令战斗演出缩放影响关卡自身
---@param npcUUID int 默认值:0 目标NpcUUID（仅opType为0/1时有效）
---@return void
function XDlcCSharpFuncs:SetFightPerformTimeScaleInfluence(opType, npcUUID)
end

---@desc 设置全局 AISAC 参数，沿用旧业务接口名称。
---@param controlName string
---@param value float
---@return void
function XDlcCSharpFuncs:SetBgmAisacControl(controlName, value)
end

---@desc 创建关卡特效
---@param effectRefId int
---@param effectName string
---@param posX float
---@param posY float
---@param posZ float
---@param rotX float
---@param rotY float
---@param rotZ float
---@param offsetX float
---@param offsetY float
---@param offsetZ float
---@return void
function XDlcCSharpFuncs:CreateLevelEffect(effectRefId, effectName, posX, posY, posZ, rotX, rotY, rotZ, offsetX, offsetY, offsetZ)
end

---@desc 移除关卡特效
---@param effectRefId int
---@return void
function XDlcCSharpFuncs:RemoveLevelEffect(effectRefId)
end

---@desc 检查关卡特效是否存在
---@param effectRefId int
---@return bool
function XDlcCSharpFuncs:CheckLevelEffectExist(effectRefId)
end

---@desc 播放相机Timeline
---@param name string
---@param targetId int
---@param blendIn float
---@param blendOut float
---@param locationType int 0-世界坐标系起始为目标坐标，1-目标局部坐标系
---@param skippable bool 默认值:false 是否可跳过：true则打开跳过按钮UI并启用跳过会话，跳过后发EWorldEvent.CameraTimelineFinished事件
---@return void
function XDlcCSharpFuncs:PlayCameraTimeline(name, targetId, blendIn, blendOut, locationType, skippable)
end

---@desc 停止相机Timeline
---@param name string
---@param targetId int
---@return void
function XDlcCSharpFuncs:StopCameraTimeline(name, targetId)
end

---@desc 设置当前Boss 会同步关卡的当前Boss到所有端（会修改当前显示的Boss血条）
---@param uuid int 当前Boss的UUID
---@return void
function XDlcCSharpFuncs:SetCurrentBoss(uuid)
end

---@desc 开关 Boss 血条机制点面板，一次调用自动同步队伍各端；每次打开均恢复为全实心。
---@param npcUUID int 机制点所属 Boss 的 UUID。
---@param visible bool 是否打开面板；关闭时清除本轮机制点。
---@param count int 打开时显示的点数，负数按零处理，关闭时忽略。
---@return void
function XDlcCSharpFuncs:SetBossMechanismPoints(npcUUID, visible, count)
end

---@desc 从最右侧实心机制点开始播放置空动画，一次调用由 Boss 主控扣减并自动同步队伍各端。
---@param npcUUID int 机制点所属 Boss 的 UUID。
---@param count int 置空数量；超过剩余实心点时全部置空，小于等于零或面板关闭时不处理。
---@return void
function XDlcCSharpFuncs:EmptyBossMechanismPoints(npcUUID, count)
end

---@desc 设置当前关卡是否能够根据命中的Boss切换BossUI
---@param can bool
---@return void
function XDlcCSharpFuncs:ChangeCanSetBossUIByHitTarget(can)
end

---@desc 播放场景动画（场景美术事先在场景里编辑好的动画
---@param id int
---@return void
function XDlcCSharpFuncs:PlaySceneAnimation(id)
end

---@desc 开关场景Timeline
---@param id int timeline序号，从1开始
---@param state bool true播放，false停止
---@return void
function XDlcCSharpFuncs:SwitchSceneTimeline(id, state)
end

---@desc 切换场景子预制体（当关卡场景的预制体是多个场景预制体合成而来时）。
---@desc 举例：boss转二阶段时，播了个CG把原本的场景周围一圈东西破坏掉了，
---@desc 那这前后就会做成两个场景预制体，然后合并为一个场景预制体，通过该方法在需要的时候切换。
---@desc 这种是受限于不好做动态破坏等效果，另一种是受限于主线的渲染模式、光照烘焙等，
---@desc 无法将两个相邻的场景做成无缝衔接的一个场景。
---@desc 策划使用时，要注意，如果前后两个场景重叠，而玩家所在位置的地形高度又不一样，则需要传送一下并且重置状态。
---@param index int 要切换到的场景子预制体索引
---@return bool
function XDlcCSharpFuncs:SwitchSceneSubPrefab(index)
end

---@desc 禁止反复开关（会发送同步消息
---@desc 开关动态障碍
---@param obstacleId int 障碍ID（必须是动态障碍的ID）
---@param active bool true开，false关
---@return void
function XDlcCSharpFuncs:SetObstacleActive(obstacleId, active)
end

---@desc 禁止反复开关（会发送同步消息
---@desc 开关动态障碍组
---@param obstacleGroupId int 障碍组ID（必须是动态障碍的ID）
---@param active bool true开，false关
---@return void
function XDlcCSharpFuncs:SetObstacleGroupActive(obstacleGroupId, active)
end

---@desc 禁止频繁调用（会发送同步消息
---@desc 设置Npc忽略障碍
---@param npcId int Npc对象的UUID
---@param obstacleId int 障碍ID（静态/动态障碍都可以）
---@param ignore bool true忽略，false取消忽略
---@return void
function XDlcCSharpFuncs:SetNpcIgnoreObstacle(npcId, obstacleId, ignore)
end

---@desc 该功能已弃用，不要再调用
---@param npcId int
---@param groupName string
---@param colliderIndex int
---@param ignore bool
---@return void
function XDlcCSharpFuncs:SetSceneColliderIgnoreCollision(npcId, groupName, colliderIndex, ignore)
end

---@desc 设置两个Actor间互相忽略碰撞
---@param actorUUIDA int 对象A的UUID
---@param actorUUIDB int 对象B的UUID
---@param ignore bool true忽略，false取消忽略
---@return void
function XDlcCSharpFuncs:SetActorIgnoreCollision(actorUUIDA, actorUUIDB, ignore)
end

---@desc 检查技能时间
---@param npcId int Npc对象的UUID
---@param type int 技能时间类型：Jump = 1, Move = 2, Skill = 3, UseAnimationY = 4
---@return bool
function XDlcCSharpFuncs:CheckActionTiming(npcId, type)
end

---@desc 使Npc释放指定技能
---@param npcId int
---@param skillActionId int
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastAction(npcId, skillActionId)
end

---@desc 使Npc释放指定技能(部分技能)
---@param npcId int
---@param skillActionId int
---@param startTime float 开始时间
---@param endTime float 结束时间
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastActionEx(npcId, skillActionId, startTime, endTime)
end

---@desc 使Npc释放指定技能Action(不检查)
---@param npcId int
---@param skillActionId int
---@param startTime float 开始时间
---@param endTime float 结束时间
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastSkillActionNotCheck(npcId, skillActionId, startTime, endTime)
end

---@desc 向指定坐标放技能
---@param npcId int
---@param skillActionId int
---@param position Vector3 位置
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastActionToPosition(npcId, skillActionId, position)
end

---@desc 向指定坐标放技能(部分技能)
---@param npcId int
---@param skillActionId int
---@param position Vector3 位置
---@param startTime float 开始时间
---@param endTime float 结束时间
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastActionToPositionEx(npcId, skillActionId, position, startTime, endTime)
end

---@desc 向指定坐标放技能(不检查)
---@param npcId int
---@param skillActionId int
---@param position Vector3 位置
---@param startTime float 开始时间
---@param endTime float 结束时间
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastSkillActionToPositionNotCheck(npcId, skillActionId, position, startTime, endTime)
end

---@desc 向指定Npc放技能
---@param npcId int 要释放技能的Npc对象的UUID
---@param skillActionId int 技能Id
---@param targetNpcId int 目标Npc对象的UUID
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastActionToTarget(npcId, skillActionId, targetNpcId)
end

---@desc 向指定Npc放技能(部分技能)
---@param npcId int 要释放技能的Npc对象的UUID
---@param skillActionId int 技能Id
---@param targetNpcId int 目标Npc对象的UUID
---@param startTime float 开始时间
---@param endTime float 结束时间
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastActionToTargetEx(npcId, skillActionId, targetNpcId, startTime, endTime)
end

---@desc 向指定Npc放技能(不检查)
---@param npcId int 要释放技能的Npc对象的UUID
---@param skillActionId int 技能Id
---@param targetNpcId int 目标Npc对象的UUID
---@param startTime float 默认值:0f 开始时间，单位秒；默认0，从动作开头开始。
---@param endTime float 默认值:0f 结束时间，单位秒；默认0，使用动作原有结束时间。
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastSkillActionToNpcNotCheck(npcId, skillActionId, targetNpcId, startTime, endTime)
end

---@desc 向指定搜索or锁定目标放技能
---@param npcId int 要释放技能的Npc对象的UUID
---@param skillActionId int 技能Id
---@param targetUID long 搜索or锁定目标的UID
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastActionToSearchTarget(npcId, skillActionId, targetUID)
end

---@desc 向指定搜索or锁定目标放技能(不检查条件)
---@param npcId int 要释放技能的Npc对象的UUID
---@param skillActionId int 技能Id
---@param searchTargetId long 搜索or锁定目标的UID
---@param startTime float 开始时间
---@param endTime float 结束时间
---@return bool # 返回是否释放成功
function XDlcCSharpFuncs:CastSkillActionToSearchTargetNotCheck(npcId, skillActionId, searchTargetId, startTime, endTime)
end

---@desc 打断Npc当前技能
---@param npcId int
---@param force bool 默认值:false
---@return void
function XDlcCSharpFuncs:AbortAction(npcId, force)
end

---@desc 检查Npc当前技能是否为指定技能
---@param npcId int
---@param skillActionId int
---@return bool
function XDlcCSharpFuncs:CheckNpcCurrentAction(npcId, skillActionId)
end

---@desc 技能期间播放插入动画 （指挥官射击）
---@param npcUUID int
---@param skillActionId int 必须匹配的当前技能动作Id
---@param animationName string 指定动画层中的动画名
---@param layer int 动画层索引，允许覆盖主层
---@param weight float 默认值:1f 动画层权重，范围为0到1
---@param normalizedTime float 默认值:0f 动画开始进度，范围为0到1
---@param duration float 默认值:0f 播放时长，单位为Npc缩放时间的秒；小于等于0表示持续到动作结束，同层重新播放会替换旧时限
---@return bool
function XDlcCSharpFuncs:PlayNpcSkillActionAnimation(npcUUID, skillActionId, animationName, layer, weight, normalizedTime, duration)
end

---@desc 获取当前技能的配置ID以及类型
---@param npcId int
---@return bool
---@return int skillActionId
---@return int skillType
function XDlcCSharpFuncs:TryGetCurrentAction(npcId)
end

---@desc 获取当前技能的运行时间
---@param npcId int
---@return bool
---@return float elapsedTime
function XDlcCSharpFuncs:TryGetNpcCurrentActionElapsedTime(npcId)
end

---@desc 检查指定Action是否已经不能继续留场
---@desc 用于在退场时判断角色是否可以留场:true表示应退场;false表示指定Action仍在执行且仍在留场时间内,可继续留场
---@desc 判定条件:Npc处于留场状态(IsStay) 且 指定Action仍为当前Action 且 动作表配置了MaxStayTime>0 且 ElapsedTime小于MaxStayTime时返回false,其余返回true
---@param npcId int Npc的UUID
---@param actionId int 换出时记录的ActionId
---@return bool # 是否应退场
function XDlcCSharpFuncs:IsActionStayTimeOut(npcId, actionId)
end

---@desc 获取技能类型
---@param skillId int
---@return int
function XDlcCSharpFuncs:GetActionType(skillId)
end

---@desc 获取Npc动作的动作类型(技能Id传0时，使用上一个动作Id作为动作Id)
---@param uuid int Npc的UUID
---@param actionId int 动作Id
---@return int
function XDlcCSharpFuncs:GetNpcActionType(uuid, actionId)
end

---@desc 设置动作优先级(动作Id传0时，使用上一个动作Id作为动作Id)
---@param npcUUID int Npc的UUID
---@param actionId int 动作Id
---@param priority int 优先级
---@return void
function XDlcCSharpFuncs:SetActionPriority(npcUUID, actionId, priority)
end

---@desc 获取动作优先级(动作Id传0时，使用上一个动作Id作为动作Id)
---@param npcUUID int Npc的UUID
---@param actionId int 动作Id
---@return bool
---@return int interruptPriority # 打断优先级
---@return int antiInterruptPriority # 抗打断优先级
function XDlcCSharpFuncs:TryGetActionPriority(npcUUID, actionId)
end

---@desc 获取技能特征标签(技能Id传0时，使用上一个技能Id作为技能Id)
---@param npcUUID int Npc的UUID
---@param skillId int 技能Id
---@return LuaTable
function XDlcCSharpFuncs:GetActionFeatureTag(npcUUID, skillId)
end

---@desc 检查技能特征标签(技能Id传0时，使用上一个技能Id作为技能Id)
---@param npcUUID int Npc的UUID
---@param skillId int 技能Id
---@param featureTag int 要检查的标签值
---@return bool
function XDlcCSharpFuncs:CheckActionFeatureTag(npcUUID, skillId, featureTag)
end

---@desc 获取Npc的技能Id列表
---@param npcUUID int NpcUUID
---@return LuaTable # 技能ID列表
function XDlcCSharpFuncs:GetActionIdList(npcUUID)
end

---@desc 尝试使用技能
---@param npcUUID int NPCUUID
---@param key int ENpcOperationKey
---@param type int EOperationType
---@param operateTime float 长按时间
---@return void
function XDlcCSharpFuncs:TryCastAction(npcUUID, key, type, operateTime)
end

---@desc 获取动作配置
---@param actionId int
---@return XTableSkillAction
function XDlcCSharpFuncs:GetSkillActionTemplate(actionId)
end

---@desc 获取技能脚本 SkillID
---@return int
function XDlcCSharpFuncs:GetSelfSkillUUID()
end

---@desc 获取技能的NpcUUID
---@return int
function XDlcCSharpFuncs:GetSelfSkillNpcUUID()
end

---@desc 获取技能配置
---@return XTableSkill
function XDlcCSharpFuncs:GetSkillTemplate()
end

---@desc 让技能的Lua脚本每次接受事件时能拿到Input配置
---@param active bool
---@return void
function XDlcCSharpFuncs:SetUseInputTemplate(active)
end

---@desc 尝试获取当前SkillAction所依赖的SkillId
---@param npcId int
---@return bool
---@return int subscribeSkill
function XDlcCSharpFuncs:TryGetCurrentActionSubscribeSkill(npcId)
end

---@desc 将按键上的技能组替换为指定技能组(指定技能组未挂载时会报错)
---@param npcId int Npc对象的UUID
---@param opKeyId int 要替换技能组的操作键id,参考ENpcOperationKey
---@param skillGroupId int 默认值:0 要替换的目标技能组ID,留空或为0时将换下当前技能组并按照优先级队列进行回退, 小于0时将替换为key的默认技能组
---@return void
function XDlcCSharpFuncs:SetSkillGroup(npcId, opKeyId, skillGroupId)
end

---@desc 获取指定技能组的按压计数器
---@param npcUUID int Npc对象的UUID
---@param skillGroupId int 目标技能组id
---@return int # 技能组获取失败时返回 -1
function XDlcCSharpFuncs:GetSkillGroupLastHitId(npcUUID, skillGroupId)
end

---@desc [触发输入缓存](http://redmine.haru.com/redmine/issues/217546)
---@param npcUUID int Npc对象的UUID
---@return bool # 是否成功触发输出技能
function XDlcCSharpFuncs:PopInputCache(npcUUID)
end

---@desc [在按钮上启动倒计时进度条](http://redmine.haru.com:8081/redmine/issues/223498)
---@param npcUUID int Npc对象的UUID
---@param opKeyId int 目标操作键id,参考ENpcOperationKey
---@param time float 倒计时时长,受npc时停倍率影响
---@return void
function XDlcCSharpFuncs:StartButtonCountDown(npcUUID, opKeyId, time)
end

---@desc [清空按钮上的倒计时进度条](http://redmine.haru.com:8081/redmine/issues/223498)
---@param npcUUID int Npc对象的UUID
---@param opKeyId int 目标操作键id,参考ENpcOperationKey
---@return void
function XDlcCSharpFuncs:ClearButtonCountDown(npcUUID, opKeyId)
end

---@desc [获取操作键上当前激活的技能组id](https://www.tapd.cn/tapd_fe/45286624/story/detail/1145286624001148789)
---@param npcUUID int Npc对象的UUID
---@param keyId ENpcOperationKey 目标操作键id,参考ENpcOperationKey
---@return int
function XDlcCSharpFuncs:GetSkillGroupByOperationKey(npcUUID, keyId)
end

---@desc [检查技能组是否处于启用状态](https://www.tapd.cn/tapd_fe/45286624/story/detail/1145286624001148789)
---@param npcUUID int Npc对象的UUID
---@param sgId int 目标技能组id
---@return bool
function XDlcCSharpFuncs:CheckSkillGroupEnable(npcUUID, sgId)
end

---@desc 获取Buff脚本的配置Id
---@return int
function XDlcCSharpFuncs:GetSelfBuffId()
end

---@desc 获取Buff脚本所属的BUff的UUID
---@return int
function XDlcCSharpFuncs:GetSelfBuffUUID()
end

---@desc 获取Buff脚本所属的BUff的CasterNpcUUID
---@return int
function XDlcCSharpFuncs:GetSelfBuffCasterNpcUUID()
end

---@desc 获取Buff脚本所属的BUff的NpcUUID
---@return int
function XDlcCSharpFuncs:GetSelfBuffNpcUUID()
end

---@desc 获取Buff层数
---@param npcUUID int
---@param buffTempId int
---@return int
function XDlcCSharpFuncs:GetBuffStacks(npcUUID, buffTempId)
end

---@desc 根据Kind获取Buff数量
---@param npcUUID int
---@param kind int
---@return int
function XDlcCSharpFuncs:GetBuffCountByKind(npcUUID, kind)
end

---@desc 检查Buff是否属于传入的类型
---@param buffTempId int Buff的配置Id
---@param kinds List<int> 要检查的类型列表
---@return bool
function XDlcCSharpFuncs:CheckBuffKinds(buffTempId, kinds)
end

---@desc 检查Buff列表是否属于传入类型列表
---@param buffTempIds List<int> Buff的配置Id列表
---@param kinds List<int> 要检查的类型列表
---@return bool
function XDlcCSharpFuncs:CheckBuffListKinds(buffTempIds, kinds)
end

---@desc 修改该脚本挂载的Npc所持有的所有配置为BuffTempId的Buff的持续时间
---@param buffTemplateId int BuffTempId buff配置ID
---@param value float Value 增加值 正数为增加 负数为减少
---@param valueType EBuffModifyType ValueType 值类型 | 默认0 数值 | 1 万分比
---@param valueRef EBuffValueRefType 值参照 | 默认 0 Buff出生时的持续时间 | 1 当前剩余时间 (参数3为万分比时生效)
---@return void
function XDlcCSharpFuncs:ChangeBuffTimeByTemplateId(buffTemplateId, value, valueType, valueRef)
end

---@desc 设置该脚本挂在的Npc所持有的所有配置为BuffTempId的Buff的持续时间
---@param buffTemplateId int BuffTempId buff配置ID
---@param value float 设置值
---@param valueType EBuffModifyType 值类型 | 默认0 数值 | 1 万分比
---@param valueRef EBuffValueRefType 值参照 | 默认 0 Buff出生时的持续时间 | 1 当前剩余时间 (参数3为万分比时生效)
---@return void
function XDlcCSharpFuncs:SetBuffTimeByTemplateId(buffTemplateId, value, valueType, valueRef)
end

---@desc 获取magic的tag列表
---@param magicId int magic配置Id
---@return IReadOnlyList<int>
function XDlcCSharpFuncs:GetMagicTags(magicId)
end

---@desc 获取buff等级
---@return int
function XDlcCSharpFuncs:GetBuffLevel()
end

---@desc 加载场景物件
---@param placeId int 场景物件的PlaceId
---@return bool # true成功，false失败
function XDlcCSharpFuncs:LoadSceneObject(placeId)
end

---@desc 卸载SceneObj
---@param placeId int
---@return void
function XDlcCSharpFuncs:UnloadSceneObject(placeId)
end

---@desc 获取场景物件对象id
---@param placeId int
---@return int
function XDlcCSharpFuncs:GetSceneObjectUUID(placeId)
end

---@desc 获取场景物件坐标
---@param placeId int
---@return Vector3
function XDlcCSharpFuncs:GetSceneObjectPositionByPlaceId(placeId)
end

---@desc 获取场景物件朝向
---@param placeId int
---@return Vector3
function XDlcCSharpFuncs:GetSceneObjectRotationByPlaceId(placeId)
end

---@desc 获取场景物件坐标
---@param uuid int
---@return Vector3
function XDlcCSharpFuncs:GetSceneObjectPosition(uuid)
end

---@desc 获取场景物件朝向
---@param uuid int
---@return Vector3
function XDlcCSharpFuncs:GetSceneObjectRotation(uuid)
end

---@desc 开关场景物件
---@param sceneObjectPlaceId int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetSceneObjectActive(sceneObjectPlaceId, active)
end

---@desc 场景物件是否开启
---@param sceneObjectPlaceId int
---@return bool
function XDlcCSharpFuncs:IsSceneObjectActive(sceneObjectPlaceId)
end

---@desc 开关场景物件阴影（仅在客户端生效）
---@param sceneObjectPlaceId int
---@param enable bool
---@return void
function XDlcCSharpFuncs:SetSceneObjectShadowEnable(sceneObjectPlaceId, enable)
end

---@desc 移动场景物体到MoveComponent的第几个点
---@param sceneObjectPlaceId int
---@param nodeId int
---@param moveSpeed float 默认值:-1 重调移动速度
---@return bool
function XDlcCSharpFuncs:MoveSceneObjectToNode(sceneObjectPlaceId, nodeId, moveSpeed)
end

---@desc 获取场景物体的移动节点
---@param sceneObjectPlaceId int
---@param nodeId int
---@return bool
---@return Vector3 result
function XDlcCSharpFuncs:TryGetSceneObjectMoveNode(sceneObjectPlaceId, nodeId)
end

---@desc 判断场景物体是否移动到第几个点（不建议每帧调用）
---@param sceneObjectPlaceId int
---@param nodeId int
---@return bool
function XDlcCSharpFuncs:CheckSceneObjectInNode(sceneObjectPlaceId, nodeId)
end

---@desc 场景物体的移动
---@param sceneObjectPlaceId int
---@return void
function XDlcCSharpFuncs:StopSceneObjectMove(sceneObjectPlaceId)
end

---@desc 开启SceneObj的自动旋转
---@param sceneObjectPlaceId int
---@param isRotate bool
---@return void
function XDlcCSharpFuncs:SetSceneObjectAutoRotate(sceneObjectPlaceId, isRotate)
end

---@desc 旋转SceneObject，仅在SceneObject不会自动旋转时生效
---@param sceneObjectPlaceId int SceneObject的PlaceId
---@param rotateTime float 旋转时间
---@param rotateAngle float 旋转角度
---@param rotateAxis byte 旋转轴，参考ESceneObjectRotateAxis
---@param isQueue bool 默认值:false 是否加入旋转指令队列（可选，默认值为 false）
---@return void
function XDlcCSharpFuncs:RotateSceneObject(sceneObjectPlaceId, rotateTime, rotateAngle, rotateAxis, isQueue)
end

---@desc 设置SceneObject的特效字文本（仅客户端使用）
---@param sceneObjectPlaceId int SceneObject的PlaceId
---@param isEnabled bool 是否开启特效字组件，若组件已经开启则状态不变
---@param textKey string 要使用的文本配置Key，配置位于Client\BigWorld\Common\Text\BigWorldText
---@return void
function XDlcCSharpFuncs:SetSceneObjectTextMeshText(sceneObjectPlaceId, isEnabled, textKey)
end

---@desc 开关场景物件钩点组件
---@param soPlaceId int
---@param enable bool
---@return void
function XDlcCSharpFuncs:SetHookableSceneObjectEnable(soPlaceId, enable)
end

---@desc 使场景物件执行指定动作
---@param soPlaceId int
---@param actionId int
---@return bool
function XDlcCSharpFuncs:DoSceneObjectAction(soPlaceId, actionId)
end

---@desc 检查场景物件是否在执行指定动作
---@param soPlaceId int
---@param actionId int
---@return bool
function XDlcCSharpFuncs:CheckSceneObjectAction(soPlaceId, actionId)
end

---@desc 请联系程序补充注释
---@param soPlaceId int
---@param scriptId int
---@return void
function XDlcCSharpFuncs:AddSceneObjectScript(soPlaceId, scriptId)
end

---@desc 请联系程序补充注释
---@param soPlaceId int
---@param scriptId int
---@return void
function XDlcCSharpFuncs:RemoveSceneObjectScript(soPlaceId, scriptId)
end

---@desc 动态创建SceneObject
---@param sceneObjId int SceneObjectBaseID
---@param position Vector3 坐标
---@param rotation Vector3 朝向（欧拉角）
---@return int
function XDlcCSharpFuncs:CreateSceneObject(sceneObjId, position, rotation)
end

---@desc 移除SceneObject
---@param sceneObjUUID int
---@return void
function XDlcCSharpFuncs:DestroySceneObject(sceneObjUUID)
end

---@desc 设置SceneObject锁定状态（仅限控制端调用）
---@param soPlaceId int
---@param locked bool
---@return void
function XDlcCSharpFuncs:SetSceneObjectLocked(soPlaceId, locked)
end

---@desc 设置SceneObject模型节点显隐（仅限客户端调用）
---@param soPlaceId int
---@param tag string
---@param active bool
---@return void
function XDlcCSharpFuncs:SetSceneObjectNodesActive(soPlaceId, tag, active)
end

---@param soPlaceId int
---@param anim string
---@param normalizedTimeOffset float 默认值:0f
---@return void
function XDlcCSharpFuncs:PlaySceneObjectAnimation(soPlaceId, anim, normalizedTimeOffset)
end

---@desc 直接播放剧情
---@param dramaName string 剧情名
---@param referencePos Vector3 默认值:default 相对位置（可选，默认为原点）
---@param referenceRot Vector3 默认值:default 相对旋转（可选，默认为原点）
---@param combineKey int 默认值:0 连贯播放组合ID（可选，默认为0）
---@return void
function XDlcCSharpFuncs:PlayDrama(dramaName, referencePos, referenceRot, combineKey)
end

---@desc 播放简易台词
---@desc 枚举文档:https://kurogame.feishu.cn/sheets/JLxYs1gwShWf25tBScrc9xqqngd?sheet=3zVYsP
---@param captionName string 简易台词名字
---@param isSequential bool 默认值:false 是否采用流水线播放模式
---@return void
function XDlcCSharpFuncs:PlayDramaCaption(captionName, isSequential)
end

---@desc 播放插卡字幕
---@param interTitleDialogId int 插卡字幕Id
---@param isSequential bool 默认值:false 是否采用流水线播放模式
---@return void
function XDlcCSharpFuncs:PlayDramaInterTitleDialog(interTitleDialogId, isSequential)
end

---@desc 播放气泡
---@param actorType int ETargetActorType
---@param uuid int
---@param bubbleName string
---@return void
function XDlcCSharpFuncs:PlayDramaBubble(actorType, uuid, bubbleName)
end

---@desc 停止气泡
---@param actorType int ETargetActorType
---@param uuid int
---@return void
function XDlcCSharpFuncs:StopDramaBubble(actorType, uuid)
end

---@desc 设置npc剧情选项显示列表
---@param npcUUID int
---@param decisionNodeId int
---@param optionShowList List<int> 填选项Id的列表
---@return void
function XDlcCSharpFuncs:SetNpcDecisionDialogShowList(npcUUID, decisionNodeId, optionShowList)
end

---@desc 获取某个节点第一次选的选项Id
---@param nodeId int ClipId
---@return int
function XDlcCSharpFuncs:GetDramaDialogFirstDecisionId(nodeId)
end

---@desc 获取某个节点所有选择过的选项Id（有循环跳转的时候，一个分歧会被选择多次）
---@param nodeId int
---@return LuaTable
function XDlcCSharpFuncs:GetDramaDialogDecisionIdList(nodeId)
end

---@desc 是否有正在播放的Drama
---@return bool
function XDlcCSharpFuncs:HasRunningDrama()
end

---@desc 开关锚点UI
---@param soPlaceId int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetSpearPointUiActive(soPlaceId, active)
end

---@desc 设置锚点UI进度
---@param soPlaceId int
---@param progress float
---@return void
function XDlcCSharpFuncs:SetSpearPointUiProgress(soPlaceId, progress)
end

---@desc 显示提示
---@param id int
---@param var int 默认值:0 提示使用的数值参数，默认0。
---@param textId int 默认值:0 DlcTipText.tab中的自定义文本ID；默认0，使用原提示内容。
---@return void
function XDlcCSharpFuncs:ShowTip(id, var, textId)
end

---@desc 关闭提示
---@param id int
---@return void
function XDlcCSharpFuncs:CloseTip(id)
end

---@desc 显示战斗引导
---@param id int 引自Table\Client\StatusSyncFight\FightGuideStepDLC.tab
---@return void
function XDlcCSharpFuncs:ShowGuide(id)
end

---@desc 关闭战斗引导,包括Relink
---@return void
function XDlcCSharpFuncs:HideGuide()
end

---@desc 显示Relink引导
---@param id int
---@param type int
---@return void
function XDlcCSharpFuncs:ShowDlcGuide(id, type)
end

---@desc 手动触发系统引导开启检查
---@return void
function XDlcCSharpFuncs:TryActiveSystemGuide()
end

---@desc 显隐指定UI界面
---@param uiIndex int UI界面索引
---@param active bool 是否显示
---@return void
function XDlcCSharpFuncs:SetUiActive(uiIndex, active)
end

---@desc 显隐指定UI界面下某个部件
---@param uiIndex int UI界面索引
---@param widgetKey int UI界面内部件编号
---@param active bool 是否显示
---@return void
function XDlcCSharpFuncs:SetUiWidgetActive(uiIndex, widgetKey, active)
end

---@desc 设置是否允许Npc使用顶部血条
---@param npcId int
---@param enable bool
---@return void
function XDlcCSharpFuncs:SetNpcTopHpEnable(npcId, enable)
end

---@desc 开关动态血条
---@param npcId int npc对象唯一ID
---@param show bool true开，false关
---@return void
function XDlcCSharpFuncs:ShowDynamicHpBar(npcId, show)
end

---@desc 显示或隐藏场景物件动态血条
---@param sceneObjectId int 场景物件运行时唯一ID
---@param show bool true显示，false隐藏
---@return void
function XDlcCSharpFuncs:ShowSceneObjectDynamicHpBar(sceneObjectId, show)
end

---@desc 获取SceneObject当前血量
---@param sceneObjectId int
---@return int
function XDlcCSharpFuncs:GetSceneObjectHp(sceneObjectId)
end

---@desc 获取SceneObject最大血量
---@param sceneObjectId int
---@return int
function XDlcCSharpFuncs:GetSceneObjectMaxHp(sceneObjectId)
end

---@desc SceneObject是否死亡
---@param sceneObjectId int
---@return bool
function XDlcCSharpFuncs:IsSceneObjectDead(sceneObjectId)
end

---@desc 修改SceneObject受击上下文，仅可在SceneObjectBeforeHit事件中调用
---@param contextId int
---@param damage int
---@param cancel bool
---@return void
function XDlcCSharpFuncs:SetSceneObjectHitContext(contextId, damage, cancel)
end

---@desc 开关Npc头顶标识信息
---@param npcId int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetNpcTopInfoActive(npcId, active)
end

---@desc 开关假结算（黑白龙转场演出用
---@desc 已弃用
---@param active bool
---@return void
function XDlcCSharpFuncs:SetFakeSettleActive(active)
end

---@desc 显示CV提示
---@param npcId int
---@param npcUUId int
---@param actionId int
---@return void
function XDlcCSharpFuncs:ShowCvTips(npcId, npcUUId, actionId)
end

---@desc 显示关卡信息
---@param textId int 信息对应的string的ID
---@param processId int 进度对应的string的ID
---@param sortPosition int 放置位置
---@param isComplete bool 是否完成
---@param textArgs LuaTable 默认值:null
---@param processArgs LuaTable 默认值:null
---@return void
function XDlcCSharpFuncs:ShowStageInfo(textId, processId, sortPosition, isComplete, textArgs, processArgs)
end

---@desc 设置小怪是否可以显示血条
---@param npcUUID int
---@param canShow bool
---@return void
function XDlcCSharpFuncs:SetMonsterCanShowHpInfo(npcUUID, canShow)
end

---@desc 打开通用黑幕特效
---@param enterDuration float 默认值:0f 进入黑幕时长，单位秒；默认0，无渐入过渡。
---@param exitDuration float 默认值:0f 退出黑幕时长，单位秒；默认0，无渐出过渡。
---@return void
function XDlcCSharpFuncs:PlayBlackScreenEffect(enterDuration, exitDuration)
end

---@desc 播放屏幕特效(控制时长)【注】引用的屏幕特效需要添加脚本资源依赖表
---@param screenEffectId int 屏幕特效Id，引自Product\Table\Client\StatusSyncFight\ScreenEffect.tab
---@param enterDuration float 特效渐入时长(单位/s)
---@param exitDuration float 特效渐出时长(单位/s)
---@return void
function XDlcCSharpFuncs:PlayScreenEffectById(screenEffectId, enterDuration, exitDuration)
end

---@desc 播放持续屏幕特效(不控制时长), 需要使用KillStayScreenEffectById关闭【注】引用的屏幕特效需要添加脚本资源依赖表
---@param screenEffectId int 屏幕特效Id，引自Product\Table\Client\StatusSyncFight\ScreenEffect.tab
---@return void
function XDlcCSharpFuncs:PlayStayScreenEffectById(screenEffectId)
end

---@desc 卸载屏幕特效(不控制时长)
---@param screenEffectId int 屏幕特效Id，引自Product\Table\Client\StatusSyncFight\ScreenEffect.tab
---@return void
function XDlcCSharpFuncs:KillStayScreenEffectById(screenEffectId)
end

---@desc 为指定关卡物体播放特效
---@param sceneObjectPlaceId int 关卡物体的PlaceId
---@param effectName string 特效名
---@param posOffset Vector3 特效位置偏移
---@param rotOffset Vector3 特效旋转偏移
---@param scale Vector3 特效缩放
---@param partNames string[] 默认值:null 在指定部位播放的部位列表
---@return void
function XDlcCSharpFuncs:BindSceneObjectEffect(sceneObjectPlaceId, effectName, posOffset, rotOffset, scale, partNames)
end

---@desc 为指定关卡物体移除特效
---@param sceneObjectPlaceId int 关卡物体的PlaceId
---@param effectName string 特效名
---@return void
function XDlcCSharpFuncs:UnBindSceneObjectEffect(sceneObjectPlaceId, effectName)
end

---@desc 为指定关卡Npc播放特效
---@param npcPlaceId int 关卡Npc的PlaceId
---@param effectName string 特效名
---@param posOffset Vector3 特效位置偏移
---@param rotOffset Vector3 特效旋转偏移
---@param scale Vector3 特效缩放
---@param partNames string[] 默认值:null 在指定部位播放的部位列表
---@return void
function XDlcCSharpFuncs:BindNpcEffect(npcPlaceId, effectName, posOffset, rotOffset, scale, partNames)
end

---@desc 为指定关卡Npc移除特效
---@param npcPlaceId int 关卡Npc的PlaceId
---@param effectName string 特效名
---@return void
function XDlcCSharpFuncs:UnBindNpcEffect(npcPlaceId, effectName)
end

---@desc 创建特效
---@param effectName string 特效名
---@param position Vector3 位置
---@param rotation Vector3 旋转
---@return void
function XDlcCSharpFuncs:CreateCommonEffect(effectName, position, rotation)
end

---@desc 设置关卡实体所有空间音效开关
---@param actorType int 枚举, 参考ETargetActorType, 默认为空不起效
---@param placeId int 关卡实体PlaceId
---@param active bool
---@return void
function XDlcCSharpFuncs:SetActorAllSpaceAudioActive(actorType, placeId, active)
end

---@desc 设置关卡实体一个空间音效开关
---@param actorType int 枚举, 参考ETargetActorType, 默认为空不起效
---@param placeId int 关卡实体PlaceId
---@param index int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetActorOneSpaceAudioActive(actorType, placeId, index, active)
end

---@desc 播放背景音乐：SceneObject、LevelLogic、LevelPresent 走 Level，其余 Proxy 类型走 Battle。
---@desc 来源按脚本类型与配置 ID 确定，同来源同 Cue 复用请求，由 StopMusic 按来源与 CueId 结束。
---@desc 参考文档：【需求】V2.13 音频需求对接-音频战斗控制逻辑相关(2024.02.29) -【2.3 BGM相关】
---@param cueId int 音频文件id
---@param stopDuration float 默认值:-1 本次播放的BGM停止时其声音降低所需时间
---@param startTime float 默认值:-1 本次播放的起始时刻（相对于音频时间长度）
---@param endTime float 默认值:-1 本次播放的截止时刻（相对于音频时间长度）
---@param lastFor float 默认值:-1 本次播放持续多久时间
---@param fadeIn float 默认值:0 即将播放的BGM淡入的时间
---@param fadeOut float 默认值:0 :当前BGM淡出的时间
---@return void
function XDlcCSharpFuncs:PlayMusicInOut(cueId, stopDuration, startTime, endTime, lastFor, fadeIn, fadeOut)
end

---@desc 结束与当前 Proxy 来源身份相同、CueId 相同的全部 BGM 请求。
---@desc 包括尚未获选、暂停、播放已结束及保存在停用环境中的请求；同类型、同配置的 Proxy 共享停止范围。
---@param cueId int 需结束的音频文件 ID；必须大于 0。
---@param stopDuration float 默认值:0f 停止时的淡出秒数；默认立即停止。
---@return void
function XDlcCSharpFuncs:StopMusic(cueId, stopDuration)
end

---@desc 以平滑过渡形式修改全局 AISAC 参数。
---@param controlName string aisac参数名
---@param targetValue float 目标值
---@param startValue float 默认值:-1 起始值
---@param curveTime float 默认值:-1 过渡时间
---@return void
function XDlcCSharpFuncs:ChangeMusicAisacTween(controlName, targetValue, startValue, curveTime)
end

---@desc 设置音频音量控制模式（默认乘法合并）
---@param mode int 0:不控制 1:乘法合并 2:取最高值 3:取最低值 4:取优先级
---@return void
function XDlcCSharpFuncs:SetAudioVolumeControlMode(mode)
end

---@desc 音频音量调整
---@param volumeController int 发起来源, 参考FightAudio.FightAudioControllerType
---@param audioType int 音频类型 引自XAudioManager.PlayType, 1:音乐 2:音效 4:CV
---@param volume float 音量
---@param curveTime float 过渡时长
---@return void
function XDlcCSharpFuncs:ChangeAudioVolume(volumeController, audioType, volume, curveTime)
end

---@desc 设置音频开关控制模式（默认与逻辑,指多方权限分配: 关卡控制、角色控制、怪物控制, 详细参考主线音频控制行为树节点）
---@param mode int 0:不控制 1:与逻辑 2:或逻辑 3:优先级
---@return void
function XDlcCSharpFuncs:SetAudioSwitchControlMode(mode)
end

---@desc 设置音频是否开启
---@param volumeController int 发起来源, 参考FightAudio.FightAudioControllerType
---@param audioType int 音频类型 引自XAudioManager.PlayType, 1:音乐 2:音效 4:CV
---@param isOpen bool 是否开启
---@return void
function XDlcCSharpFuncs:ChangeAudioEnable(volumeController, audioType, isOpen)
end

---@desc 播放Bgm
---@param controllerType int 发起来源, 参考FightAudio.FightAudioOperationControllerType
---@param cueId int Bgm cueId
---@param startTime float 将播放Bgm的起始时间
---@param endTime float 音频截止功能：将播放Bgm的截止时间
---@param stopDuration float 音频截止功能：将播放Bgm停止时声音淡出时间
---@param lastFor float 音频截止功能：将播放Bgm的的累计播放时间, 设置此BGM循环播放时长, 若填写startTime和endTime, 循环以填入时间戳为准, 若均为0则默认整首循环
---@param fadeInDuration float 将播放Bgm淡入时长
---@param fadeOutDuration float 被切换Bgm淡出时长
---@param isCrossFade bool 是否是交叉淡入淡出, 交叉淡入淡出是CriWare的功能和fade不同, 开启后表示使用CriWare的交叉淡出功能，否则是普通的淡入淡出
---@return void
function XDlcCSharpFuncs:PlayFightAudioBgm(controllerType, cueId, startTime, endTime, stopDuration, lastFor, fadeInDuration, fadeOutDuration, isCrossFade)
end

---@desc 播放音效
---@param cueId int
---@param actorType int 默认值:0 枚举, 参考ETargetActorType, 默认为空不起效, 3D音效效果需要选定一个物体
---@param actorId int 默认值:0 npc或SceneObj的uuid, 默认为0不起效
---@param duration float 默认值:-1 基于tween渐入, 默认为-1不起效
---@param stopDuration float 默认值:-1 基于自动stop(一定要配合endtime和lastFor)的渐出, 默认为-1不起效
---@param startTime float 默认值:-1 【Cri参数】从cue的指定ms开始播放, 默认为-1不起效
---@param endTime float 默认值:-1 【Cri参数】在cue的指定ms结束播放, 默认为-1不起效
---@param lastFor float 默认值:-1 在累计播放该ms时间后自动stop, 默认为-1不起效
---@param attack float 默认值:-1 【Cri参数】, 默认为-1不起效
---@param release float 默认值:-1 【Cri参数】, 默认为-1不起效
---@return int # AudioId, 用以进行暂停、恢复、停止、调节音量
function XDlcCSharpFuncs:PlaySound(cueId, actorType, actorId, duration, stopDuration, startTime, endTime, lastFor, attack, release)
end

---@desc 通过AudioUid设置音频音量
---@param audioId int
---@param volume float
---@return void
function XDlcCSharpFuncs:ChangeAudioVolumeByUid(audioId, volume)
end

---@desc 通过AudioUid暂停音频
---@param audioUid int
---@return void
function XDlcCSharpFuncs:PauseAudioByUid(audioUid)
end

---@desc 通过AudioUid恢复音频
---@param audioId int
---@return void
function XDlcCSharpFuncs:ResumeAudioByUid(audioId)
end

---@desc 通过AudioUid停止音频
---@param audioUid int
---@return void
function XDlcCSharpFuncs:StopAudioByUid(audioUid)
end

---@desc 停止Bgm
---@param controllerType int 发起来源, 参考FightAudio.FightAudioOperationControllerType
---@param cueId int Bgm cueId
---@return void
function XDlcCSharpFuncs:StopFightAudioBgm(controllerType, cueId)
end

---@desc 暂停当前播放的BGM
---@param controllerType int 发起来源, 参考FightAudio.FightAudioOperationControllerType
---@return void
function XDlcCSharpFuncs:PauseFightAudioBgm(controllerType)
end

---@desc 恢复当前暂停的BGM
---@param controllerType int 发起来源, 参考FightAudio.FightAudioOperationControllerType
---@return void
function XDlcCSharpFuncs:ResumeFightAudioBgm(controllerType)
end

---@desc BGM Block功能开关
---@param isOpen bool
---@return void
function XDlcCSharpFuncs:SetFightAudioBlockOperationEnable(isOpen)
end

---@desc 初始化BGM Block
---@param blockIndex int
---@return void
function XDlcCSharpFuncs:InitAudioBlock(blockIndex)
end

---@desc 战斗用切换BGM Block 使用前先调用InitAudioBlock接口
---@param blockIndex int
---@return void
function XDlcCSharpFuncs:SwitchFightAudioBlockByFight(blockIndex)
end

---@desc 关卡用切换BGM Block 使用前先调用InitAudioBlock接口
---@param blockIndex int
---@return void
function XDlcCSharpFuncs:SwitchFightAudioBlockByLevel(blockIndex)
end

---@desc 切换BGM Selector
---@param selectorName string 选择器名称
---@param labelName string 标签名称
---@return void
function XDlcCSharpFuncs:ChangeMusicSelector(selectorName, labelName)
end

---@desc 切换所有音频选择器
---@param selectorName string 选择器名称
---@param labelName string 标签名称
---@return void
function XDlcCSharpFuncs:SetAllAudioSelector(selectorName, labelName)
end

---@desc 增加QTE时间
---@param time float
---@return void
function XDlcCSharpFuncs:AddQTETime(time)
end

---@desc 设置在场玩家进入QTE时间（黯角boss战专用） 参数分别是第几位成员进入QTE增加的时间
---@param time1 float
---@param time2 float
---@param time3 float
---@return void
function XDlcCSharpFuncs:UpdateRoleCountQTETime(time1, time2, time3)
end

---@desc 按Haru2玩法生命周期激活或卸载专属增强输入上下文。
---@param active bool 是否激活。
---@return void
function XDlcCSharpFuncs:SetHaru2EnhancedInputActive(active)
end

---@desc 玩家摇杆用力量化长度
---@return float
function XDlcCSharpFuncs:GetMoveNormalizedDist()
end

---@desc 【仅限玩家npc调用】查询摇杆值 世界坐标水平向量
---@desc 接口使用示例：
---@desc local success, axis = self._proxy:TryGetQueryStickAxis()
---@return bool
---@return Vector2 xyAxis
function XDlcCSharpFuncs:TryGetQueryStickAxis()
end

---@desc 检测按键是否按下
---@param opKey int 参考枚举ENpcOperationKey
---@return bool
function XDlcCSharpFuncs:IsKeyDown(opKey)
end

---@desc 检测按键是否长按
---@param opKey int
---@return bool
---@return float time # 长按时间
function XDlcCSharpFuncs:IsKeyHold(opKey)
end

---@desc 检测按键是否抬起
---@param opKey int
---@return bool
function XDlcCSharpFuncs:IsKeyUp(opKey)
end

---@desc 请提示程序补充注释
---@return bool
function XDlcCSharpFuncs:HasMoveInput()
end

---@desc 请提示程序补充注释
---@return Vector3
function XDlcCSharpFuncs:GetMoveInputOperation()
end

---@desc 【仅限玩家npc调用】查询摇杆值 2D轮盘向量
---@desc 接口使用示例：
---@desc local success, axis = self._proxy:TryGetQueryStickAxisWithoutCamera()
---@return bool
---@return Vector2 xyAxis
function XDlcCSharpFuncs:TryGetQueryStickAxisWithoutCamera()
end

---@desc 修改团队分数
---@param delta int 分数变化量
---@return void
function XDlcCSharpFuncs:ChangeRubikTeamScore(delta)
end

---@desc 获取当前团队分数
---@return int
function XDlcCSharpFuncs:GetRubikTeamScore()
end

---@desc 修改玩家分数
---@param playerNpcId int 玩家Npc的UUID
---@param delta int 分数变化量
---@return void
function XDlcCSharpFuncs:ChangeRubikPlayerScore(playerNpcId, delta)
end

---@desc 获取玩家分数
---@param playerNpcId int 玩家Npc的UUID
---@return int
function XDlcCSharpFuncs:GetRubikPlayerScore(playerNpcId)
end

---@desc 设置玩家猫鼠阵营
---@param npcId int true为猫
---@param isCat bool false为鼠
---@return void
function XDlcCSharpFuncs:SetMouseHunterPlayerCamp(npcId, isCat)
end

---@desc 设置玩家积分
---@param npcId int
---@param score int
---@return void
function XDlcCSharpFuncs:SetMouseHunterPlayerScore(npcId, score)
end

---@desc 设置猫的捕鼠数量
---@param npcId int
---@param huntCount int
---@return void
function XDlcCSharpFuncs:SetCatHuntCount(npcId, huntCount)
end

---@desc 设置老鼠存活时间
---@param npcId int
---@param liveTime int 秒
---@return void
function XDlcCSharpFuncs:SetMouseAliveTime(npcId, liveTime)
end

---@desc 设置老鼠数量
---@param liveCount int 当前存活老鼠数量
---@param totalCount int 总共的老鼠数量（不论死活）
---@return void
function XDlcCSharpFuncs:SetPlayerMouseCount(liveCount, totalCount)
end

---@desc 创建老鼠变身选项列表
---@param npcId int
---@param reserveOptionsTable LuaTable 关卡预定的变身选项列表（包含与出生地关联的几个变身选项）
---@return void
function XDlcCSharpFuncs:CreateMouseTransformOptionList(npcId, reserveOptionsTable)
end

---@desc 开关猫鼠阵营提示
---@desc 该方法会自动判断调用的客户端玩家阵营，显示对应的阵营图标。
---@param tipId int FightTips表中配置的ID
---@return void
function XDlcCSharpFuncs:ShowMouseHunterCampTip(tipId)
end

---@desc 获取玩家的阵营。[玩家ID] = 阵营  1为猫2为鼠
---@return LuaTable
function XDlcCSharpFuncs:MouseHunterGetCatCampIndex()
end

---@desc 设置技能CD
---@param skillId int
---@param skillCD float
---@return void
function XDlcCSharpFuncs:MouseHunterSetSkillCD(skillId, skillCD)
end

---@desc 躲猫猫设置技能最大使用次数
---@param skillId int 要设置的技能Id
---@param value int 最大使用次数
---@return void
function XDlcCSharpFuncs:MouseHunterSetSkillMaxAvailableTimes(skillId, value)
end

---@desc 躲猫猫设置技能单次充能次数（仅关卡主控端调用）
---@param skillId int 要设置的技能Id
---@param chargeTimesValue int 单次充能补充的使用次数
---@return void
function XDlcCSharpFuncs:MouseHunterSetSkillChargeTimes(skillId, chargeTimesValue)
end

---@desc 躲猫猫完全恢复指定 Npc 的技能可用次数
---@param npcUUID int
---@return void
function XDlcCSharpFuncs:MouseHunterFullRecoverySkillCurAvailableTimes(npcUUID)
end

---@desc 躲猫猫设置拾取状态
---@param npcUUID int UUID
---@param isTaking bool 是否正在拾取
---@param duration float 默认值:0 拾取时间
---@return void
function XDlcCSharpFuncs:MouseHunterSetTakingStatus(npcUUID, isTaking, duration)
end

---@desc 躲猫猫添加道具箱拾取状态
---@param itemBoxPlaceId int 道具箱 PlaceId
---@param npcUUID int 拾取 Npc UUID
---@param takingDuration float 拾取时间
---@return void
function XDlcCSharpFuncs:MouseHunterAddItemBoxTakingState(itemBoxPlaceId, npcUUID, takingDuration)
end

---@desc 躲猫猫移除道具箱拾取状态
---@param itemBoxPlaceId int 道具箱 PlaceId
---@param npcUUID int 拾取 Npc UUID
---@return void
function XDlcCSharpFuncs:MouseHunterRemoveItemBoxTakingState(itemBoxPlaceId, npcUUID)
end

---@desc 躲猫猫通知目标玩家创建不需要参数的提示
---@param uuid int
---@param tipId int
---@return void
function XDlcCSharpFuncs:MouseHunterShowTipWithoutArg(uuid, tipId)
end

---@desc 躲猫猫通知玩家创建需要一个整形参数的提示
---@param uuid int
---@param tipId int
---@param arg0 int
---@return void
function XDlcCSharpFuncs:MouseHunterShowTipWithoutOneArg(uuid, tipId, arg0)
end

---@desc 发送战斗信号（仅供实体使用）详见<see cref="XLevelCombatSignalModule"/>
---@param senderUUID int 发送者Actor的UUID
---@param signalId int 信号Id
---@return bool
function XDlcCSharpFuncs:SendCombatSignal(senderUUID, signalId)
end

---@desc 检查任务目标进度是否完成<br/>
---@desc 暂不支持服务端上使用，服务端用了任务系统，就不要用关卡逻辑脚本了。<br/>
---@param questId int 任务 ID
---@param objectiveId int 目标 ID
---@return bool
function XDlcCSharpFuncs:IsQuestObjectiveFinished(questId, objectiveId)
end

---@desc 检查任务目标是否未激活
---@param questId int 任务 ID
---@param objectiveId int 目标 ID
---@return bool
function XDlcCSharpFuncs:IsQuestObjectiveInActive(questId, objectiveId)
end

---@desc 检查是否在任务内
---@param questId int
---@return bool
function XDlcCSharpFuncs:IsInQuest(questId)
end

---@desc 检查系统条件是否达成
---@param conditionId int
---@return bool
function XDlcCSharpFuncs:CheckSystemCondition(conditionId)
end

---@desc 设置系统功能开放或屏蔽
---@param systemFunctionType ESystemFunctionType 系统功能类型枚举
---@param enable bool 是否开放
---@return void
function XDlcCSharpFuncs:SetSystemFuncEntryEnable(systemFunctionType, enable)
end

---@desc 设置一批系统功能开放或屏蔽
---@param enableList List<int> 开放的系统功能类型枚举数组
---@param disableList List<int> 屏蔽的系统功能类型枚举数组
---@return void
function XDlcCSharpFuncs:SetSystemFuncEntryEnableBatch(enableList, disableList)
end

---@desc 控制具体的系统功能状态
---@param systemFunctionType ESystemFunctionType 系统功能类型枚举
---@param args List<object> 控制参数（参数由关卡和系统共同协商，系统定制化解析）例如：关卡要控制小地图是否可以点击打开大地图，控制是否可以进行地图传送等。
---@return void
function XDlcCSharpFuncs:ControlSystemFunction(systemFunctionType, args)
end

---@desc 设置玩家第一人称模式
---@param isFirstPersonMode bool 第一人称模式
---@return void
function XDlcCSharpFuncs:SetPlayerFirstPersonMode(isFirstPersonMode)
end

---@desc 弹出第一人称设置UI
---@param isShowClose bool 是否显示关闭按钮
---@param titleTextKey string 标题文本TextKey
---@return void
function XDlcCSharpFuncs:OpenSetPersonModeUI(isShowClose, titleTextKey)
end

---@desc 获取当前第一人称模式和状态
---@return bool # 第一人称模式
---@return bool state # (第二返回值)第一人称状态
function XDlcCSharpFuncs:GetPlayerFirstPersonModeAndState()
end

---@desc 获取玩家在指定关卡中保存的人称模式数据
---@param levelId int 关卡Id
---@return bool
---@return bool mode # 是否是第一人称模式
function XDlcCSharpFuncs:GetSavedPlayerFirstPersonState(levelId)
end

---@desc 打开【玩家自定义外观】的UI
---@return void
function XDlcCSharpFuncs:ShowPlayerDIYUI()
end

---@desc 显示大世界图文教学
---@param teachId int
---@return void
function XDlcCSharpFuncs:ShowBigWorldTeach(teachId)
end

---@desc 在空花下打开玩法入口并推进相机到指定位置
---@param bigWorldActivityId int
---@param args object[]
---@return void
function XDlcCSharpFuncs:OpenGameplayMainEntrance(bigWorldActivityId, args)
end

---@desc OperateDormitoryPhotoWall
---@return void
function XDlcCSharpFuncs:OperateDormitoryPhotoWall()
end

---@desc 宿舍玩法-与摆件架交互
---@return void
function XDlcCSharpFuncs:OperateDormitoryFrameWall()
end

---@desc 宿舍玩法-修改宿舍涂装
---@return void
function XDlcCSharpFuncs:ChangeDormitorySkin()
end

---@desc 打开拍照玩法
---@param camParamId int
---@param npcPlaceIdList List<int>
---@param sceneObjectPlaceIdList List<int>
---@return void
function XDlcCSharpFuncs:OpenGameplayPhotograph(camParamId, npcPlaceIdList, sceneObjectPlaceIdList)
end

---@desc 获取自走棋Npc自动模式
---@param uuid int npcId
---@return bool
function XDlcCSharpFuncs:GetAutoChessNpcAutoMode(uuid)
end

---@desc 设置自走棋技能冷却显示
---@param uuid int npcId
---@param id int 技能ID
---@param current float 当前进度
---@param max float 最大进度
---@return void
function XDlcCSharpFuncs:SetAutoChessSkillData(uuid, id, current, max)
end

---@desc 设置自走棋技能队列状态
---@param uuid int npcId
---@param id int 技能ID
---@return void
function XDlcCSharpFuncs:SetAutoChessSkillTriggerState(uuid, id)
end

---@desc 设置自走棋技能释放状态
---@param uuid int npcId
---@param id int 技能ID
---@return void
function XDlcCSharpFuncs:SetAutoChessSkillActiveState(uuid, id)
end

---@desc 设置自走棋宝石冷却显示
---@param uuid int npcId
---@param id int 宝石ID
---@param current float 当前进度
---@param max float 最大进度
---@return void
function XDlcCSharpFuncs:SetAutoChessGemData(uuid, id, current, max)
end

---@desc 设置自走棋宝珠触发状态
---@param uuid int npcId
---@param id int 技能ID
---@return void
function XDlcCSharpFuncs:SetAutoChessGemTriggerState(uuid, id)
end

---@desc 设置自走棋宝珠持续生效状态
---@param uuid int npcId
---@param id int 技能ID
---@return void
function XDlcCSharpFuncs:SetAutoChessGemActiveState(uuid, id)
end

---@desc 打开自走棋疲劳UI
---@return void
function XDlcCSharpFuncs:ShowAutoChessTriedMessageTip()
end

---@desc 打开自走棋倒计时UI
---@param seconds int
---@return void
function XDlcCSharpFuncs:ShowAutoChessCountDownMessageTip(seconds)
end

---@desc 获取自走棋Npc
---@param self bool 是否自身
---@return int
function XDlcCSharpFuncs:GetAutoChessNpc(self)
end

---@desc 添加自走棋宝珠触发次数
---@param npcId int
---@param gemId int
---@param value int
---@return void
function XDlcCSharpFuncs:AddAutoChessGemTriggerRecord(npcId, gemId, value)
end

---@desc TODO 自走棋调试用 绑定UI
---@param uuid int npcId
---@param self bool 是否自身
---@return void
function XDlcCSharpFuncs:SetAutoChessNpcUi(uuid, self)
end

---@desc 获取自走棋角色配置ID
---@param uuid int
---@return int
function XDlcCSharpFuncs:GetAutoChessCharacterId(uuid)
end

---@desc 设置自走棋UI显隐动画
---@param active bool
---@param animName string
---@return void
function XDlcCSharpFuncs:SetAutoChessUiActive(active, animName)
end

---@desc 设置自走棋计时器UI显隐
---@param active bool
---@param offset int
---@return void
function XDlcCSharpFuncs:SetAutoChessTimerTipsActive(active, offset)
end

---@desc 根据SkillId获取技能配置
---@param id int
---@return XTable.XTableTheatre5ItemSkill
function XDlcCSharpFuncs:GetAutoChessSkillConfig(id)
end

---@desc 根据MagicId获取技能配置
---@param id int
---@return XTable.XTableTheatre5ItemSkill
function XDlcCSharpFuncs:GetAutoChessSkillConfigByMagicId(id)
end

---@desc 获取角色配置
---@param id int
---@return XTable.XTableTheatre5Character
function XDlcCSharpFuncs:GetAutoChessCharacterConfig(id)
end

---@desc 获取宝珠配置
---@param id int
---@return XTable.XTableTheatre5ItemRune
function XDlcCSharpFuncs:GetAutoChessRuneConfig(id)
end

---@desc 赛后结算MagicId映射到SkillId
---@param magicId int
---@param skillId int
---@return void
function XDlcCSharpFuncs:MagicIdToSkillIdMapping(magicId, skillId)
end

---@desc 设置连携玩法激活
---@param active bool 是否激活
---@return void
function XDlcCSharpFuncs:SetGameplayFullChainActive(active)
end

---@desc 获取连携技能上下文数据
---@return LuaTable
function XDlcCSharpFuncs:GetFullChainContext()
end

---@desc 获取锁定破韧状态
---@param uuid int
---@return bool
function XDlcCSharpFuncs:GetNpcInBrokenState(uuid)
end

---@desc 获取锁定削韧状态
---@param uuid int
---@return bool
function XDlcCSharpFuncs:GetNpcInBreakState(uuid)
end

---@desc 获取韧性状态
---@param uuid int
---@return int
function XDlcCSharpFuncs:GetNpcBreakState(uuid)
end

---@desc 获取韧性值
---@param uuid int
---@return int
---@return int max # 最大值
function XDlcCSharpFuncs:GetNpcBreakGauge(uuid)
end

---@desc 设置韧性值
---@param uuid int
---@param value int
---@param condition ENpcBreakStateCondition
---@return bool
function XDlcCSharpFuncs:SetNpcBreakGauge(uuid, value, condition)
end

---@desc 设置击破/韧性条激活状态
---@param uuid int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetNpcBreakGaugeActive(uuid, active)
end

---@desc 设置OverDrive激活状态
---@param uuid int
---@param active bool
---@return void
function XDlcCSharpFuncs:SetNpcOverDriveActive(uuid, active)
end

---@desc 获取Npc OverDrive 状态
---@param uuid int
---@return ENpcOverDriveState
function XDlcCSharpFuncs:GetNpcOverDriveState(uuid)
end

---@desc 开关团队极限技玩法
---@param enable bool
---@param maxEnergy int 能量上限
---@param chainLimitTime float 连续释放判定最大时间间隔
---@return void
function XDlcCSharpFuncs:SetTeamWorkSkillActive(enable, maxEnergy, chainLimitTime)
end

---@desc 消耗团队极限技能量
---@param npcUUID int
---@param energy int
---@param skillId int
---@return void
function XDlcCSharpFuncs:CastTeamWorkEnergy(npcUUID, energy, skillId)
end

---@desc 添加团队极限技能量
---@param npcUUID int
---@param energy int
---@return void
function XDlcCSharpFuncs:AddTeamWorkEnergy(npcUUID, energy)
end

---@desc 设置团队极限技能量
---@param npcUUID int
---@param energy int
---@return void
function XDlcCSharpFuncs:SetTeamWorkEnergy(npcUUID, energy)
end

---@desc 清除团队极限技能量
---@param npcUUID int
---@return void
function XDlcCSharpFuncs:CleanTeamWorkEnergy(npcUUID)
end

---@desc 获取团队极限机能量
---@param npcUUID int
---@return int
function XDlcCSharpFuncs:GetTeamWorkEnergy(npcUUID)
end

---@desc 获取团队极限机最大能量
---@return int
function XDlcCSharpFuncs:GetTeamWorkMaxEnergy()
end

---@desc 设置Npc团队极限技可用次数
---@param npcUUID int
---@param count int
---@return void
function XDlcCSharpFuncs:SetTeamWorkSkillNpcRemainUseCount(npcUUID, count)
end

---@desc 获取Npc团队极限技可用次数
---@param npcUUID int
---@return int
function XDlcCSharpFuncs:GetTeamWorkSkillNpcRemainUseCount(npcUUID)
end

---@desc 开启角力
---@param launcherNpcUUID int 发起者UUID
---@param targetNpcUUID int 目标UUID
---@param wrestleId int 角力配置ID
---@return void
function XDlcCSharpFuncs:CastWrestle(launcherNpcUUID, targetNpcUUID, wrestleId)
end

---@desc 请求进入T位角力玩法（进入后 FlowType=TWrestle，流程由服务器状态机驱动）。
---@desc 客户端本地做阶段守卫与前置检测（存活/异常状态/距离/落位障碍）挡掉明显无效请求，服务器仍做权威校验；
---@desc 检测失败静默返回，是否成功进入以 Wrestle2Start 世界事件为准
---@param bossUUID int 怪物UUID
---@param tRoleUUID int T位角色UUID
---@param wrestleId int 角力配置ID
---@return void
function XDlcCSharpFuncs:Wrestle2Enter(bossUUID, tRoleUUID, wrestleId)
end

---@desc 请求进入非T位连续弹刀流程（FlowType=NonTParry，弹刀次数按角力主配置表 NonTParryCountInitValue 初始化）。
---@desc T 位角力进行中会被拒绝（非T不能打断T位；T位进入时会打断非T流程）
---@param wrestleId int 角力配置ID
---@param bossUUID int 参与非T流程的怪物UUID
---@param triggerRoleUUID int 初始触发流程的角色UUID
---@return void
function XDlcCSharpFuncs:Wrestle2EnterNonTParry(wrestleId, bossUUID, triggerRoleUUID)
end

---@desc 请求增量修改非T位剩余弹刀次数（可负；仅非T流程进行中有效，服务器权威校验并 clamp 到 ≥0）
---@param delta int 增量
---@return void
function XDlcCSharpFuncs:Wrestle2AddNonTParryCount(delta)
end

---@desc 请求结束非T位连续弹刀流程（幂等；Active=false，弹刀次数清零）
---@return void
function XDlcCSharpFuncs:Wrestle2EndNonTParry()
end

---@desc 读取当前所处的角力流程类型（0=无 1=T位角力 2=非T位连续弹刀，对应 EWrestle2FlowType；T位与非T互斥）
---@return int # 流程类型
function XDlcCSharpFuncs:Wrestle2GetFlowType()
end

---@desc 控制反击QTE奖励按钮的显隐（派发 Wrestle2CounterQte 世界事件，UI 侧据 Show 开关按钮）。
---@desc 供 Lua 追击流程按需接管按钮时机：开启奖励窗口时传 true，窗口结束/中断时传 false。
---@desc autoCountdown=true 且开启时，代码按角力全局表的奖励QTE时长自动倒计时后关闭，无需 Lua 再手动关闭。
---@desc 默认仅控制本端；broadcast=true 时由服务器转发，同关卡各客户端收到后应用按钮和倒计时设置。
---@param show bool true=显示按钮，false=关闭
---@param autoCountdown bool true=开启后自动倒计时关闭（时长取全局配置），false=交由 Lua 手动关闭
---@param broadcast bool 默认值:false 是否广播给同关卡所有客户端，默认false，仅控制本端
---@return void
function XDlcCSharpFuncs:Wrestle2SetCounterQteButton(show, autoCountdown, broadcast)
end

---@desc 开启投票跳过会话（可跳过剧情演出开始时调用）。目标票数=当前对局玩家数，一人一票；
---@desc 会话进行中重复调用会被忽略
---@return void
function XDlcCSharpFuncs:SkipVoteBegin()
end

---@desc 结束投票跳过会话（演出自然结束/中断而票未满时调用，幂等）。
---@desc 票满时玩法自行结束并派发 OnSkipVotePassed 回调，无需调用本接口
---@return void
function XDlcCSharpFuncs:SkipVoteEnd()
end

---@desc 开启多人弹刀
---@param launcherNpcUUID int 发起者UUID
---@param targetNpcUUID int 目标UUID
---@param id int 多人弹刀配置ID
---@return void
function XDlcCSharpFuncs:CastMultiParry(launcherNpcUUID, targetNpcUUID, id)
end

---@desc 关卡专用操作按键开关
---@param operationKey int 操作Id
---@param npcId int npc Id
---@param state bool 开关状态
---@return void
function XDlcCSharpFuncs:SetLevelButtonOpEnabled(operationKey, npcId, state)
end

---@desc 怪物专用操作按键开关
---@param operationKey int 操作Id
---@param npcId int npc Id
---@param state bool 开关状态
---@return void
function XDlcCSharpFuncs:SetMonsterButtonOpEnabled(operationKey, npcId, state)
end

---@desc 玩家专用操作按键开关
---@param operationKey int 操作Id
---@param npcId int npc Id
---@param state bool 开关状态
---@return void
function XDlcCSharpFuncs:SetPlayerButtonOpEnabled(operationKey, npcId, state)
end

---@desc Npc专用操作按键开关
---@param operationKey int 操作Id
---@param npcId int npc Id
---@param state bool 开关状态
---@return void
function XDlcCSharpFuncs:SetNpcButtonOpEnabled(operationKey, npcId, state)
end

---@desc 关卡专用操作按键显隐
---@param uiType int ui类型
---@param operationKey int 操作按键
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetLevelOperationUiState(uiType, operationKey, npcId, uiState)
end

---@desc 怪物专用操作按键显隐
---@param uiType int ui类型
---@param operationKey int 操作按键
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetMonsterOperationUiState(uiType, operationKey, npcId, uiState)
end

---@desc 玩家专用操作按键显隐
---@param uiType int ui类型
---@param operationKey int 操作按键
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetPlayerOperationUiState(uiType, operationKey, npcId, uiState)
end

---@desc Npc专用操作按键显隐
---@param uiType int ui类型
---@param operationKey int 操作按键
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetNpcOperationUiState(uiType, operationKey, npcId, uiState)
end

---@desc 关卡专用Ui显隐
---@param uiType int ui类型
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetLevelUiState(uiType, npcId, uiState)
end

---@desc Haru2锁定图标权限：1允许显示，2隐藏，3未启用；目标0表示全部怪物。
---@desc 来源沿用EUiStateControlSource，默认4为Level；Show只释放本来源，不取消真实锁定。
---@desc 仅在需要显示变化的客户端调用，UI未就绪/目标无效/服务端返回false。
---@param uiState int
---@param targetNpcUuid int 默认值:0
---@param controlSource int 默认值:4
---@return bool
function XDlcCSharpFuncs:SetHaru2LockUiState(uiState, targetNpcUuid, controlSource)
end

---@desc Haru2韧性条权限：状态/目标/来源同SetHaru2LockUiState，Show恢复自然显示规则。
---@desc 保留有效削韧计时，隐藏期间不影响NPC韧性机制和锁定图标。
---@param uiState int
---@param targetNpcUuid int 默认值:0
---@param controlSource int 默认值:4
---@return bool
function XDlcCSharpFuncs:SetHaru2ResilienceUiState(uiState, targetNpcUuid, controlSource)
end

---@desc 一次设置Haru2锁定图标与韧性条权限，统一刷新；不关闭Proxy，也不改变交互球。
---@param uiState int
---@param targetNpcUuid int 默认值:0
---@param controlSource int 默认值:4
---@return bool
function XDlcCSharpFuncs:SetHaru2LockAndResilienceUiState(uiState, targetNpcUuid, controlSource)
end

---@desc 单怪韧性条强制显示：目标必须是怪物实例UUID，1开启、2释放本来源请求，默认来源4为Level。
---@desc 只绕过自然超时与距离，仍服从全局/目标遮挡、镜头和存活资格；未就绪返回false。
---@param targetNpcUuid int
---@param enabledType int
---@param controlSource int 默认值:4
---@return bool
function XDlcCSharpFuncs:SetHaru2ResilienceForceShow(targetNpcUuid, enabledType, controlSource)
end

---@desc 怪物专用Ui显隐
---@param uiType int ui类型
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetBossUiState(uiType, npcId, uiState)
end

---@desc 玩家专用Ui显隐
---@param uiType int ui类型
---@param npcId int npc Id
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetPlayerUiState(uiType, npcId, uiState)
end

---@desc Npc来源控制公共Ui根节点显隐，同一Ui按运行时Npc UUID独立聚合
---@param uiType int ui类型
---@param npcId int 控制来源Npc的运行时UUID
---@param uiState int ui状态(1: 显示，2：隐藏但可以点击，3：未启用)
---@return void
function XDlcCSharpFuncs:SetNpcUiState(uiType, npcId, uiState)
end

---@desc 显示快速信息
---@param emojiId int QuickEmoji表中的Id
---@return void
function XDlcCSharpFuncs:ShowQuickMessage(emojiId)
end

---@desc 发送UI事件
---@param eventId int RelinkSkillTips表中ID
---@param eventType int SendUiEventType枚举中的类型
---@param uuId int 事件来源Npc的UUID（用于确定显示的名字/头像及目标面板）
---@param isSync bool 默认值:true 是否通过网络同步给其他客户端，默认开启
---@return void
function XDlcCSharpFuncs:SendUIEvent(eventId, eventType, uuId, isSync)
end

---@desc 显示机制条
---@param id int 机制ID
---@param currentValue float 当前值
---@param attributeTargetValue float 属性目标值
---@param priority int 默认值:0 优先级
---@param npcUUID int 默认值:0 NpcUUID（用于Npc属性和护盾机制条）
---@param attributeType int 默认值:0 属性类型
---@param isReverseDirection bool 默认值:false 是否为反方向（true为反方向，false为正方向）
---@param autoDestroy bool 默认值:true 是否自动销毁（根据机制条方向和目标值条件自动销毁/关闭机制条）
---@param isSendToOneNpcUUId int 默认值:0 是否向指定UUID单独发送
---@return void
function XDlcCSharpFuncs:ShowMechanismBar(id, currentValue, attributeTargetValue, priority, npcUUID, attributeType, isReverseDirection, autoDestroy, isSendToOneNpcUUId)
end

---@desc 隐藏机制条
---@param id int 机制ID
---@return void
function XDlcCSharpFuncs:HideMechanismBar(id)
end

---@desc 清除所有机制条
---@return void
function XDlcCSharpFuncs:ClearAllMechanismBars()
end

---@desc 设置战斗UI显示状态
---@param uiType int UI类型（EFightUiType枚举值）
---@param npcId int Npc的ID（绑定Npc的UI会用到，非绑定UI忽略此参数）
---@param controlSource int 控制来源（EUiStateControlSource枚举值）
---@param uiState int 目标状态（EUiState枚举值）
---@return void
function XDlcCSharpFuncs:SetFightUiState(uiType, npcId, controlSource, uiState)
end

---@desc 按照UI抖动组Id进行UI抖动
---@param targetControllerNpcUUID int 指定Npc的端进行抖动 填0表示广播
---@param uiShakeGroupId int UI抖动组ID
---@param shakeTime float 抖动时间
---@param shakeRangeX float X轴抖动幅度
---@param shakeRangeY float Y轴抖动幅度
---@param shakeGroupNpcUUID int 指定绑定NPC的组进行抖动
---@return void
function XDlcCSharpFuncs:UIShakeGroupDoShake(targetControllerNpcUUID, uiShakeGroupId, shakeTime, shakeRangeX, shakeRangeY, shakeGroupNpcUUID)
end

---@desc 在矩形区域内生成泊松盘采样点
---@param width float 区域宽度（X 方向）
---@param height float 区域高度（Y 方向）
---@param radius float 最小间距 r
---@return LuaTable # 长度为2的倍数的LuaTable [x1, y1, x2, y2....]
function XDlcCSharpFuncs:PoissonDiscPoints(width, height, radius)
end

---@desc 开始掉落物流程（旧接口，全部参数走默认：一帧全爆、360°、Boss位置）
---@return void
function XDlcCSharpFuncs:PlayDropEffect()
end

---@desc 开始掉落物流程
---@param npcUUID int 爆装备的npc，0=不指定（回退Boss位置）
---@param duration float 爆装备持续时间，结束后最后一帧掉落剩余全部装备；0=一帧全爆
---@param dropPower float 节奏控制参数，前疏后密曲线的power
---@param dropRatio float 前面有节奏掉落装备的占比（0~1），其余末帧齐爆
---@param direction float 以npc自身朝向为基准的方向偏移角，0=正前，顺时针增大
---@param angleRange float 掉落物总角度范围
---@param startPoint string 掉落原点骨骼节点名，空=npc位置
---@param minDistance float 实际出发点距掉落原点的最小距离
---@param maxDistance float 实际出发点距掉落原点的最大距离
---@param horiSpeedMultiplier float 水平初速度倍率
---@param vertSpeedMultiplier float 垂直初速度倍率
---@param maxEffectNum int 默认值:50 本次最多生成的掉落表现实例数，默认50，非正数不生成；超限优先裁减Relink道具
---@return void
function XDlcCSharpFuncs:PlayDropEffect(npcUUID, duration, dropPower, dropRatio, direction, angleRange, startPoint, minDistance, maxDistance, horiSpeedMultiplier, vertSpeedMultiplier, maxEffectNum)
end

---@desc 播放NpcCV
---@param npcUUID int
---@param npcCvKind int 配置ID
---@param actionId int 行为ID
---@param syncType EAudioLuaFuncSyncType 同步类型
---@return void
function XDlcCSharpFuncs:PlayNpcCV(npcUUID, npcCvKind, actionId, syncType)
end

---@desc 播放关卡CV
---@param npcCvKind int 配置ID
---@param actionId int 行为ID
---@param syncType EAudioLuaFuncSyncType 同步类型
---@return void
function XDlcCSharpFuncs:PlayLevelCV(npcCvKind, actionId, syncType)
end

---@desc 设置Npc发声音量
---@param npcUUID int
---@param volume float 音量
---@return void
function XDlcCSharpFuncs:SetNpcVolume(npcUUID, volume)
end

---@desc 设置关卡发声音量
---@param volume float 音量
---@return void
function XDlcCSharpFuncs:SetLevelVolume(volume)
end

---@desc 查询Npc是否处于救援状态
---@param npcUUID int
---@return bool
function XDlcCSharpFuncs:GetNpcIsAid(npcUUID)
end

---@desc 查询所有救援中的Npc
---@param npcUUID int
---@return List<int>
function XDlcCSharpFuncs:GetNpcAidsList(npcUUID)
end

---@desc 导航网格添加连接点
---@param startPoint Vector3 连接点起点
---@param endPoint Vector3 连接点终点
---@param extents Vector3 连接点寻路容差范围
---@return void
function XDlcCSharpFuncs:NavMeshAddOffMeshLink(startPoint, endPoint, extents)
end

---@desc 寻找navmeshPoint最近点(默认范围y = 500, xz = 25)
---@param point Vector3
---@param extends Vector3
---@return Vector3
function XDlcCSharpFuncs:FindNavMeshNearPoint(point, extends)
end

---@desc 寻找Npc可到达的navmeshPoint最近点：先从Npc指定高度位置向给定点做射线检测，
---@desc 若中途被空气墙阻挡，则将目标点收缩到墙体命中点内侧，再查询NavMesh最近点，防止点落在空气墙外
---@param npcUUID int 射线起点Npc的UUID（一般传玩家）
---@param point Vector3 原始点
---@param rayHeightOffset float 射线起点相对Npc位置的高度偏移
---@param wallInset float 命中空气墙后目标点向墙内侧收缩的距离
---@param extends Vector3 NavMesh搜寻范围(不填或者000就是默认范围)
---@return Vector3 # 可到达的NavMesh坐标，Npc无效时按原始点查询
function XDlcCSharpFuncs:FindReachableNavMeshNearPoint(npcUUID, point, rayHeightOffset, wallInset, extends)
end

---@desc 获取Npc的玩法属性值
---@param npcUUID int Npc的UUID
---@param attribType int Npc属性类型枚举
---@return int
function XDlcCSharpFuncs:GetNpcGameplayAttribValue(npcUUID, attribType)
end

---@desc 获取Npc的玩法属性最大值
---@param npcUUID int Npc的UUID
---@param attribType int Npc属性类型枚举
---@return int
function XDlcCSharpFuncs:GetNpcGameplayAttribMaxValue(npcUUID, attribType)
end

---@desc 获取Npc的玩法属性百分比
---@param npcUUID int Npc的UUID
---@param attribType int Npc属性类型枚举
---@return float
function XDlcCSharpFuncs:GetNpcGameplayAttribRate(npcUUID, attribType)
end

---@desc 增加Npc玩法属性的加成值
---@param npcUUID int Npc的UUID
---@param attribType int 属性类型
---@param value double 基础值
---@param percent double 万分比加成
---@return void
function XDlcCSharpFuncs:AddNpcGameplayAttribAdditive(npcUUID, attribType, value, percent)
end

---@desc 改变Npc玩法属性的能量值
---@param npcUUID int Npc的UUID
---@param attribType int 属性类型
---@param value double 值
---@return void
function XDlcCSharpFuncs:ChangeNpcGameplayEnergy(npcUUID, attribType, value)
end

---@desc 设置Npc玩法属性的能量值
---@param npcUUID int Npc的UUID
---@param attribType int 属性类型
---@param value double 值
---@return void
function XDlcCSharpFuncs:SetNpcGameplayEnergy(npcUUID, attribType, value)
end

---@desc 获取肉鸽6Npc
---@param self bool 是否自身
---@return int
function XDlcCSharpFuncs:Theatre6GetNpc(self)
end

---@desc 肉鸽6获取角色主动技能列表
---@param npcUUID int
---@return List<int>
function XDlcCSharpFuncs:Theatre6GetMainSkill(npcUUID)
end

---@desc 肉鸽6获取角色拼刀成功技能
---@param npcUUID int
---@return int
function XDlcCSharpFuncs:Theatre6GetWrestleDeriveSkill(npcUUID)
end

---@desc 肉鸽6获取角色超算成功技能
---@param npcUUID int
---@return int
function XDlcCSharpFuncs:Theatre6GetDodgeDeriveSkill(npcUUID)
end

---@desc 肉鸽6获取角色插入技能
---@param npcUUID int
---@return int
function XDlcCSharpFuncs:Theatre6GetInsertDeriveSkill(npcUUID)
end

---@desc 肉鸽6根据配置Id获取角色配置
---@param id int
---@return XTable.XTableTheatre6Character
function XDlcCSharpFuncs:Theatre6GetCharacterConfig(id)
end

---@desc 肉鸽6根据配置Id获取技能配置
---@param id int
---@return XTable.XTableTheatre6Skill
function XDlcCSharpFuncs:Theatre6GetSkillConfig(id)
end

---@desc 肉鸽6启动拼刀拼点流程(配合拼点结束lua事件)
---@desc <param name="time">表演时间</param>
---@param time float 表演时间
---@return void
function XDlcCSharpFuncs:Theatre6StartWrestleRollDice(time)
end

---@desc 肉鸽6启动超算拼点流程(配合拼点结束lua事件)
---@desc <param name="launcherUUID">发起拼点的角色</param>
---@desc <param name="time">表演时间</param>
---@param launcherUUID int 发起拼点的角色
---@param time float 表演时间
---@return void
function XDlcCSharpFuncs:Theatre6StartDodgeRollDice(launcherUUID, time)
end

---@desc 开启补偿
---@param type int 补偿类型
---@param OpenDiceSelf bool 开启个人
---@param OpenDiceEnemy bool 开启敌人
---@return void
function XDlcCSharpFuncs:Theatre6OpenDice(type, OpenDiceSelf, OpenDiceEnemy)
end

---@desc 开启个人补偿状态
---@param type int 补偿类型
---@param open bool
---@return void
function XDlcCSharpFuncs:OpenTheatre6DiceSelf(type, open)
end

---@desc 开启敌人补偿状态
---@param type int 补偿类型
---@param open bool
---@return void
function XDlcCSharpFuncs:OpenTheatre6DiceEnemy(type, open)
end

---@desc 设置补偿幅度
---@param type int 补偿类型
---@param diceDelta int 补偿幅度
---@return void
function XDlcCSharpFuncs:SetTheatre6DiceDelta(type, diceDelta)
end

---@desc 肉鸽6更新技能UI
---@param npcUUID int 角色UUID
---@param nowSkillId int 当前技能ID
---@param nextSkillId int 下个技能ID
---@param skillType int 本次释放的技能类型(ETheatre6SkillType)，决定UI动效
---@return void
function XDlcCSharpFuncs:Theatre6UpdateSkillUI(npcUUID, nowSkillId, nextSkillId, skillType)
end

---@desc 肉鸽6开关连击数UI
---@param npcUUID int 角色UUID
---@param enable bool 是否开启
---@return void
function XDlcCSharpFuncs:Theatre6SwitchComboCountUI(npcUUID, enable)
end

---@desc 肉鸽6更新连击数UI
---@param npcUUID int 角色UUID
---@return void
function XDlcCSharpFuncs:Theatre6UpdateComboCountUI(npcUUID)
end

---@desc 肉鸽6更新出手方UI
---@param npcUUID int
---@param assetName string 默认值:null 资源名，默认null，使用肉鸽6配置的出手方资源。
---@return void
function XDlcCSharpFuncs:Theatre6UpdateHandSideUI(npcUUID, assetName)
end

---@desc 肉鸽6切换UI阶段
---@param stage XGameplayTheatre6.ETheatre6UiStage
---@return void
function XDlcCSharpFuncs:Theatre6SwitchUiStage(stage)
end

---@desc 打开肉鸽6倒计时UI
---@param seconds int
---@return void
function XDlcCSharpFuncs:Theatre6CountDownMessageTip(seconds)
end

---@desc 打开肉鸽6计时器
---@param active bool
---@param offset int
---@return void
function XDlcCSharpFuncs:Theatre6SetTimerTipsActive(active, offset)
end

---@desc 肉鸽6添加角色运行超算
---@param npcUUID int 角色UUID
---@param value double 添加量
---@return void
function XDlcCSharpFuncs:Theatre6AddNpcRuntimeOverClock(npcUUID, value)
end

---@desc 肉鸽6获取角色运行超算
---@param npcUUID int
---@return int
function XDlcCSharpFuncs:Theatre6GetNpcRuntimeOverClock(npcUUID)
end

---@desc 肉鸽6消耗角色运行超算
---@param npcUUID int 角色UUID
---@param value double 消耗量
---@return bool
function XDlcCSharpFuncs:Theatre6CastNpcRuntimeOverClock(npcUUID, value)
end

---@desc 肉鸽6给角色添加眩晕状态
---@param npcUUID int 角色UUID
---@param time float 眩晕时间
---@return void
function XDlcCSharpFuncs:Theatre6AddNpcStun(npcUUID, time)
end

---@desc 肉鸽6检查角色是否眩晕
---@param npcUUID int 角色UUID
---@return bool
function XDlcCSharpFuncs:Theatre6CheckNpcStun(npcUUID)
end

---@desc 肉鸽6改变角色体力值
---@param npcUUID int 角色UUID
---@param value double 体力值变化量 带符号
---@param permyriad double 默认值:0 体力值变化万分比，带符号；默认0，仅应用固定变化量。
---@return void
function XDlcCSharpFuncs:Theatre6ChangeStaminaValue(npcUUID, value, permyriad)
end

---@desc 添加技能使用次数记录
---@param npcUUID int
---@param skillId int
---@return void
function XDlcCSharpFuncs:Theatre6AddSkillCastCount(npcUUID, skillId)
end

---@desc 肉鸽6添加技能体力伤害记录
---@param npcUUID int
---@param skillId int
---@param dmgValue double
---@return void
function XDlcCSharpFuncs:Theatre6AddSkillEnergyDmg(npcUUID, skillId, dmgValue)
end

---@desc 肉鸽6添加Buff体力伤害记录
---@param npcUUID int
---@param buffTag int
---@param dmgValue double
---@return void
function XDlcCSharpFuncs:Theatre6AddDebuffEnergyDmg(npcUUID, buffTag, dmgValue)
end

---@desc 肉鸽6漂字
---@param npcUUID int 伤害来源UUID
---@param targetUUID int 目标伤害UUID
---@param rollId int 漂字ID
---@param partId int 目标骨骼ID
---@return void
function XDlcCSharpFuncs:Theatre6PopDamage(npcUUID, targetUUID, rollId, partId)
end

---@desc 肉鸽6获取通过MagicId获取技能Id
---@param magicId int
---@param lv int 等级，buff里通过GetBuffLevel获得
---@return int
function XDlcCSharpFuncs:Theatre6GetSkillIdByMagicId(magicId, lv)
end

---@desc 肉鸽6添加技能
---@param npcUUID int
---@param skillId int 肉鸽6技能配表Id
---@return void
function XDlcCSharpFuncs:Theatre6AddSkill(npcUUID, skillId)
end

---@desc 通过comboList中配置的acionId来获取技能Id
---@param npcUUID int
---@param actionId int
---@return int
function XDlcCSharpFuncs:Theatre6GetSkillByAction(npcUUID, actionId)
end

---@desc 肉鸽6 技能UI销毁动效
---@param npcUUID int npcUUID
---@param playAnimation bool 默认值:true 是否播放破碎动效
---@return void
function XDlcCSharpFuncs:Theatre6BrokenSkill(npcUUID, playAnimation)
end

---@desc 肉鸽6 界面整体动效
---@param active bool npcUUID
---@return void
function XDlcCSharpFuncs:Theatre6UIShowAnimation(active)
end

---@desc 肉鸽6 播放San特效
---@param npcUUID int npcUUID
---@return void
function XDlcCSharpFuncs:Theatre6PlaySanEffect(npcUUID)
end

---@desc 获取肉鸽6局内常量配置
---@return XConfig # 局内常量配置表
function XDlcCSharpFuncs:Theatre6GetConfig()
end

---@desc 获取肉鸽6当前对局
---@return int # 当前对句数
function XDlcCSharpFuncs:Theatre6GetRound()
end

---@desc 肉鸽6 环境显示
---@param uuID int 角色UUID
---@param buffId int 环境BuffID
---@return void
function XDlcCSharpFuncs:Theatre6EnvironmentShow(uuID, buffId)
end

---@desc 肉鸽6 PVP设置环境触发效果存值
---@param uuID int
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetTheatre6BuffActionValue(uuID, key, value)
end

---@desc 肉鸽6 PVP获取环境触发效果存值
---@param uuID int 角色UUID
---@param key int Key
---@return int
function XDlcCSharpFuncs:GetTheatre6BuffActionValue(uuID, key)
end

---@desc 肉鸽6 PVE战斗内数据存值
---@param uuID int 角色UUID
---@param key int
---@param value int
---@return void
function XDlcCSharpFuncs:SetTheatre6FightActionValue(uuID, key, value)
end

---@desc 获取SelfPlayer特殊奖励状态
---@return bool # 是否第三场特殊加场
function XDlcCSharpFuncs:GetTheatre6SpWinState()
end

---@desc 获取肉鸽6胜负结果
---@param uuid int 角色UUID
---@param round int 第几局
---@return bool
function XDlcCSharpFuncs:GetTheatre6WinResult(uuid, round)
end

---@desc 进入空战。
---@param subMode ENpcFlySubMode 空战子模式，Fly 为飞行，Hover 为悬停。
---@param controlMask EFlyCombatControlMask 空战控制掩码，Move、Attack、Dodge、Collision 独立控制，None 全部关闭。
---@return void
function XDlcCSharpFuncs:OpenFlyCombat(subMode, controlMask)
end

---@desc 设置空战控制开关。
---@param control EFlyCombatControlMask 空战控制掩码，可组合 Move、Attack、Dodge、Collision。
---@param open bool 是否开启。
---@return void
function XDlcCSharpFuncs:SetFlyCombatControl(control, open)
end

---@desc 开关当前玩家沿 NPC 当前朝向的空战移动，独立于横截面 Move 控制，进入空战后调用。
---@param open bool 是否开启；速度通过 SetFlyCombatParam 的 ForwardMoveSpeed 设置，正数前进，负数后退，单位米/秒。
---@return void
function XDlcCSharpFuncs:SetFlyCombatForwardMove(open)
end

---@desc 控制当前玩家回到空战横截面中心；进入空战后调用，不影响前后移动开关。
---@param open bool true 开始一次回中，false 取消回中并保留当前偏移；速度使用 OffsetReturnSpeed。
---@return void
function XDlcCSharpFuncs:ReturnFlyCombatLocalOffsetToCenter(open)
end

---@desc 退出空战。
---@return void
function XDlcCSharpFuncs:CloseFlyCombat()
end

---@desc 增量设置空战参数，仅更新参数表中存在的字段。
---@param table XNpcFlyCombatModeParam 待更新的空战参数。
---@return void
function XDlcCSharpFuncs:SetFlyCombatParam(table)
end

---@desc 获取完整的空战参数快照。
---@return XNpcFlyCombatModeParam # 完整的空战参数快照。
function XDlcCSharpFuncs:GetFlyCombatParam()
end

---@desc 打开空战瞄准
---@param offsetX float 默认值:float.MinValue
---@param offsetY float 默认值:float.MinValue
---@param minDistance float 默认值:-1f
---@param maxDistance float 默认值:-1f
---@param smoothTime float 默认值:-1f
---@param scale float 默认值:1f
---@return void
function XDlcCSharpFuncs:OpenFlyCombatAim(offsetX, offsetY, minDistance, maxDistance, smoothTime, scale)
end

---@desc 关闭空战瞄准
---@return void
function XDlcCSharpFuncs:CloseFlyCombatAim()
end

---@desc 判断空战锁定列表是否为空
---@return bool
function XDlcCSharpFuncs:IsFlyCombatAimListEmpty()
end

---@desc 获取空战锁定列表中的所有目标UUID
---@return List<int>
function XDlcCSharpFuncs:GetFlyCombatAimUUIDList()
end

---@desc 判断目标UUID是否被锁定
---@param uuid int
---@return bool
function XDlcCSharpFuncs:IsFlyCombatAimed(uuid)
end

---@desc 尝试移除目标UUID的锁定
---@param uuid int
---@return bool
function XDlcCSharpFuncs:TryRemoveFlyCombatAim(uuid)
end

---@desc 尝试清除所有空战锁定
---@return bool
function XDlcCSharpFuncs:TryClearFlyCombatAims()
end

---@desc 开关超qte状态
---@param npcUUID int npc的UUID
---@param newState EHaru2SuperQteState 目标状态
---@return bool # 切换是否成功
function XDlcCSharpFuncs:Haru2SetSuperQteState(npcUUID, newState)
end

---@desc 获取当前超QTE状态
---@return int
function XDlcCSharpFuncs:Haru2GetSuperQteState()
end

---@desc 检查能否启动破韧合击
---@param keyId ENpcOperationKey
---@return bool
function XDlcCSharpFuncs:Haru2CheckCanCastPBTeamAtk(keyId)
end

---@desc 检查能否启动 PT 合击
---@param keyId ENpcOperationKey
---@return bool
function XDlcCSharpFuncs:Haru2CheckCanCastPTTeamAtk(keyId)
end

---@desc 启动破韧合击
---@param keyId ENpcOperationKey
---@param searchTargetId long
---@return void
function XDlcCSharpFuncs:Haru2CastPBTeamAtk(keyId, searchTargetId)
end

---@desc 启动PT合击
---@param keyId ENpcOperationKey
---@param searchTargetId long
---@return void
function XDlcCSharpFuncs:Haru2CastPTTeamAtk(keyId, searchTargetId)
end

---@desc 获取当前破韧攻击状态
---@return int
function XDlcCSharpFuncs:Haru2GetPBAtkState()
end

---@desc 更改破韧攻击状态
---@param state EHaru2PBState
---@return bool
function XDlcCSharpFuncs:Haru2SetPBAtkState(state)
end

---@desc 开启破韧追击QTE换人面板
---@return void
function XDlcCSharpFuncs:Haru2ShowPBQtePanel()
end

---@desc 启动破韧追击状态角色侧倒计时（为待定点12预留）
---@desc 破韧合击期间要将角色侧倒计时锁定为最低1点
---@return void
function XDlcCSharpFuncs:Haru2StartPBQteCountDown()
end

---@desc 重置破韧追击倒计时。
---@desc 由破韧追击技能释放时调用，重新开始本次追击的倒计时。
---@return void
function XDlcCSharpFuncs:Haru2ResetPBQteCountDown()
end

---@desc 开启破韧合击换人面板
---@return void
function XDlcCSharpFuncs:Haru2ShowPBTeamAtkPanel()
end

---@desc 获取当前破韧追击阶段数
---@return int
function XDlcCSharpFuncs:Haru2GetPBQteStage()
end

---@desc 增加破韧追击阶段数
---@return void
function XDlcCSharpFuncs:Haru2IncreasePBQteStage()
end

---@desc 暂停破韧追击状态倒计时（为待定点12预留）
---@return void
function XDlcCSharpFuncs:Haru2PausePBQteCountDown()
end

---@desc 恢复破韧追击状态倒计时（为待定点12预留）
---@return void
function XDlcCSharpFuncs:Haru2ResumePBQteCountDown()
end

---@desc 获取当前PT状态
---@return int
function XDlcCSharpFuncs:Haru2GetPTState()
end

---@desc 更改PT状态
---@param state EHaru2PTState 目标PT状态
---@return bool # 切换是否成功
function XDlcCSharpFuncs:Haru2SetPTState(state)
end

---@desc 显示PT启动按钮
---@return void
function XDlcCSharpFuncs:Haru2ShowPTStartPanel()
end

---@desc 显示PT超Combo换人面板
---@return void
function XDlcCSharpFuncs:Haru2ShowPTQtePanel()
end

---@desc 启动PT能量衰减
---@return void
function XDlcCSharpFuncs:Haru2StartPtCountDown()
end

---@desc 暂停PT能量衰减
---@return void
function XDlcCSharpFuncs:Haru2PausePtCountDown()
end

---@desc 恢复PT能量衰减
---@return void
function XDlcCSharpFuncs:Haru2ResumePtCountDown()
end

---@desc 获取当前PT超Combo阶段数
---@return int
function XDlcCSharpFuncs:Haru2GetPTComboStage()
end

---@desc 增加PT超Combo阶段数，达到最大值后重置
---@return void
function XDlcCSharpFuncs:Haru2IncreasePTComboStage()
end

---@desc 获取当前PT能量
---@return int
function XDlcCSharpFuncs:Haru2GetPTEnergy()
end

---@desc 获取PT能量上限
---@return int
function XDlcCSharpFuncs:Haru2GetPTMaxEnergy()
end

---@desc 显示/刷新PT评分面板。评分值与阶段计时由 XPlayerPtRateComponent 自持，面板开启时机由策划脚本调用本接口决定。
---@return void
function XDlcCSharpFuncs:Haru2ShowPTRank()
end

---@desc 当前是否可进入PT合击预备，要求评分达到表配置等级且本次PT未释放过合击。
---@return bool
function XDlcCSharpFuncs:Haru2CanEnterPTTeamAtkPrepare()
end

---@desc 获取PT超Combo换人打断优先级（配置：PowerTimeComboAtkSwitchInterruptPriority）。
---@desc 脚本可在释放PT换人登场动作前用 SetActionPriority 覆盖动作打断优先级。
---@return int
function XDlcCSharpFuncs:Haru2GetPTComboSwitchInterruptPriority()
end

---@desc 获取PT合击换人打断优先级（配置：PowerTimeTeamAtkSwitchInterruptPriority）。
---@return int
function XDlcCSharpFuncs:Haru2GetPTTeamAtkSwitchInterruptPriority()
end

---@desc 获取普通换人打断优先级（配置：NormalSwitchInterruptPriority）。
---@return int
function XDlcCSharpFuncs:Haru2GetNormalSwitchInterruptPriority()
end

---@desc 获取Haru2 FullChain触发所需最低PT评分等级。
---@return int
function XDlcCSharpFuncs:Haru2GetFullChainMinPTRank()
end

---@desc 获取2.0的常量配置表。
---@desc 获取后通过 GetFloat/GetInt 等接口获取特定的常量值。
---@return XConfig
function XDlcCSharpFuncs:Haru2GetConst()
end

---@desc 判断指定刷怪器指定波次内匹配 QueryTag 的怪物是否全部存活（无匹配怪物时返回 false）
---@param spawnerPlaceId int 刷怪器 SceneObject 的 PlaceId
---@param waveNumber int 波次，从 1 开始
---@param queryTag int 查询Tag
---@return bool
function XDlcCSharpFuncs:GetMobSpawnerWaveNpcsAllAlive(spawnerPlaceId, waveNumber, queryTag)
end

---@desc 设置指定刷怪器的状态
---@param spawnerPlaceId int 刷怪器 SceneObject 的 PlaceId
---@param state int 目标状态，取值见 EMobSpawnerState
---@return bool
function XDlcCSharpFuncs:SetMobSpawnerState(spawnerPlaceId, state)
end

---@desc 设置目标NPC的伤害和治疗属性来源，仅影响结算取值，不修改目标自身属性
---@param sourceNpcUUID int 参考NPC
---@param targetNpcUUID int 目标NPC
---@param active bool 开启或关闭
---@return bool # 是否设置成功
function XDlcCSharpFuncs:DoSetDamageAttribSource(sourceNpcUUID, targetNpcUUID, active)
end

---@desc 设置NPC的技能转向世界坐标，供动态转向事件的Position模式读取
---@param npcUUID int 目标Npc的UUID
---@param position Vector3 坐标
---@return bool
function XDlcCSharpFuncs:DoSetSkillTurnPosition(npcUUID, position)
end

---@desc 将Npc表现模型替换为低模；未配置低模时播放替代特效，仅客户端生效。
---@param npcUUID int 目标Npc的UUID
---@param effectName string 未配置低模时播放的特效名
---@param effectTime float 特效时长；大于等于9999时随Npc生命周期，小于等于0时使用特效默认时长
---@return bool
function XDlcCSharpFuncs:DoReplaceNpcLowModel(npcUUID, effectName, effectTime)
end

---@desc 获取连锁Npc列表
---@param refNpcUUID int 参照Npc的UUID，必须属于当前脚本关卡
---@param campValue int 阵营类型，0不限制
---@param deg float 相对参照Npc正面的扇形角度（0~180度），小于等于0不限制
---@param existBuffKinds List<int> 筛选包含Buff类型
---@param noneBuffKinds List<int> 筛选不含Buff类型
---@param maxCount int 存入Npc最大数量，不含参照Npc
---@param maxDistance float 默认值:0 相对参照Npc的最大距离，小于等于0不限制
---@return LuaTable # 连锁Npc的UUID列表
function XDlcCSharpFuncs:DoGetChainNpcList(refNpcUUID, campValue, deg, existBuffKinds, noneBuffKinds, maxCount, maxDistance)
end

---@desc 设置目标 NPC 所属的 AI 群组，切组时由组件归还原群组的 Token。
---@param targetNpcUUID int 目标 NPC 的 UUID
---@param clusterId int 目标群组 ID
---@return void
function XDlcCSharpFuncs:SetClusterId(targetNpcUUID, clusterId)
end

---@desc 设置目标 NPC 的原始自定义权重，保留其他权重参数及已启用的等待计时。
---@param targetNpcUUID int 目标 NPC 的 UUID
---@param customWeight float 原始自定义权重，允许正负值，计算时限制在自身配置的范围内
---@return void
function XDlcCSharpFuncs:SetClusterCustomWeight(targetNpcUUID, customWeight)
end

---@desc 设置目标 NPC 的自定义权重原始上下限，由组件通知群组刷新缩放比例。
---@param targetNpcUUID int 目标 NPC 的 UUID
---@param minWeight float 原始自定义权重下限，必须小于 0
---@param maxWeight float 原始自定义权重上限，必须大于 0
---@return void
function XDlcCSharpFuncs:SetClusterCustomWeightLimit(targetNpcUUID, minWeight, maxWeight)
end

---@desc 设置目标 NPC 的原始技能权重上限，由组件通知群组刷新缩放比例。
---@param targetNpcUUID int 目标 NPC 的 UUID
---@param skillWeightUpper float 原始技能权重上限，必须大于 0
---@return void
function XDlcCSharpFuncs:SetClusterSkillWeightUpper(targetNpcUUID, skillWeightUpper)
end

---@desc 设置目标 NPC 的等待权重原始上下限，由组件限制累计值并通知群组刷新缩放比例。
---@param targetNpcUUID int 目标 NPC 的 UUID
---@param minWeight float 原始等待权重下限，必须小于 0
---@param maxWeight float 原始等待权重上限，必须大于 0
---@return void
function XDlcCSharpFuncs:SetClusterWaitingWeightLimit(targetNpcUUID, minWeight, maxWeight)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param attribId int
---@return void
function XDlcCSharpFuncs:RegisterNpcEnergyChangeEventByAttribOptimise(npcUUID, attribId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param attribId int
---@return void
function XDlcCSharpFuncs:UnregisterNpcEnergyChangeEventByAttribOptimise(npcUUID, attribId)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param pointX float
---@param pointY float
---@param pointZ float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:TransformPointByActorOptimise(uuid, pointX, pointY, pointZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param pointX float
---@param pointY float
---@param pointZ float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:InverseTransformPointByActorOptimise(uuid, pointX, pointY, pointZ)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param scriptType int
---@param levelId int
---@return ILuaFightScript
function XDlcCSharpFuncs:GetLevelScriptObjectOptimise(scriptType, levelId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param scriptType int
---@param actorId int
---@param scriptId int
---@return ILuaFightScript
function XDlcCSharpFuncs:GetActorScriptObjectOptimise(scriptType, actorId, scriptId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@param value int
---@return void
function XDlcCSharpFuncs:SetAIIntOptimise(npcUUID, board, index, value)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return int
function XDlcCSharpFuncs:GetAIIntOptimise(npcUUID, board, index)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@param value bool
---@return void
function XDlcCSharpFuncs:SetAIBoolOptimise(npcUUID, board, index, value)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return bool
function XDlcCSharpFuncs:GetAIBoolOptimise(npcUUID, board, index)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@param value float
---@return void
function XDlcCSharpFuncs:SetAIFloatOptimise(npcUUID, board, index, value)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return float
function XDlcCSharpFuncs:GetAIFloatOptimise(npcUUID, board, index)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param board byte
---@param index int
---@param valueX float
---@param valueY float
---@param valueZ float
---@return void
function XDlcCSharpFuncs:SetAIVector3Optimise(npcUUID, board, index, valueX, valueY, valueZ)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetAIVector3Optimise(npcUUID, board, index)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@param targetNpcUUID int
---@param partId int
---@return void
function XDlcCSharpFuncs:SetAITargetNpcOptimise(npcUUID, board, index, targetNpcUUID, partId)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param board byte
---@param index int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return void
function XDlcCSharpFuncs:SetAITargetPositionOptimise(npcUUID, board, index, positionX, positionY, positionZ)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return int
function XDlcCSharpFuncs:GetAITargetTypeOptimise(npcUUID, board, index)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return int
function XDlcCSharpFuncs:GetAITargetNpcOptimise(npcUUID, board, index)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return int
function XDlcCSharpFuncs:GetAITargetPartIdOptimise(npcUUID, board, index)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param board byte
---@param index int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetAITargetPositionOptimise(npcUUID, board, index)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param templateId int
---@param camp int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@param skipBornState bool 默认值:false
---@param shouldControlResLoading bool 默认值:true
---@return int
function XDlcCSharpFuncs:GenerateNpcOptimise(templateId, camp, positionX, positionY, positionZ, rotationX, rotationY, rotationZ, skipBornState, shouldControlResLoading)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param parentUUID int
---@param templateId int
---@param camp int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@param skipBornState bool 默认值:false
---@return int
function XDlcCSharpFuncs:GenerateNpcForParentOptimise(parentUUID, templateId, camp, positionX, positionY, positionZ, rotationX, rotationY, rotationZ, skipBornState)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param lookPositionX float
---@param lookPositionY float
---@param lookPositionZ float
---@return void
function XDlcCSharpFuncs:NpcStartMoveOptimise(npcId, lookPositionX, lookPositionY, lookPositionZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param destinationX float
---@param destinationY float
---@param destinationZ float
---@param moveType int
---@return void
function XDlcCSharpFuncs:NpcMoveToOptimise(npcUUID, destinationX, destinationY, destinationZ, moveType)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param routeId int
---@param moveType int
---@return void
function XDlcCSharpFuncs:NpcMoveByRouteOptimise(npcUUID, routeId, moveType)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param moveType int 默认值:1
---@return void
function XDlcCSharpFuncs:NpcNavigateToOptimise(npcUUID, positionX, positionY, positionZ, moveType)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param resetNpcState bool 默认值:false
---@return void
function XDlcCSharpFuncs:SetNpcPositionOptimise(npcId, positionX, positionY, positionZ, resetNpcState)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@return void
function XDlcCSharpFuncs:SetNpcRotationOptimise(npcId, rotationX, rotationY, rotationZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@param resetNpcState bool 默认值:false
---@return void
function XDlcCSharpFuncs:SetNpcPosAndRotOptimise(npcId, positionX, positionY, positionZ, rotationX, rotationY, rotationZ, resetNpcState)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return void
function XDlcCSharpFuncs:SetNpcFaceToPositionOptimise(npcId, positionX, positionY, positionZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posX float
---@param posY float
---@param posZ float
---@param angle float
---@return bool
function XDlcCSharpFuncs:CheckNpcToPosInAngleOptimise(npcUUID, posX, posY, posZ, angle)
end

---@desc 使用基本值类型输出结构体返回值。
---@param npcId int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcPositionOptimise(npcId)
end

---@desc 使用基本值类型输出结构体返回值。
---@param npcUUID int
---@param partId int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcPartBonePositionOptimise(npcUUID, partId)
end

---@desc 使用基本值类型输出结构体返回值。
---@param npcId int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcRotationOptimise(npcId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcId int
---@param camp int
---@return void
function XDlcCSharpFuncs:SetNpcCampOptimise(npcId, camp)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcId int
---@param attribType int
---@return void
function XDlcCSharpFuncs:SetHaru2PortraitHeavyEnergyAttributeOptimise(npcId, attribType)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcId int
---@param operationKey int
---@param replaceState int
---@param skillId int
---@param iconUrl string
---@param remainTime float
---@return void
function XDlcCSharpFuncs:SetHaru2MainLineSkillReplaceStateOptimise(npcId, operationKey, replaceState, skillId, iconUrl, remainTime)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param vectorX float
---@param vectorY float
---@param vectorZ float
---@return bool
function XDlcCSharpFuncs:MoveNpcOptimise(uuid, vectorX, vectorY, vectorZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param offsetX float
---@param offsetY float
---@param offsetZ float
---@return void
function XDlcCSharpFuncs:SetNpcRLPositionOffsetOptimise(uuid, offsetX, offsetY, offsetZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posX float
---@param posY float
---@param posZ float
---@param animName string 默认值:null
---@param onlyOnceAnim bool 默认值:false
---@return void
function XDlcCSharpFuncs:TurnPosOptimise(npcUUID, posX, posY, posZ, animName, onlyOnceAnim)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param type int
---@param isOn bool
---@return void
function XDlcCSharpFuncs:SetSwitchTypeOptimise(type, isOn)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUuid int
---@param state int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return bool
function XDlcCSharpFuncs:ChangeCharStayStateOptimise(npcUuid, state, positionX, positionY, positionZ)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param keyId int
---@return LuaTable
function XDlcCSharpFuncs:StartSwitchCharOptimise(keyId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param mode int
---@param setDefault bool 默认值:false
---@return bool
function XDlcCSharpFuncs:SetCharSwitchModeOptimise(mode, setDefault)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param posX float
---@param posY float
---@param posZ float
---@param rayDist float
---@return bool
---@return float dist
function XDlcCSharpFuncs:GetGroundDistOptimise(posX, posY, posZ, rayDist)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param startPosX float
---@param startPosY float
---@param startPosZ float
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@param targetNpcUUID int
---@param rayDist float
---@param needRetreat bool
---@return bool
---@return float posX
---@return float posY
---@return float posZ
function XDlcCSharpFuncs:FixGroundPosByNpcOptimise(startPosX, startPosY, startPosZ, targetPosX, targetPosY, targetPosZ, targetNpcUUID, rayDist, needRetreat)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param startPosX float
---@param startPosY float
---@param startPosZ float
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@param targetNpcUUID int
---@param minHeight float
---@return bool
---@return float posX
---@return float posY
---@return float posZ
function XDlcCSharpFuncs:FixAirPosByNpcOptimise(startPosX, startPosY, startPosZ, targetPosX, targetPosY, targetPosZ, targetNpcUUID, minHeight)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param keyId int
---@return int
function XDlcCSharpFuncs:GetCharByKeyOptimise(keyId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUuid int
---@param type int
---@param isInAir bool
---@return List<XTableSwitchInSkillConfig>
function XDlcCSharpFuncs:GetSuperQteCfgOptimise(npcUuid, type, isInAir)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@param cb Action
---@return void
function XDlcCSharpFuncs:TeleportWithBlackUiOptimise(npcId, positionX, positionY, positionZ, rotationX, rotationY, rotationZ, cb)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param eulerX float
---@param eulerY float
---@param eulerZ float
---@param distance float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcOffsetPositionOptimise(uuid, positionX, positionY, positionZ, eulerX, eulerY, eulerZ, distance)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param eulerOffsetX float
---@param eulerOffsetY float
---@param eulerOffsetZ float
---@param isOnlyY bool
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcOffsetRotationOptimise(uuid, positionX, positionY, positionZ, eulerOffsetX, eulerOffsetY, eulerOffsetZ, isOnlyY)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param eulerX float
---@param eulerY float
---@param eulerZ float
---@param distance float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcOffsetOptimise(uuid, positionX, positionY, positionZ, eulerX, eulerY, eulerZ, distance)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param eulerX float
---@param eulerY float
---@param eulerZ float
---@param distance float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcOffsetPositionByFacingOptimise(uuid, eulerX, eulerY, eulerZ, distance)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param pointInWorldSpaceX float
---@param pointInWorldSpaceY float
---@param pointInWorldSpaceZ float
---@param targetNpcUUID int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetLocalPosInNpcLocalSpaceOptimise(pointInWorldSpaceX, pointInWorldSpaceY, pointInWorldSpaceZ, targetNpcUUID)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return void
function XDlcCSharpFuncs:MoveToPositionOptimise(uuid, positionX, positionY, positionZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return void
function XDlcCSharpFuncs:LookAtPositionImmediatelyOptimise(uuid, positionX, positionY, positionZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param fromX float
---@param fromY float
---@param fromZ float
---@param toX float
---@param toY float
---@param toZ float
---@param effectName string
---@param launcherNpcUUID int
---@param updateAlways bool
---@return int
function XDlcCSharpFuncs:AddPosLinkOptimise(fromX, fromY, fromZ, toX, toY, toZ, effectName, launcherNpcUUID, updateAlways)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param uuid int
---@param attribType int
---@return int
function XDlcCSharpFuncs:GetNpcAttribValueOptimise(uuid, attribType)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param uuid int
---@param attribType int
---@return int
function XDlcCSharpFuncs:GetNpcAttribMaxValueOptimise(uuid, attribType)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param energyType int
---@return bool
function XDlcCSharpFuncs:CanFillEnergyWithDroppedFightRewardsOptimise(energyType)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param uuid int
---@param attribType int
---@param value int
---@param percent int
---@return void
function XDlcCSharpFuncs:AddNpcAttribAdditiveOptimise(uuid, attribType, value, percent)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param distance float
---@param ignoreY bool
---@return bool
function XDlcCSharpFuncs:CheckNpcPositionDistanceOptimise(uuid, positionX, positionY, positionZ, distance, ignoreY)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param ignoreY bool
---@return float
function XDlcCSharpFuncs:GetNpcToPositionDistanceOptimise(uuid, positionX, positionY, positionZ, ignoreY)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param value int
---@param type int
---@param priority int
---@return void
function XDlcCSharpFuncs:AddProtectorOptimise(value, type, priority)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posOffsetX float
---@param posOffsetY float
---@param posOffsetZ float
---@param rotOffsetX float
---@param rotOffsetY float
---@param rotOffsetZ float
---@param distance float
---@return bool
---@return float hitPosX
---@return float hitPosY
---@return float hitPosZ
function XDlcCSharpFuncs:CheckNpcRayCastStaticColliderOptimise(npcUUID, posOffsetX, posOffsetY, posOffsetZ, rotOffsetX, rotOffsetY, rotOffsetZ, distance)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posOffsetX float
---@param posOffsetY float
---@param posOffsetZ float
---@param rotOffsetX float
---@param rotOffsetY float
---@param rotOffsetZ float
---@param distance float
---@return bool
---@return float hitPosX
---@return float hitPosY
---@return float hitPosZ
function XDlcCSharpFuncs:CheckNpcRayCastObstacleOptimise(npcUUID, posOffsetX, posOffsetY, posOffsetZ, rotOffsetX, rotOffsetY, rotOffsetZ, distance)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posOffsetX float
---@param posOffsetY float
---@param posOffsetZ float
---@param rotOffsetX float
---@param rotOffsetY float
---@param rotOffsetZ float
---@param distance float
---@param radius float
---@return bool
function XDlcCSharpFuncs:CheckNpcSphereObstacleOptimise(npcUUID, posOffsetX, posOffsetY, posOffsetZ, rotOffsetX, rotOffsetY, rotOffsetZ, distance, radius)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posX float
---@param posY float
---@param posZ float
---@param rotX float
---@param rotY float
---@param rotZ float
---@param distance float
---@return bool
---@return float hitPosX
---@return float hitPosY
---@return float hitPosZ
function XDlcCSharpFuncs:CheckRayCastObstacleOptimise(npcUUID, posX, posY, posZ, rotX, rotY, rotZ, distance)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param posX float
---@param posY float
---@param posZ float
---@param radius float
---@return bool
function XDlcCSharpFuncs:CheckSphereObstacleOptimise(npcUUID, posX, posY, posZ, radius)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param animName string
---@param inTransitionDuration float
---@param outTransitionDuration float
---@param needTurn bool
---@param interactFacePosX float
---@param interactFacePosY float
---@param interactFacePosZ float
---@param onlyOnceAnim bool 默认值:false
---@return void
function XDlcCSharpFuncs:PlayNpcCustomPerformAnimOptimise(uuid, animName, inTransitionDuration, outTransitionDuration, needTurn, interactFacePosX, interactFacePosY, interactFacePosZ, onlyOnceAnim)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param groupId int
---@param activeMode byte
---@return void
function XDlcCSharpFuncs:PartConfigGroupOperateNpcOptimise(npcUUID, groupId, activeMode)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcPlaceId int
---@param lockJointName string
---@param posOffsetX float
---@param posOffsetY float
---@param posOffsetZ float
---@param isFollowMasterPlayer bool
---@param followTargetNpcPlaceId int 默认值:0
---@return void
function XDlcCSharpFuncs:SetNpcNodeLockFollowOptimise(npcPlaceId, lockJointName, posOffsetX, posOffsetY, posOffsetZ, isFollowMasterPlayer, followTargetNpcPlaceId)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@return void
function XDlcCSharpFuncs:DoNpcSitDownOptimise(npcUUID, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcPlaceId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@return void
function XDlcCSharpFuncs:DoNpcSitDownByPlaceIdOptimise(npcPlaceId, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param flag int
---@return bool
function XDlcCSharpFuncs:CheckNpcFlagOptimise(npcUUID, flag)
end

---@desc 使用基本值类型输出结构体返回值。
---@param uuid int
---@param stateId int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetEcologyConstructStateInitPosOptimise(uuid, stateId)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param rectX float
---@param rectY float
---@return void
function XDlcCSharpFuncs:SetInteractScreenAimRadiusOptimise(rectX, rectY)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param contextId int
---@param status int
---@return bool
function XDlcCSharpFuncs:SetStateTreeTaskContextOptimise(contextId, status)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param contextId int
---@param targetType int
---@param targetUUID int
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@param searchTargetUID long
---@return void
function XDlcCSharpFuncs:SetCastSkillByInputActionBeforeValueOptimise(contextId, targetType, targetUUID, targetPosX, targetPosY, targetPosZ, searchTargetUID)
end

---@desc 使用基本值类型输出结构体返回值。
---@param searchTargetUID long
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSearchTargetPositionOptimise(searchTargetUID)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param uuid int
---@param mode int
---@param searchConfigId int
---@return void
function XDlcCSharpFuncs:SwitchSearchModeOptimise(uuid, mode, searchConfigId)
end

---@desc 使用基本值类型输出结构体返回值。
---@param npcId int
---@param key int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetNpcNoteFloat3Optimise(npcId, key)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param key int
---@param valueX float
---@param valueY float
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat2ByServerOptimise(npcId, key, valueX, valueY)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param key int
---@param valueX float
---@param valueY float
---@param valueZ float
---@return void
function XDlcCSharpFuncs:SetNpcNoteFloat3ByServerOptimise(npcId, key, valueX, valueY, valueZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param domain int
---@param id int
---@param key int
---@param valueX float
---@param valueY float
---@return void
function XDlcCSharpFuncs:SetBBVector2Optimise(domain, id, key, valueX, valueY)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param domain int
---@param id int
---@param key int
---@return bool
---@return float resultX
---@return float resultY
function XDlcCSharpFuncs:TryGetBBVector2Optimise(domain, id, key)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param domain int
---@param id int
---@param key int
---@param valueX float
---@param valueY float
---@param valueZ float
---@return void
function XDlcCSharpFuncs:SetBBVector3Optimise(domain, id, key, valueX, valueY, valueZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param domain int
---@param id int
---@param key int
---@return bool
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:TryGetBBVector3Optimise(domain, id, key)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param launcherNpcUUID int
---@param launchId int
---@param missileId int
---@param launchPosX float
---@param launchPosY float
---@param launchPosZ float
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@param level int
---@return bool
---@return int missileUUID
function XDlcCSharpFuncs:LaunchMissileFromPosToPosOptimise(launcherNpcUUID, launchId, missileId, launchPosX, launchPosY, launchPosZ, targetPosX, targetPosY, targetPosZ, level)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param launcherNpcUUID int
---@param targetPosX float
---@param targetPosY float
---@param targetPosZ float
---@param launchId int
---@param missileId int
---@param level int
---@return bool
---@return int missileUUID
function XDlcCSharpFuncs:LaunchMissileFromNpcToPosOptimise(launcherNpcUUID, targetPosX, targetPosY, targetPosZ, launchId, missileId, level)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param missileUUID int
---@return bool
---@return float posX
---@return float posY
---@return float posZ
function XDlcCSharpFuncs:TryGetMissilePositionByUUIDOptimise(missileUUID)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param contextId int
---@param colliderResult int
---@param type int
---@return void
function XDlcCSharpFuncs:SetMissileCollideNpcContextOptimise(contextId, colliderResult, type)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param missileUUID int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return void
function XDlcCSharpFuncs:SetMissilePositionOptimise(missileUUID, positionX, positionY, positionZ)
end

---@desc 使用基本值类型输出结构体返回值。
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetCameraForwardDirOptimise()
end

---@desc 使用基本值类型参数调用结构体重载。
---@param positionX float
---@param positionY float
---@param positionZ float
---@param ignoreY bool
---@return float
function XDlcCSharpFuncs:GetCameraAngleFromPosOptimise(positionX, positionY, positionZ, ignoreY)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param resetAngleX bool
---@param rotYEulerOffset float
---@param isEndRotationOverride bool
---@param cameraViewType int
---@return void
function XDlcCSharpFuncs:ResetCameraOptimise(resetAngleX, rotYEulerOffset, isEndRotationOverride, cameraViewType)
end

---@desc 使用基本值类型输出结构体返回值。
---@param npc1UUID int
---@param npc2UUID int
---@return float angleOffset
---@return float resultX
---@return float resultY
function XDlcCSharpFuncs:GetCameraPosInfoOptimise(npc1UUID, npc2UUID)
end

---@desc 使用基本值类型输出结构体返回值。
---@param npc1UUID int
---@param unifiedTargetUUid long
---@return float angleOffset
---@return float resultX
---@return float resultY
function XDlcCSharpFuncs:GetCameraPosInfoBySearchTargetOptimise(npc1UUID, unifiedTargetUUid)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param length float
---@return bool
---@return float hitPosX
---@return float hitPosY
---@return float hitPosZ
function XDlcCSharpFuncs:CheckCameraRayCastColliderOptimise(length)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param nextLevelId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param inheritList List<int> 默认值:null
---@return void
function XDlcCSharpFuncs:SwitchLevelOptimise(nextLevelId, positionX, positionY, positionZ, inheritList)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param nextLevelId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@param inheritList List<int> 默认值:null
---@return void
function XDlcCSharpFuncs:SwitchLevelWitchRotOptimise(nextLevelId, positionX, positionY, positionZ, rotationX, rotationY, rotationZ, inheritList)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param nextLevelId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param inheritList List<int> 默认值:null
---@param inheritLevelBlackboard bool 默认值:false
---@return void
function XDlcCSharpFuncs:SwitchLevelForAllPlayersOptimise(nextLevelId, positionX, positionY, positionZ, inheritList, inheritLevelBlackboard)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param nextLevelId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@return void
function XDlcCSharpFuncs:RequestEnterInstLevelOptimise(nextLevelId, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
end

---@desc 使用基本值类型输出结构体返回值。
---@param id int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSpotOptimise(id)
end

---@desc 使用基本值类型输出结构体返回值。
---@param name string
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSpotByNameOptimise(name)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param uuid int
---@param touchType int
---@param shapeType int
---@param triggerName string
---@param localPositionX float
---@param localPositionY float
---@param localPositionZ float
---@param eulerAnglesX float
---@param eulerAnglesY float
---@param eulerAnglesZ float
---@param sizeX float
---@param sizeY float
---@param sizeZ float
---@param radius float
---@param height float
---@param direction int
---@param vertexList List<Vector3> 默认值:null
---@return int
function XDlcCSharpFuncs:CreateActorTriggerOptimise(uuid, touchType, shapeType, triggerName, localPositionX, localPositionY, localPositionZ, eulerAnglesX, eulerAnglesY, eulerAnglesZ, sizeX, sizeY, sizeZ, radius, height, direction, vertexList)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param skillActionId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return bool
function XDlcCSharpFuncs:CastActionToPositionOptimise(npcId, skillActionId, positionX, positionY, positionZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param skillActionId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param startTime float
---@param endTime float
---@return bool
function XDlcCSharpFuncs:CastActionToPositionExOptimise(npcId, skillActionId, positionX, positionY, positionZ, startTime, endTime)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcId int
---@param skillActionId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param startTime float
---@param endTime float
---@return bool
function XDlcCSharpFuncs:CastSkillActionToPositionNotCheckOptimise(npcId, skillActionId, positionX, positionY, positionZ, startTime, endTime)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param keyId int
---@return int
function XDlcCSharpFuncs:GetSkillGroupByOperationKeyOptimise(npcUUID, keyId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param buffTemplateId int
---@param value float
---@param valueType int
---@param valueRef int
---@return void
function XDlcCSharpFuncs:ChangeBuffTimeByTemplateIdOptimise(buffTemplateId, value, valueType, valueRef)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param buffTemplateId int
---@param value float
---@param valueType int
---@param valueRef int
---@return void
function XDlcCSharpFuncs:SetBuffTimeByTemplateIdOptimise(buffTemplateId, value, valueType, valueRef)
end

---@desc 使用基本值类型输出结构体返回值。
---@param placeId int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSceneObjectPositionByPlaceIdOptimise(placeId)
end

---@desc 使用基本值类型输出结构体返回值。
---@param placeId int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSceneObjectRotationByPlaceIdOptimise(placeId)
end

---@desc 使用基本值类型输出结构体返回值。
---@param uuid int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSceneObjectPositionOptimise(uuid)
end

---@desc 使用基本值类型输出结构体返回值。
---@param uuid int
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetSceneObjectRotationOptimise(uuid)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param sceneObjectPlaceId int
---@param nodeId int
---@return bool
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:TryGetSceneObjectMoveNodeOptimise(sceneObjectPlaceId, nodeId)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param sceneObjId int
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@return int
function XDlcCSharpFuncs:CreateSceneObjectOptimise(sceneObjId, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param dramaName string
---@param referencePosX float
---@param referencePosY float
---@param referencePosZ float
---@param referenceRotX float
---@param referenceRotY float
---@param referenceRotZ float
---@param combineKey int 默认值:0
---@return void
function XDlcCSharpFuncs:PlayDramaOptimise(dramaName, referencePosX, referencePosY, referencePosZ, referenceRotX, referenceRotY, referenceRotZ, combineKey)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param sceneObjectPlaceId int
---@param effectName string
---@param posOffsetX float
---@param posOffsetY float
---@param posOffsetZ float
---@param rotOffsetX float
---@param rotOffsetY float
---@param rotOffsetZ float
---@param scaleX float
---@param scaleY float
---@param scaleZ float
---@param partNames string[] 默认值:null
---@return void
function XDlcCSharpFuncs:BindSceneObjectEffectOptimise(sceneObjectPlaceId, effectName, posOffsetX, posOffsetY, posOffsetZ, rotOffsetX, rotOffsetY, rotOffsetZ, scaleX, scaleY, scaleZ, partNames)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcPlaceId int
---@param effectName string
---@param posOffsetX float
---@param posOffsetY float
---@param posOffsetZ float
---@param rotOffsetX float
---@param rotOffsetY float
---@param rotOffsetZ float
---@param scaleX float
---@param scaleY float
---@param scaleZ float
---@param partNames string[] 默认值:null
---@return void
function XDlcCSharpFuncs:BindNpcEffectOptimise(npcPlaceId, effectName, posOffsetX, posOffsetY, posOffsetZ, rotOffsetX, rotOffsetY, rotOffsetZ, scaleX, scaleY, scaleZ, partNames)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param effectName string
---@param positionX float
---@param positionY float
---@param positionZ float
---@param rotationX float
---@param rotationY float
---@param rotationZ float
---@return void
function XDlcCSharpFuncs:CreateCommonEffectOptimise(effectName, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@return bool
---@return float xyAxisX
---@return float xyAxisY
function XDlcCSharpFuncs:TryGetQueryStickAxisOptimise()
end

---@desc 使用基本值类型输出结构体返回值。
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:GetMoveInputOperationOptimise()
end

---@desc 使用基本值类型参数调用结构体重载。
---@return bool
---@return float xyAxisX
---@return float xyAxisY
function XDlcCSharpFuncs:TryGetQueryStickAxisWithoutCameraOptimise()
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param systemFunctionType int
---@param enable bool
---@return void
function XDlcCSharpFuncs:SetSystemFuncEntryEnableOptimise(systemFunctionType, enable)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param systemFunctionType int
---@param args List<object>
---@return void
function XDlcCSharpFuncs:ControlSystemFunctionOptimise(systemFunctionType, args)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param uuid int
---@param value int
---@param condition int
---@return bool
function XDlcCSharpFuncs:SetNpcBreakGaugeOptimise(uuid, value, condition)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param npcCvKind int
---@param actionId int
---@param syncType int
---@return void
function XDlcCSharpFuncs:PlayNpcCVOptimise(npcUUID, npcCvKind, actionId, syncType)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcCvKind int
---@param actionId int
---@param syncType int
---@return void
function XDlcCSharpFuncs:PlayLevelCVOptimise(npcCvKind, actionId, syncType)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param startPointX float
---@param startPointY float
---@param startPointZ float
---@param endPointX float
---@param endPointY float
---@param endPointZ float
---@param extentsX float
---@param extentsY float
---@param extentsZ float
---@return void
function XDlcCSharpFuncs:NavMeshAddOffMeshLinkOptimise(startPointX, startPointY, startPointZ, endPointX, endPointY, endPointZ, extentsX, extentsY, extentsZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param pointX float
---@param pointY float
---@param pointZ float
---@param extendsX float
---@param extendsY float
---@param extendsZ float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:FindNavMeshNearPointOptimise(pointX, pointY, pointZ, extendsX, extendsY, extendsZ)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param pointX float
---@param pointY float
---@param pointZ float
---@param rayHeightOffset float
---@param wallInset float
---@param extendsX float
---@param extendsY float
---@param extendsZ float
---@return float resultX
---@return float resultY
---@return float resultZ
function XDlcCSharpFuncs:FindReachableNavMeshNearPointOptimise(npcUUID, pointX, pointY, pointZ, rayHeightOffset, wallInset, extendsX, extendsY, extendsZ)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param stage int
---@return void
function XDlcCSharpFuncs:Theatre6SwitchUiStageOptimise(stage)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param subMode int
---@param controlMask int
---@return void
function XDlcCSharpFuncs:OpenFlyCombatOptimise(subMode, controlMask)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param control int
---@param open bool
---@return void
function XDlcCSharpFuncs:SetFlyCombatControlOptimise(control, open)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param npcUUID int
---@param newState int
---@return bool
function XDlcCSharpFuncs:Haru2SetSuperQteStateOptimise(npcUUID, newState)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param keyId int
---@return bool
function XDlcCSharpFuncs:Haru2CheckCanCastPBTeamAtkOptimise(keyId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param keyId int
---@return bool
function XDlcCSharpFuncs:Haru2CheckCanCastPTTeamAtkOptimise(keyId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param keyId int
---@param searchTargetId long
---@return void
function XDlcCSharpFuncs:Haru2CastPBTeamAtkOptimise(keyId, searchTargetId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param keyId int
---@param searchTargetId long
---@return void
function XDlcCSharpFuncs:Haru2CastPTTeamAtkOptimise(keyId, searchTargetId)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param state int
---@return bool
function XDlcCSharpFuncs:Haru2SetPBAtkStateOptimise(state)
end

---@desc 使用枚举底层值类型参数调用原方法。
---@param state int
---@return bool
function XDlcCSharpFuncs:Haru2SetPTStateOptimise(state)
end

---@desc 使用基本值类型参数调用结构体重载。
---@param npcUUID int
---@param positionX float
---@param positionY float
---@param positionZ float
---@return bool
function XDlcCSharpFuncs:DoSetSkillTurnPositionOptimise(npcUUID, positionX, positionY, positionZ)
end

---@desc 从指定来源按固定值直接获取战斗奖励
---@param launcherNpcUUID int 发起者 NPC 的 UUID，仅本地控制时生效
---@param sourceNpcUUID int 奖励来源 NPC 的 UUID，对应帧事件的目标
---@param value int 获取数额，须为非负整数
---@param independentOfRewardPool bool 默认值:false 是否独立于奖励池投放，不受余额限制且不扣减余额，默认 false
---@param dropBoneName string 默认值:null 奖励来源 NPC 的掉落起点骨骼，省略或无法获取时沿用原位置
---@return void
function XDlcCSharpFuncs:FightRewardTakeFixed(launcherNpcUUID, sourceNpcUUID, value, independentOfRewardPool, dropBoneName)
end

---@desc 从指定来源按初始总额比例直接获取战斗奖励
---@param launcherNpcUUID int 发起者 NPC 的 UUID，仅本地控制时生效
---@param sourceNpcUUID int 奖励来源 NPC 的 UUID，对应帧事件的目标
---@param percent float 初始总额比例，范围 0 到 1，最多支持四位小数
---@param independentOfRewardPool bool 默认值:false 是否独立于奖励池投放，不受余额限制且不扣减余额，默认 false
---@param dropBoneName string 默认值:null 奖励来源 NPC 的掉落起点骨骼，省略或无法获取时沿用原位置
---@return void
function XDlcCSharpFuncs:FightRewardTakePercent(launcherNpcUUID, sourceNpcUUID, percent, independentOfRewardPool, dropBoneName)
end

---@desc 从指定来源按初始总额比例掉落战斗奖励
---@param launcherNpcUUID int 发起者 NPC 的 UUID，仅本地控制时生效
---@param sourceNpcUUID int 奖励来源 NPC 的 UUID，对应帧事件的目标
---@param percent float 初始总额比例，范围 0 到 1，最多支持四位小数
---@param independentOfRewardPool bool 默认值:false 是否独立于奖励池投放，不受余额限制且不扣减余额，默认 false
---@param dropBoneName string 默认值:null 奖励来源 NPC 的掉落起点骨骼，省略或无法获取时沿用原位置
---@return void
function XDlcCSharpFuncs:FightRewardDropPercent(launcherNpcUUID, sourceNpcUUID, percent, independentOfRewardPool, dropBoneName)
end

---@desc 将已掉落的战斗奖励吸附到当前角色，仅客户端可用
---@param launcherNpcUUID int 发起者 NPC 的 UUID，仅本地控制时生效
---@param minDuration float 最近奖励的吸附耗时，单位秒，须为有限非负数
---@param maxDuration float 最远奖励的吸附耗时，单位秒，须为有限数且不小于最小耗时
---@return void
function XDlcCSharpFuncs:FightRewardAttract(launcherNpcUUID, minDuration, maxDuration)
end

---@desc 判断当前关卡已掉落且待拾取的战斗奖励是否足以充满当前角色的指定能量（仅客户端可用）
---@param energyType ENpcAttrib ENpcAttrib 能量属性类型
---@return bool # 奖励足以补满或能量已满时返回 true，无效能量类型、禁止获取战斗奖励或无当前角色时返回 false
function XDlcCSharpFuncs:CanFillEnergyWithDroppedFightRewards(energyType)
end

return XDlcCSharpFuncs;
