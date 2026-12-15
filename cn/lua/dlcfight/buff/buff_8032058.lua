--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032058 : XBuffBase
---@field _pendingApply boolean 是否等待首次更新申请效果
---@field _effectsActive boolean 是否仍由本实例维护保护与UI权限
---@field _playerUUID number|false 本次受保护的玩家；false表示尚未记录或已清理
---@field _holderImmunityAdded boolean 是否由本脚本给持有者添加当前免伤
---@field _playerImmunityAdded boolean 是否由本脚本给玩家添加免伤
---@field _playerHpUiHidden boolean 是否由本实例申请玩家血条隐藏
---@field _holderHpUiState number 已申请的持有者血条状态；0表示尚未申请
---@field _hpUiUpdateTime number 距离上次重申双方血条权限的时间
---@field _resilienceUiState number 已成功提交的持有者韧性条权限；0表示尚未提交
local BuffScript = XDlcScriptManager.RegBuffScript(8032058, "XBuffScript8032058", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local IMMUNITY_BUFF_ID = 1000419
local RELEASE_PROTECTION_BUFF_ID = 8032037
local PLAYER_HP_UI_TYPE = 54 -- EFightUiType.Haru2HpBar，当前操控角色血量。
local BOSS_HP_UI_TYPE = 46 -- EFightUiType.Haru2TargetInfo，Boss血条面板。
local UI_CONTROL_SOURCE_NPC = 32 -- EUiStateControlSource.Npc，按持有者管理双方血条与自身韧性条权限。
local HP_UI_UPDATE_INTERVAL = 0.2
local UI_STATE_SHOW = 1
local UI_STATE_HIDE = 2

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 初始化不执行添加Buff的Magic；首次更新和控制权接管后根据当前条件申请效果。
    self._pendingApply = true
    self._effectsActive = false
    self._playerUUID = false
    self._holderImmunityAdded = false
    self._playerImmunityAdded = false
    self._playerHpUiHidden = false
    self._holderHpUiState = 0
    self._hpUiUpdateTime = 0
    self._resilienceUiState = 0
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._pendingApply and not self._effectsActive then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    if self._pendingApply then
        local playerUUID = proxy:GetLocalPlayerNpcId()
        if playerUUID == 0 or not proxy:CheckNpc(playerUUID) or proxy:IsNpcDead(playerUUID) then
            return
        end
        -- 先记录归属，避免添加Buff的同步事件导致重复申请。
        self._pendingApply = false
        self._effectsActive = true
        self._playerUUID = playerUUID
        if playerUUID ~= npcUUID then
            -- 玩家继续沿用原有保护；原本已有的免伤不重复添加，结束时也不移除。
            if proxy:GetBuffStacks(playerUUID, IMMUNITY_BUFF_ID) == 0 then
                self._playerImmunityAdded = true
                proxy:ApplyMagic(npcUUID, playerUUID, IMMUNITY_BUFF_ID)
                if not self._effectsActive then
                    return
                end
            end
        end
    end

    local uiState = UI_STATE_HIDE
    if proxy:GetBuffStacks(npcUUID, RELEASE_PROTECTION_BUFF_ID) > 0 then
        uiState = UI_STATE_SHOW
        -- 8032037优先：只移除通用免伤1000419，不处理格挡无敌或其他类型的保护。
        self._holderImmunityAdded = false
        if proxy:GetBuffStacks(npcUUID, IMMUNITY_BUFF_ID) > 0 then
            proxy:RemoveBuff(npcUUID, IMMUNITY_BUFF_ID)
            if not self._effectsActive then
                return
            end
        end
    elseif proxy:GetBuffStacks(npcUUID, IMMUNITY_BUFF_ID) == 0 then
        -- 条件Buff移除而8032058仍在时，重新进入原有免伤状态。
        self._holderImmunityAdded = true
        proxy:ApplyMagic(npcUUID, npcUUID, IMMUNITY_BUFF_ID)
        if not self._effectsActive then
            return
        end
    end

    -- 8032037不再解除Boss血条隐藏；玩家作为持有者时仍沿用原有血条规则。
    local hpUiType = BOSS_HP_UI_TYPE
    local hpUiState = UI_STATE_HIDE
    if npcUUID == self._playerUUID then
        hpUiType = PLAYER_HP_UI_TYPE
        hpUiState = uiState
    end
    self._hpUiUpdateTime = self._hpUiUpdateTime + dt
    if self._holderHpUiState ~= hpUiState or self._hpUiUpdateTime >= HP_UI_UPDATE_INTERVAL then
        self._hpUiUpdateTime = 0
        -- 7.0的绑定UI不接受Monster来源传入0；Npc来源按持有者聚合公共面板权限，不依赖血条节点已创建。
        -- UI尚未创建或重建时，后续每0.2秒重申一次，不能只依赖本实例的状态缓存。
        if npcUUID ~= self._playerUUID then
            proxy:SetFightUiState(PLAYER_HP_UI_TYPE, npcUUID, UI_CONTROL_SOURCE_NPC, UI_STATE_HIDE)
            self._playerHpUiHidden = true
        end
        proxy:SetFightUiState(hpUiType, npcUUID, UI_CONTROL_SOURCE_NPC, hpUiState)
        self._holderHpUiState = hpUiState
    end
    -- 韧性条独立于Boss血条；只改变UI权限，不开启韧性系统，也不改变锁定图标。
    -- 尚未创建UI时返回false，下一更新重试；提交成功后不逐帧重复写权限。
    if npcUUID ~= self._playerUUID and self._resilienceUiState ~= uiState then
        if proxy:SetHaru2ResilienceUiState(uiState, npcUUID, UI_CONTROL_SOURCE_NPC) then
            self._resilienceUiState = uiState
        end
    end
end

---@return nil
function BuffScript:CancelControl()
    self:ClearEffects()
    BuffBase.CancelControl(self)
end

---@return nil
function BuffScript:Terminate()
    self:ClearEffects()
    BuffBase.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function BuffScript:ClearEffects()
    self._pendingApply = false
    if not self._effectsActive then
        return
    end
    -- 先失效本实例，保证重复结束或同步移除回调不会再次清理和重新添加效果。
    self._effectsActive = false
    local proxy = self._proxy
    local npcUUID = self._uuid
    local playerUUID = self._playerUUID
    local holderImmunityAdded = self._holderImmunityAdded
    local playerImmunityAdded = self._playerImmunityAdded
    local playerHpUiHidden = self._playerHpUiHidden
    local holderHpUiState = self._holderHpUiState
    self._playerUUID = false
    self._holderImmunityAdded = false
    self._playerImmunityAdded = false
    self._playerHpUiHidden = false
    self._holderHpUiState = 0
    self._hpUiUpdateTime = 0
    self._resilienceUiState = 0
    local holderExists = proxy:CheckNpc(npcUUID)
    if holderExists then
        -- 只释放本持有者的Npc来源请求，保留其他Npc及Level等来源的限制；持有者销毁由UI管理器自动释放。
        if playerHpUiHidden or npcUUID == playerUUID and holderHpUiState ~= 0 then
            proxy:SetFightUiState(PLAYER_HP_UI_TYPE, npcUUID, UI_CONTROL_SOURCE_NPC, UI_STATE_SHOW)
        end
        if npcUUID ~= playerUUID and holderHpUiState ~= 0 then
            proxy:SetFightUiState(BOSS_HP_UI_TYPE, npcUUID, UI_CONTROL_SOURCE_NPC, UI_STATE_SHOW)
        end
        if playerUUID ~= npcUUID then
            proxy:SetHaru2ResilienceUiState(UI_STATE_SHOW, npcUUID, UI_CONTROL_SOURCE_NPC)
        end
        if holderImmunityAdded then
            proxy:RemoveBuff(npcUUID, IMMUNITY_BUFF_ID)
        end
    end
    -- 即使持有者已经销毁，仍需解除此前记录玩家的免伤。
    if playerImmunityAdded and playerUUID and proxy:CheckNpc(playerUUID) then
        proxy:RemoveBuff(playerUUID, IMMUNITY_BUFF_ID)
    end
end

return BuffScript
