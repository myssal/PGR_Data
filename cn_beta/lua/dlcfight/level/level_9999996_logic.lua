---7.0 空战玩法关卡
---@class XLevel9999996 : XDlcScript
local XLevel9999996 = XDlcScriptManager.RegLevelLogicScript(9999996, "XLevel9999996")

local playerPositionByDistanceIndex = {
    [0] = { x = 12400, y = 1800, z = 15050  }, -- 测试用，无实际意义
    [1] = { x = 12400, y = 1785, z = 15540  }, -- 最近拼刀距离 200
    [2] = { x = 12400, y = 1805, z = 15470 }, -- 偏近 280
    [3] = { x = 12400, y = 1820, z = 15390  }, -- 中距离，初始位置 360
    [4] = { x = 12400, y = 1830, z = 15310  }, -- 偏远 440
    [5] = { x = 12400, y = 1840, z = 15230 }, -- 最远 520
}

playerPositionByDistanceIndex = {
    [0] = { x = 12400, y = 1850, z = 15050  }, -- 测试用，无实际意义
    [1] = { x = 12400, y = 1850, z = 15540  }, -- 最近拼刀距离 200
    [2] = { x = 12400, y = 1850, z = 15470 }, -- 偏近 280
    [3] = { x = 12400, y = 1850, z = 15390  }, -- 中距离，初始位置 360
    [4] = { x = 12400, y = 1850, z = 15310  }, -- 偏远 440
    [5] = { x = 12400, y = 1850, z = 15230 }, -- 最远 520
}
local monsterPositionByDistanceIndex = {
    [0] = { x = 12400, y = 1580, z = 15750 }, -- 测试用，无实际意义
    [1] = { x = 12400, y = 1580, z = 15750 }, -- 最近拼刀距离
    [2] = { x = 12400, y = 1570, z = 15750 }, -- 偏近
    [3] = { x = 12400, y = 1575, z = 15750  }, -- 中距离，初始位置
    [4] = { x = 12400, y = 1580, z = 15750 }, -- 偏远
    [5] = { x = 12400, y = 1580, z = 15750 }, -- 最远
}

playerPositionByDistanceIndex = {
    [0] = { x = 5177.5, y = 1365, z = 8960  }, -- 测试用，无实际意义
    [1] = { x = 5177.5, y = 1365, z = 8960  }, -- 最近拼刀距离 200
    [2] = { x = 5177.5, y = 1365, z = 8960  },-- 偏近 280
    [3] = { x = 5177.5, y = 1365, z = 8960  }, -- 中距离，初始位置 360
    [4] = { x = 5177.5, y = 1365, z = 8960  }, -- 偏远 440
    [5] = { x = 5177.5, y = 1365, z = 8960  }, -- 最远 520
}
monsterPositionByDistanceIndex = {
    [0] = { x = 5169, y = 1068.7, z = 9401 }, -- 测试用，无实际意义
    [1] = { x = 5169, y = 1068.7, z = 9401 }, -- 最近拼刀距离
    [2] = { x = 5169, y = 1068.7, z = 9401 }, -- 偏近
    [3] = { x = 5169, y = 1068.7, z = 9401 }, -- 中距离，初始位置
    [4] = { x = 5169, y = 1068.7, z = 9401 }, -- 偏远
    [5] = { x = 5169, y = 1068.7, z = 9401 }, -- 最远
}
local CameraOffsetMagicIdIndex = {
    [0] = 3508100, -- 测试用，无实际意义
    [1] = 3508101, -- 最近拼刀距离
    [2] = 3508102, -- 偏近
    [3] = 3508103, -- 中距离，初始位置
    [4] = 3508104, -- 偏远
    [5] = 3508105, -- 最远
}
local cameraOffsetMagicId = CameraOffsetMagicIdIndex[0]
local monsterNpcId = 3510
local monsterCampType = ENpcCampType.Camp2
local monsterSpawnRotation = { x = 0, y = 180, z = 0 }

---@param proxy XDlcCSharpFuncs
function XLevel9999996:Ctor(proxy)
    self._proxy = proxy
end

function XLevel9999996:Init()
    self._playerUUID = nil
    self._monsterUUID = nil
    self._indexChangeTimer = self._proxy:GetFightTime() + 3
    self._curIndex = 5

    self.cameraFovFarMagic = 3508111
    self.cameraFovDefaultMagic = 3508111
end

---@param dt number @ delta time
function XLevel9999996:Update(dt)
    if self._proxy:IsKeyDown(ENpcOperationKey.Dodge) then --目前按闪避键用来测试
        self:LeveTestFunc()
    end
    if self._playerUUID then
        return
    end

    local playerUUID = self._proxy:GetLocalPlayerNpcId()
    if not playerUUID then
        return
    end

    self._playerUUID = playerUUID
    
    local monsterSpawnPosition = monsterPositionByDistanceIndex[1]
    self._monsterUUID = self._proxy:GenerateNpc(
        monsterNpcId,
        monsterCampType,
        monsterSpawnPosition,
        monsterSpawnRotation,
        true,
        false
    )
    self:SetPlayerPositionByDistanceIndex(3)
end

---按预设距离切换玩家位置。
---@param distanceIndex number
function XLevel9999996:SetPlayerPositionByDistanceIndex(distanceIndex)
    self._proxy:SetNpcPosition(self._playerUUID, playerPositionByDistanceIndex[distanceIndex], false)
    self._proxy:SetNpcPosition(self._monsterUUID,monsterPositionByDistanceIndex[distanceIndex],false)
    self._proxy:ApplyMagic(self._playerUUID,self._playerUUID,CameraOffsetMagicIdIndex[distanceIndex],false)
    self._proxy:ResetCamera(true,0,true)
    --XLog.Warning("距离是："..self._proxy:GetNpcDistance(self._playerUUID,self._monsterUUID,true))
    --self._proxy:ActivateVCam(self._playerUUID, "DlcAutoChess", 0, 0.5, 0, 38.8, 2.4, 88, 10, -40, 0, 0, 0, 120,false)
end

--关卡测试函数，放测试逻辑
function XLevel9999996:LeveTestFunc()
    --self:SetPlayerPositionByDistanceIndex(3)
    --local _missileLauncherList = {
    --    35044706,
    --    --35044707,
    --    35044708,
    --    35044709,
    --}
    --local _missileConfigId = 35044701
    --self:LaunchMissilesAtPlayerFromLauncherList(_missileLauncherList,_missileConfigId)
end

---使用每个发射器各发射一次指定子弹。
---@param missileLauncherList number[] 发射器 ID 列表
---@param missileConfigId number 子弹配置 ID
function XLevel9999996:LaunchMissilesAtPlayerFromLauncherList(missileLauncherList, missileConfigId)
    if not self._monsterUUID or not self._playerUUID then
        return
    end
    for _, missileLauncherId in ipairs(missileLauncherList) do
        self._proxy:LaunchMissile(
            self._monsterUUID,
            self._playerUUID,
            missileLauncherId,
            missileConfigId,
            1
        )
    end
end

function XLevel9999996:TickChangeIndex()
    if self._proxy:GetFightTime() < self._indexChangeTimer then
        return
    end
    if self._curIndex == 1 then
        return
    end
    self._curIndex = self._curIndex - 1
    XLog.Warning(self._proxy:GetNpcDistance(self._monsterUUID,self._playerUUID,true))
    --self._proxy:SetNpcPosition(self._monsterUUID,monsterPositionByDistanceIndex[self._curIndex])
    --self._proxy:SetNpcPosition(self._playerUUID,playerPositionByDistanceIndex[self._curIndex])
    --self._proxy:ApplyMagic(self._playerUUID, self._playerUUID, CameraOffsetMagicIdIndex[self._curIndex])
    self._indexChangeTimer = self._proxy:GetFightTime() + 1.5
end
---@param eventType number
---@param eventArgs userdata
function XLevel9999996:HandleEvent(eventType, eventArgs)
end

function XLevel9999996:Terminate()
end

return XLevel9999996
