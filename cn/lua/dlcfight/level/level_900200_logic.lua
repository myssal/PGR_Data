---@class XLevelScript900200_logic
local XLevelScript900200 = XDlcScriptManager.RegLevelLogicScript(900200, "XLevelLogicScript900200")

local Phase = {
    Init = 0,
    Intro = 1,
    Battle = 2,
    End = 3,
}

local MemoryKey = {
    PresentState = 40001,
    DramaState = 40002,
}

local PresentState = {
    None = 0,
    PlayIntroDrama = 1,
    BattleStart = 2,
    LevelEnd = 3,
}

local DramaState = {
    None = 0,
    Playing = 1,
    End = 2,
}

---@param proxy XDlcCSharpFuncs
function XLevelScript900200:Ctor(proxy)
    self._proxy = proxy
end

function XLevelScript900200:Init()
    self._proxy:RegisterEvent(EWorldEvent.EnterLevel)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)

    self._currentPhase = Phase.Init
    self._levelTime = 0
    self._introStartTime = 0
    self._introEndTime = 0
    self._levelTotalTime = 300

    self._hasActivatedSpawner = false
    self._hasFinished = false
    self._isPlayerWin = false
    self._playerNpcList = {}

    if self._proxy:GetCurrentLevelId() == 900203 then
        -- 鏖战点
        self._spawnerId = 150000004
    else
        -- 高级区
        self._spawnerId = 150000003
    end

    self._proxy:SetLevelMemoryInt(MemoryKey.PresentState, PresentState.None)
    self._proxy:SetLevelMemoryInt(MemoryKey.DramaState, DramaState.None)

    self:SetPhase(Phase.Intro)
end

---@param dt number
function XLevelScript900200:Update(dt)
    self._levelTime = self._levelTime + dt

    if self._currentPhase == Phase.Intro then
        if self._proxy:CheckLevelMemoryInt(MemoryKey.DramaState) and self._proxy:GetLevelMemoryInt(MemoryKey.DramaState) == DramaState.Playing and not self._proxy:HasRunningDrama() then
            self:SetPhase(Phase.Battle)
            self._introEndTime = self._levelTime
            self._proxy:SetLevelMemoryInt(MemoryKey.DramaState, DramaState.End)
        end
    elseif self._currentPhase == Phase.Battle then
        if self:CheckAllPlayerDead() or self._levelTime > self._levelTotalTime + self._introEndTime then
            self._isPlayerWin = false
            self:SetPhase(Phase.End)
        end
    elseif self._currentPhase == Phase.End then
        self:FinishLevel()
    end
        
end

---@param eventType number
---@param eventArgs userdata
function XLevelScript900200:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.EnterLevel then
        self._playerNpcList = self._proxy:GetPlayerNpcList()

    elseif eventType == EWorldEvent.NpcDie then
        if self._currentPhase ~= Phase.Battle then
            return
        end

        if self:IsBossOrSpawnerMonsterDead() then
            self._isPlayerWin = true
            self:SetPhase(Phase.End)
        end
    end
end

function XLevelScript900200:SetPhase(phase)
    if self._currentPhase == phase then
        return
    end

    self._currentPhase = phase

    if phase == Phase.Intro then
        self._introStartTime = self._levelTime
        self._proxy:SetLevelMemoryInt(MemoryKey.PresentState, PresentState.PlayIntroDrama)

    elseif phase == Phase.Battle then
        self._proxy:SetLevelMemoryInt(MemoryKey.PresentState, PresentState.BattleStart)
        self._proxy:StartLevelPlayTimer(300,true,30)
        self:ActivateSpawner()

    elseif phase == Phase.End then
        self._proxy:SetLevelMemoryInt(MemoryKey.PresentState, PresentState.LevelEnd)
    end
end

function XLevelScript900200:ActivateSpawner()
    if self._hasActivatedSpawner then
        return
    end

    self._hasActivatedSpawner = true

    -- 激活刷怪器
    self._proxy:LoadSceneObject(self._spawnerId)

end

function XLevelScript900200:IsBossOrSpawnerMonsterDead()

    -- 查询刷怪器怪物存活情况
    return not self._proxy:GetMobSpawnerWaveNpcsAllAlive(self._spawnerId, 1, 4001) 

end

function XLevelScript900200:CheckAllPlayerDead()
    self._playerNpcList = self._proxy:GetPlayerNpcList()

    for i = 1, #self._playerNpcList do
        local npcId = self._playerNpcList[i]
        if self._proxy:CheckNpc(npcId) and not self._proxy:IsNpcDead(npcId) then
            return false
        end
    end

    return true
end

function XLevelScript900200:FinishLevel()
    if self._hasFinished then
        return
    end

    self._hasFinished = true
    self._proxy:SettleLevel(self._isPlayerWin)

end

function XLevelScript900200:Terminate()
end

return XLevelScript900200