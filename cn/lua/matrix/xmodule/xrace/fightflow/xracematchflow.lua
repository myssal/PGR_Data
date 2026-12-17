local XFT = require("XFlowTree/XFlowTreeRequire")
local SceneIds = require("XModule/XScene/XScene/XLuaSceneDefine").SceneIds
local RequestTimeline = require("XModule/XRace/FightFlow/XRaceMatchFlowRequestTimeline")
local OpenLoading = require("XModule/XRace/FightFlow/XRaceMatchFlowOpenLoading")
local PrepareView = require("XModule/XRace/FightFlow/XRaceMatchFlowPrepareView")
local CloseLoading = require("XModule/XRace/FightFlow/XRaceMatchFlowCloseLoading")

---@class XRaceMatchFlow
local XRaceMatchFlow = XClass(nil, "XRaceMatchFlow")

function XRaceMatchFlow:Ctor(control, model)
    self._Control = control
    self._Model = model
end

function XRaceMatchFlow:Enter(roundId, mapId, roleIds, mode, reportName)
    if self._Entry then return false end
    local entry = { RoundId = roundId, MapId = mapId, RoleIds = roleIds, Mode = mode, ReportName = reportName }
    self._Entry = entry
    self._Model:SetMatchMode(mode)
    self._Control:LockRef()
    local root = self:_BuildEntryTree()
    root:SetDoneCallback(self._OnEntryDone, self)
    self._Root = root
    root:StartFlowTree(entry)
    return true
end

function XRaceMatchFlow:_BuildEntryTree()
    local control = self._Control
    local root = XFT.XFlowTreeRoot.New()
    local sequence = XFT.XFlowTreeSequence.New()
    local prepare = XFT.XFlowTreeParallel.New()
    sequence:AddChild(RequestTimeline.New(control))
    prepare:AddChild(OpenLoading.New(control))
    prepare:AddChild(PrepareView.New(control, self))
    sequence:AddChild(prepare)
    sequence:AddChild(CloseLoading.New(control))
    sequence:AddChild(XFT.XFlowTreeActionFunCall.New(self._BeginView, self))
    root:AddChild(sequence)
    return root
end

function XRaceMatchFlow:IsEnterScene()
    return self._Entry ~= nil
end

function XRaceMatchFlow:LoadScene(entry)
    entry.SceneRequested = true
    self._Model:SetInMatchScene(true)
    local scene = XMVCA.XScene:GetScene(SceneIds.XRaceScene)
    if scene and scene:IsWaitForDestroy() then
        scene:Destroy()
    end
    XMVCA.XScene:LoadScene(SceneIds.XRaceScene, true, nil, nil,
        entry.RoundId, entry.MapId, entry.RoleIds, entry.Mode, entry.ReportName)
end

function XRaceMatchFlow:_BeginView()
    self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_START_AFTER_LOADING)
end

function XRaceMatchFlow:_DestroyTree()
    local root = self._Root
    self._Root = nil
    if root then root:DestroyFlowTree() end
end

function XRaceMatchFlow:_OnEntryDone(result)
    self:_DestroyTree()
    if result ~= XFT.XFlowTreeEnum.Result.Succeed then
        self:Exit()
        XMVCA:CheckReleaseControl(self._Control:GetId())
    end
end

function XRaceMatchFlow:Exit()
    local entry = self._Entry
    if not entry then return end
    self._Entry = nil
    self._Model:SetInMatchScene(false)
    self._Model:SetMatchMode(nil)
    self:_DestroyTree()
    if entry.LoadingOpened then
        self._Control:DispatchEvent(XMVCA.XRace.EventIds.EVENT_MATCH_LOADING_CLOSE)
    end
    if entry.SceneRequested then
        XMVCA.XScene:ExitScene(SceneIds.XRaceScene)
    end
    self._Control:UnLockRef()
end

function XRaceMatchFlow:Release()
    self:Exit()
    self._Control = nil
    self._Model = nil
end

return XRaceMatchFlow
