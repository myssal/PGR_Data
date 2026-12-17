--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032059 : XBuffBase
---@field _elapsed number 距离本轮生成已经过的Buff逻辑时间
---@field _enabled boolean 当前控制端是否允许继续生成
---@field _ownsState boolean 本实例是否接管了持有者的召唤计时黑板
local BuffScript = XDlcScriptManager.RegBuffScript(8032059, "XBuffScript8032059", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local sin = math.sin
local cos = math.cos
local sqrt = math.sqrt

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SUMMON_NPC_ID = 8039
local SPAWN_INTERVAL = 8
local CLOCK_EPSILON = 0.00001 -- 消除浮点累计使第8秒边界延后一帧的误差。
-- 100108二阶段地面区域90000004的中心；不同于另行指定的大雷电、黑洞位置。
local CENTER_X = 1683.29
local CENTER_Y = 507.5902
local CENTER_Z = 1696.40
-- 优先在35～40米外围环带选点；镜头仍覆盖时逐圈向外寻找，不在画面内强行生成。
local MIN_RADIUS = 35
local MAX_RADIUS = 40
-- 轰炸机从空中进入，沿用Char_8039既有的20米飞行高度，不对外围建筑做贴地射线。
local FLIGHT_HEIGHT = 20
local TWO_PI = math.pi * 2
local RAD_TO_DEG = 180 / math.pi
local SPAWN_SEARCH_DIRECTIONS = 16
local SPAWN_SEARCH_RINGS = 10
local SPAWN_ANGLE_STEP = TWO_PI / SPAWN_SEARCH_DIRECTIONS
local SPAWN_RADIUS_STEP = 20
-- 当前飞机模型根节点包围半径约23.49米；26米包围盒额外覆盖机身、机翼与出生帧余量。
local PLANE_BOUND_EXTENT = 26
local VIEWPORT_MARGIN = 0.05
local BB_DOMAIN = 1 -- XVarDomain.Npc
local ACTIVE_BUFF_KEY = 803205900
local ELAPSED_KEY = 803205901
local FLIGHT_GROUND_Y_KEY = 803205902 -- 供子Npc8039在创建期间读取的场地地面高度。

--------------------------------------------------------------------临时变量--------------------------------------------------------------------
-- C#接口按值读取Vector3，不持有此table；各次镜头判定顺序复用，不跨帧保存。
local _tempPosition = { x = 0, y = 0, z = 0 }

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function BuffScript:Ctor(proxy)
    self._elapsed = 0
    self._enabled = false
    self._ownsState = false
end

---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._enabled = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    -- 计时随持有者同步并存档；用Buff运行时UUID区分重进恢复与真正的新Buff。
    proxy:RegisterBBSync(BB_DOMAIN, npcUUID, ACTIVE_BUFF_KEY)
    proxy:RegisterBBSync(BB_DOMAIN, npcUUID, ELAPSED_KEY)
    local hasBuffUUID, buffUUID = proxy:TryGetBBInt(BB_DOMAIN, npcUUID, ACTIVE_BUFF_KEY)
    local hasElapsed, elapsed = proxy:TryGetBBFloat(BB_DOMAIN, npcUUID, ELAPSED_KEY)
    if isGainControl and hasBuffUUID and buffUUID == self._buffUUID and hasElapsed then
        self._elapsed = elapsed
    else
        self._elapsed = 0
        proxy:SetBBInt(BB_DOMAIN, npcUUID, ACTIVE_BUFF_KEY, self._buffUUID)
        proxy:SetBBFloat(BB_DOMAIN, npcUUID, ELAPSED_KEY, 0)
    end
    self._ownsState = true
    self._enabled = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if not self._enabled or dt <= 0 then
        return
    end
    local elapsed = self._elapsed + dt
    local shouldSpawn = elapsed + CLOCK_EPSILON >= SPAWN_INTERVAL
    if shouldSpawn then
        -- 卡帧只生成一架，不集中补发漏掉的多轮；保留当前周期余量。
        if elapsed < SPAWN_INTERVAL then
            elapsed = 0
        else
            elapsed = elapsed % SPAWN_INTERVAL
        end
    end
    self._elapsed = elapsed
    -- 使用Buff提供的dt，保持与其生命周期、时间缩放和暂停规则一致。
    -- 每帧原地更新基本值，交由VarComponent既有同步机制保存，不创建临时table。
    self._proxy:SetBBFloat(BB_DOMAIN, self._uuid, ELAPSED_KEY, elapsed)
    if shouldSpawn then
        self:SpawnPlane()
    end
end

---@return nil
function BuffScript:CancelControl()
    self._enabled = false
    -- 只暂停旧控制端，不清空已同步计时；新控制端从剩余时间继续。
    Base.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self._enabled = false
    if self._ownsState then
        self._ownsState = false
        local proxy = self._proxy
        local npcUUID = self._uuid
        if proxy:CheckNpc(npcUUID) then
            local hasBuffUUID, buffUUID = proxy:TryGetBBInt(BB_DOMAIN, npcUUID, ACTIVE_BUFF_KEY)
            if hasBuffUUID and buffUUID == self._buffUUID then
                proxy:SetBBInt(BB_DOMAIN, npcUUID, ACTIVE_BUFF_KEY, 0)
                proxy:SetBBFloat(BB_DOMAIN, npcUUID, ELAPSED_KEY, 0)
            end
        end
    end
    -- Buff结束只停止生成；已经生成的飞机沿用自己的状态树，随父Npc回收。
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:SpawnPlane()
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        self._enabled = false
        return
    end
    -- 对环形面积均匀取样：角度全周随机，半径平方均匀随机。
    local angle = proxy:RandomFloat(0, TWO_PI)
    local radius = sqrt(proxy:RandomFloat(MIN_RADIUS * MIN_RADIUS, MAX_RADIUS * MAX_RADIUS))
    local positionX = CENTER_X + sin(angle) * radius
    local positionY = CENTER_Y + FLIGHT_HEIGHT
    local positionZ = CENTER_Z + cos(angle) * radius
    if XMain.IsClient then
        local fight = proxy.Level.Fight
        local cameraManager = fight.CameraManager
        local camera = cameraManager and cameraManager.UnityCamera
        local rlManager = fight.RLManager
        if camera == nil or rlManager == nil then
            XLog.Error("[Buff_8032059] 关卡镜头未就绪，跳过本轮轰炸机生成，避免画面内出生", npcUUID)
            return
        end

        -- 实际输出镜头包含过场、锁敌与镜头混合；先转换渲染坐标，避免原点偏移造成误判。
        _tempPosition.x = CENTER_X
        _tempPosition.y = positionY
        _tempPosition.z = CENTER_Z
        local renderCenter = rlManager:GetRenderPos(_tempPosition)
        local renderCenterX = renderCenter.x
        local renderCenterY = renderCenter.y
        local renderCenterZ = renderCenter.z
        local spawnFound = false
        -- 沿用原来的两次随机取样；备用方向按固定步长遍历，不额外消耗战斗随机序列。
        for ringIndex = 0, SPAWN_SEARCH_RINGS - 1 do
            local candidateRadius = radius + ringIndex * SPAWN_RADIUS_STEP
            for directionIndex = 0, SPAWN_SEARCH_DIRECTIONS - 1 do
                local candidateAngle = angle + directionIndex * SPAWN_ANGLE_STEP
                local offsetX = sin(candidateAngle) * candidateRadius
                local offsetZ = cos(candidateAngle) * candidateRadius
                if self:IsSpawnOutsideCamera(camera, renderCenterX + offsetX, renderCenterY, renderCenterZ + offsetZ) then
                    positionX = CENTER_X + offsetX
                    positionZ = CENTER_Z + offsetZ
                    angle = candidateAngle
                    spawnFound = true
                    break
                end
            end
            if spawnFound then
                break
            end
        end
        if not spawnFound then
            XLog.Error("[Buff_8032059] 未找到包含整架飞机余量的镜头外出生点，跳过本轮生成", npcUUID)
            return
        end
    end
    -- 服务器没有本地镜头，保留原外围生成规则；客户端控制端只使用通过镜头检查的位置。
    local rotationY = (angle * RAD_TO_DEG + 180) % 360
    local camp = proxy:GetNpcCamp(npcUUID)
    -- 状态树在GenerateNpc返回前就可能释放技能；先发布地面基准，不能等拿到planeUUID后再补。
    -- 已生成飞机会缓存该值；此固定黑板随父Npc保留并回收，不受召唤Buff结束影响。
    proxy:RegisterBBSync(BB_DOMAIN, npcUUID, FLIGHT_GROUND_Y_KEY)
    proxy:SetBBFloat(BB_DOMAIN, npcUUID, FLIGHT_GROUND_Y_KEY, CENTER_Y)
    -- 只生成子Npc，不抢占8039已有的AI技能；继承持有者阵营和逻辑父子关系。
    local planeUUID = proxy:GenerateNpcForParentOptimise(npcUUID, SUMMON_NPC_ID, camp, positionX, positionY, positionZ, 0, rotationY, 0)
    if planeUUID == 0 then
        XLog.Error("[Buff_8032059] 外围轰炸机8039生成失败，请检查单位配置与资源", npcUUID, positionX, positionY, positionZ)
    end
end

---判定渲染坐标中的整架飞机包围盒是否位于同一画面边界外；不把建筑遮挡作为安全出生条件。
---@param camera UnityEngine.Camera
---@param positionX number
---@param positionY number
---@param positionZ number
---@return boolean
function BuffScript:IsSpawnOutsideCamera(camera, positionX, positionY, positionZ)
    local allBehind = true
    local allInFront = true
    local outsideLeft = true
    local outsideRight = true
    local outsideBottom = true
    local outsideTop = true
    for offsetX = -PLANE_BOUND_EXTENT, PLANE_BOUND_EXTENT, PLANE_BOUND_EXTENT * 2 do
        for offsetY = -PLANE_BOUND_EXTENT, PLANE_BOUND_EXTENT, PLANE_BOUND_EXTENT * 2 do
            for offsetZ = -PLANE_BOUND_EXTENT, PLANE_BOUND_EXTENT, PLANE_BOUND_EXTENT * 2 do
                _tempPosition.x = positionX + offsetX
                _tempPosition.y = positionY + offsetY
                _tempPosition.z = positionZ + offsetZ
                local viewport = camera:WorldToViewportPoint(_tempPosition)
                local viewportX = viewport.x
                local viewportY = viewport.y
                local viewportZ = viewport.z
                allBehind = allBehind and viewportZ <= 0
                allInFront = allInFront and viewportZ > 0
                outsideLeft = outsideLeft and viewportX < -VIEWPORT_MARGIN
                outsideRight = outsideRight and viewportX > 1 + VIEWPORT_MARGIN
                outsideBottom = outsideBottom and viewportY < -VIEWPORT_MARGIN
                outsideTop = outsideTop and viewportY > 1 + VIEWPORT_MARGIN
            end
        end
    end
    -- 跨越相机平面的盒子不使用投影边界结论，防止背面顶点的镜像投影产生假阴性。
    return allBehind or allInFront and (outsideLeft or outsideRight or outsideBottom or outsideTop)
end

return BuffScript
