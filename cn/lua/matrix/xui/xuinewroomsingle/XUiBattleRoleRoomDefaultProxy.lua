local CsXTextManager = CS.XTextManager

-- 编队房界面元素模块枚举（UiHides 数组的元素值 = 本枚举值，表示"要隐藏的模块"；数组索引本身无语义）
-- append-only 铁律：枚举值是 .tab 行的持久契约，只增不重排不删，重排即静默篡改老行语义
local STAGE_BATTLE_ROOM_UI_MODULE = {
    CaptainSet = 1, -- 队长设置（组根 PanelSkill：BtnLeader/技能图标/技能名/技能描述/技能线）
    GeneralSkill = 2, -- 效应（组根 PanelRecommendGeneralSkill+PaneGeneralSkill）
    Back = 3, -- 返回/返回主界面（BtnBack+BtnMainUi 两钮同值）
    TeamPrefab = 4, -- 队伍预设入口（BtnTeamPrefab+红点）
    SupportToggle = 5, -- 支援开关（BtnSupportToggle）
    FirstSet = 6, -- 首发设置（PanelFirstInfo）
    AnimationSet = 7, -- 动画设置入口（BtnAnimationSet）
    FirstTag = 8, -- 首发标签（PanelFirstRole）
    RoleTypeInfo = 9, -- 角色信息整卡（组根 PanelCharacterInfo1-3：战力/类型按钮/元素效应面板；CharacterPets 辅助机位在 BtnChar 下另控）
}

---@class XUiBattleRoleRoomDefaultProxy
local XUiBattleRoleRoomDefaultProxy = XClass(nil, "XUiBattleRoleRoomDefaultProxy")

-- PS : 加上这个主要为了兼容旧编队界面逻辑带来的写法
-- 这里负责处自身玩法的事件，一般不建议使用，可通过切OnEnable注册和Disable关闭事件监听即可
function XUiBattleRoleRoomDefaultProxy:OnNotify(evt, ...)

end

-- 根据实体id获取角色视图数据
-- return : XCharacterViewModel
function XUiBattleRoleRoomDefaultProxy:GetCharacterViewModelByEntityId(id)
    if id > 0 then
        local entity = nil
        if XEntityHelper.GetIsRobot(id) then
            entity = XRobotManager.GetRobotById(id)
        else
            entity = XMVCA.XCharacter:GetCharacter(id)
        end
        if entity == nil then
            XLog.Warning(string.format("找不到id%s的角色", id))
            return
        end
        return entity:GetCharacterViewModel()
    end
    return nil
end

-- 通过实体Id获取角色Id，基本上只要实现好GetCharacterViewModelByEntityId接口可不必处理该接口
-- return : number 角色id
function XUiBattleRoleRoomDefaultProxy:GetCharacterIdByEntityId(id)
    local viewModel = self:GetCharacterViewModelByEntityId(id)
    if viewModel == nil then return end
    return viewModel:GetId()
end

-- 获取实体战力，如有特殊战力计算公式，可重写
-- return : number 战力
function XUiBattleRoleRoomDefaultProxy:GetRoleAbility(entityId)
    -- local viewModel = self:GetCharacterViewModelByEntityId(entityId)
    -- if viewModel then
    --     return viewModel:GetAbility()
    -- end
    -- return 0
    ---@type XCharacterAgency
    local ag = XMVCA:GetAgency(ModuleId.XCharacter)
    return ag:GetCharacterHaveRobotAbilityById(entityId)
end

-- 根据实体Id获取伙伴实体
-- return : XPartner
function XUiBattleRoleRoomDefaultProxy:GetPartnerByEntityId(id)
    if id <= 0 then return nil end
    local result = nil
    if XEntityHelper.GetIsRobot(id) then
        result = XRobotManager.GetRobotPartner(id)
    else
        result = XDataCenter.PartnerManager.GetCarryPartnerEntityByCarrierId(id)
    end
    return result
end

function XUiBattleRoleRoomDefaultProxy:GetIsShowRoleBGEffect()
    return true
end

-- 获取子面板数据，主要用来增加编队界面自身玩法信息，就不用污染通用的预制体
--[[
    return : {
        assetPath : 资源路径
        proxy : 子面板代理
        proxyArgs : 子面板SetData传入的参数列表
    }
]]
function XUiBattleRoleRoomDefaultProxy:GetChildPanelData()
    return nil
end

-- 获取XUiBattleRoomRoleDetail代理，默认XUiBattleRoomRoleDetailDefaultProxy
-- return : 继承自XUiBattleRoomRoleDetailDefaultProxy类或匿名类
function XUiBattleRoleRoomDefaultProxy:GetRoleDetailProxy()
    return nil
end

-- 获取是否能够进入战斗，主要检查队伍设置是否正确，是否满足关卡配置的强制性条件
-- team : XTeam
-- return : bool
function XUiBattleRoleRoomDefaultProxy:GetIsCanEnterFight(team, stageId)
    -- 检查队长是否为空
    if team:GetCaptainPosEntityId() == 0 then
        return false, CS.XTextManager.GetText("TeamManagerCheckCaptainNil")
    end
    -- 检查首发位置是否为空
    if team:GetFirstFightPosEntityId() == 0 then
        return false, CS.XTextManager.GetText("TeamManagerCheckFirstFightNil")
    end
    -- 检查关卡开启条件
    if not self:CheckStageForceConditionWithTeamEntityId(team, stageId) then
        return false
    end
    -- 检查玩家等级是否满足
    if XTool.IsNumberValid(stageId) then
        local stageCfg = XMVCA.XFuben:GetStageCfg(stageId)
        local requireLevel = stageCfg and stageCfg.RequireLevel or 0
        if requireLevel > 0 and XPlayer.Level < requireLevel then
            return false, CS.XTextManager.GetText("FubenNeedLevel", requireLevel)
        end
    end
    return true
end

-- 检查是否满足关卡配置的强制性条件
-- return : bool
function XUiBattleRoleRoomDefaultProxy:CheckStageForceConditionWithTeamEntityId(team, stageId, showTip)
    local fubenManager = XDataCenter.FubenManager
    
    local _, forceConditionIds
    -- 速通关卡
    if XMVCA.XPlotExhibition:GetIsSpeedrun(stageId) then
        local speedrunStageId = XMVCA.XPlotExhibition:GetSpeedrunStageId(stageId)
        _, forceConditionIds = fubenManager.GetConditonByMapId(speedrunStageId)
    else
        _, forceConditionIds = fubenManager.GetConditonByMapId(stageId)
    end
    return fubenManager.CheckFightConditionByTeamData(forceConditionIds, team:GetEntityIds(), showTip)
end

-- 进入战斗
-- team : XTeam
-- stageId : number
function XUiBattleRoleRoomDefaultProxy:EnterFight(team, stageId, challengeCount, isAssist)
    local stageConfig = XDataCenter.FubenManager.GetStageCfg(stageId)
    local teamId = team:GetId()

    XDataCenter.FubenManager.EnterFight(
        stageConfig,
        teamId,
        isAssist,
        challengeCount)
end

-- 检查是否能够编辑队伍，关卡若是配置了固定机器人为不可编辑
function XUiBattleRoleRoomDefaultProxy:CheckIsCanEditorTeam(stageId, showTip)
    if showTip == nil then showTip = true end
    -- 速通关卡
    local speedStageId = XMVCA.XPlotExhibition:GetSpeedrunStageId(stageId)
    if speedStageId then
        stageId = speedStageId
    end
    local config = XDataCenter.FubenManager.GetStageCfg(stageId)
    if config then
        if #config.RobotId > 0 then
            if showTip then
                XUiManager.TipError(XUiHelper.GetText("NewRoomSingleCannotSetRobot"))
            end
            return false
        end
    else
        XLog.Error("[XUiBattleRoleRoomDefaultProxy] 判断队伍是否可编辑，但是找不到对应的关卡配置:" .. tostring(stageId))
    end
    return true
end

-- 获取编队界面左下角提示信息，可追加自身玩法的信息
-- return : { "提示1", ... }
function XUiBattleRoleRoomDefaultProxy:GetTipDescs()
    return {}
end

-- 获取编队能获取到所有实体，只有在关卡配置AISuggestType为XFubenConfigs.AISuggestType并拥有机器人时要实现
-- 目前只用来对比队伍内角色和已拥有相同试玩角色战力高低提示，可参考XUiBattleRoomRoleDetailDefaultProxy.GetEntities
-- return : { ... }
function XUiBattleRoleRoomDefaultProxy:GetEntities()
    return {}
end

-- 获取编队能取到的所有实体的Id，用于检查当前队伍是否有超出可选以外的实体id
-- 传参：pos字段正常情况下根据玩家点击角色位置产生，提前生成时无法确认pos具体值，因此不传递该值，仅传递stageId与team
-- 返回空表默认不做剔除检查
---@return table<number>
function XUiBattleRoleRoomDefaultProxy:GetValidEntityIdList(stageId, team)
    -- 代理重写为空时使用默认代理, 默认代理跳过筛选逻辑
    local detailProxyClass = self:GetRoleDetailProxy()

    if detailProxyClass == nil then
        return nil
    end
    
    -- 需要处理匿名类
    local detailProxy = CheckIsClass(detailProxyClass) and detailProxyClass.New(stageId, team) or CreateAnonClassInstance(detailProxyClass, require("XUi/XUiNewRoomSingle/XUiBattleRoomRoleDetailDefaultProxy"), stageId, team)
    
    -- 获取到的是角色实体列表，筛选只需要Id列表
    local characters = detailProxy:GetEntities()

    if not XTool.IsTableEmpty(characters) then
        local characterIds = {}
        for i, v in pairs(characters) do
            table.insert(characterIds, v.Id)
        end
        return characterIds
    end
    
    return nil
end

-- return : bool 是否开启自动关闭检查, number 自动关闭的时间戳(秒), function 每秒更新的回调 function(isClose) isClose标志是否到达结束时间
function XUiBattleRoleRoomDefaultProxy:GetAutoCloseInfo()
    return false
end

-- 检查关卡机器人是否使用自定义代理，默认不使用传入的代理，使用回默认代理，可以走回统一界面，避免多系统代理冲突
-- return : bool
function XUiBattleRoleRoomDefaultProxy:CheckStageRobotIsUseCustomProxy(robotIds)
    return #robotIds <= 0
end

-- 创建编队自定义提示的gameObject，默认放在所有提示的最下面
function XUiBattleRoleRoomDefaultProxy:CreateCustomTipGo(panel)
end

-- 过滤预设队伍实体Id
-- teamData : 旧系统的队伍数据
function XUiBattleRoleRoomDefaultProxy:FilterPresetTeamEntitiyIds(teamData)
    return teamData
end

--######################## AOP ########################

function XUiBattleRoleRoomDefaultProxy:AOPOnStartBefore(rootUi)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPOnStartAfter(rootUi)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPOnEnableAfter(rootUi)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPOnDestroyAfter(rootUi)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPRefreshRoleInfosAfter(rootUi)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPRefreshFightControlStateBefore(rootUi)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPOnCharacterClickBefore(rootUi, index)
    
end

function XUiBattleRoleRoomDefaultProxy:AOPOnRefreshPartnersBefore(self)
    
end

function XUiBattleRoleRoomDefaultProxy:CheckIsCanDrag()
    return true
end

function XUiBattleRoleRoomDefaultProxy:AOPHideCharacterLimits()
    return false
end

function XUiBattleRoleRoomDefaultProxy:ClearErrorTeamEntityId(...)
    XEntityHelper.ClearErrorTeamEntityId(...)
end

function XUiBattleRoleRoomDefaultProxy:AOPGoPartnerCarry()
    return false
end

---点击切换首个进场角色时触发
function XUiBattleRoleRoomDefaultProxy:AOPOnFirstFightBtnClick(buttonGroup, index, team)
    return false
end

---切换队长位置前触发
function XUiBattleRoleRoomDefaultProxy:AOPOnCaptainPosChangeBefore(newCaptainPos, team)
    return false
end

---检查index位置是否可以拖起角色
function XUiBattleRoleRoomDefaultProxy:CheckIsCanMoveUpCharacter(index, time)
    return true
end

---检查index位置是否可以拖放角色
function XUiBattleRoleRoomDefaultProxy:CheckIsCanMoveDownCharacter(index)
    return true
end

-- 该界面是否启用q版模型 默认用愚人节检测
function XUiBattleRoleRoomDefaultProxy:CheckUseCuteModel()
    return XMVCA.XAprilFoolDay:IsInCuteModelTime()
end

-- 检查是否开启效应选择
function XUiBattleRoleRoomDefaultProxy:CheckIsEnableGeneralSkillSelection()
    return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.GeneralSkill)
end

function XUiBattleRoleRoomDefaultProxy:AOPOnClickFight()
    return false
end

function XUiBattleRoleRoomDefaultProxy:AOPOnClickBtnBack()
    return false
end

function XUiBattleRoleRoomDefaultProxy:GetBtnEnterName()
    return CsXTextManager.GetText("UIBattleRoleRoomBtnEnter")
end

function XUiBattleRoleRoomDefaultProxy:AOPOnRefreshRecommendGeneralSkillBefore(rootUi, skillUi)
    return false
end

function XUiBattleRoleRoomDefaultProxy:CheckShowAnimationSet()
    return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.AnimationSet)
end

-- 表载入：房间在代理定稿后调用（stageId 房间传参，不依赖构造链）
-- UiHides 是"隐藏模块值列表"：索引无语义，元素值=STAGE_BATTLE_ROOM_UI_MODULE 枚举值；载入时压成查找表（值→true），0/空值不是合法模块 id 跳过；缺行时持 table.empty 全显
function XUiBattleRoleRoomDefaultProxy:InitStageBattleRoomUi(stageId)
    self._StageBattleRoomUiHideLookup = table.empty
    local uiConfig = XMVCA.XFuben:GetConfigStageBattleRoomUi(stageId)
    if uiConfig == nil or uiConfig.UiHides == nil then
        return
    end
    local hideLookup = {}
    for index = 1, #uiConfig.UiHides do
        local moduleId = uiConfig.UiHides[index]
        if moduleId ~= nil and moduleId ~= 0 then
            hideLookup[moduleId] = true
        end
    end
    self._StageBattleRoomUiHideLookup = hideLookup
end

-- 模块开关（值列表语义：模块 id 出现在 UiHides 中即隐藏，否则显示）。Init 前调用防御：lookup 为 nil 时按显示处理
function XUiBattleRoleRoomDefaultProxy:_IsStageBattleRoomUiOn(moduleId)
    local hideLookup = self._StageBattleRoomUiHideLookup
    if hideLookup == nil then
        return true
    end
    return not hideLookup[moduleId]
end

-- 以下公有 Check 族供房间消费，子类覆写同名方法即短路表值（覆写压表）
function XUiBattleRoleRoomDefaultProxy:CheckShowCaptainSet() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.CaptainSet) end
function XUiBattleRoleRoomDefaultProxy:CheckShowBack() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.Back) end
function XUiBattleRoleRoomDefaultProxy:CheckShowTeamPrefab() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.TeamPrefab) end
function XUiBattleRoleRoomDefaultProxy:CheckShowSupportToggle() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.SupportToggle) end
function XUiBattleRoleRoomDefaultProxy:CheckShowFirstSet() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.FirstSet) end
function XUiBattleRoleRoomDefaultProxy:CheckShowFirstTag() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.FirstTag) end
function XUiBattleRoleRoomDefaultProxy:CheckShowRoleTypeInfo() return self:_IsStageBattleRoomUiOn(STAGE_BATTLE_ROOM_UI_MODULE.RoleTypeInfo) end

function XUiBattleRoleRoomDefaultProxy:IsTeamPrefabHideBtnCover()
    return false
end

return XUiBattleRoleRoomDefaultProxy