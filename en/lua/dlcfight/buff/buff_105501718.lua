local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501718 : XBuffBase
local XBuffScript105501718 = XDlcScriptManager.RegBuffScript(105501718, "XBuffScript105501718", Base)

local TeammateFullChainChargeMagic = 105501818
local MaxTalentLevel = 5

function XBuffScript105501718:Init()
    Base.Init(self)
end

function XBuffScript105501718:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.FullChainSkillStart)
end

-- 其他有效玩家开始一段连锁必杀时：718持有者按当前等级获得必杀充能。
function XBuffScript105501718:OnFullChainSkillStart(gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel,
                                                      curChainStartNpcId)
    Base.OnFullChainSkillStart(self, gameplayActive, isInChain, chainRemainTime, chainNpcList, chainLevel,
        curChainStartNpcId)

    if not self:IsValidTeammateFullChainCaster(curChainStartNpcId) or not self:IsHolderAlive() then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, TeammateFullChainChargeMagic, talentLevel)
end

-- 718等级读取：818的等级始终跟随718当前等级，配置负责10/20/30/40/50的必杀充能数值。
function XBuffScript105501718:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(math.floor(talentLevel), 0), MaxTalentLevel)
end

-- 连锁必杀释放者过滤：只接受玩家列表内、有效且非718持有者本人的队友。
function XBuffScript105501718:IsValidTeammateFullChainCaster(casterUuid)
    if not casterUuid or casterUuid == 0 or casterUuid == self._uuid then
        return false
    end

    for _, playerUuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if playerUuid == casterUuid then
            return self._proxy:CheckNpc(playerUuid)
        end
    end

    return false
end

-- 充能只授予存活的1055持有者，避免死亡状态接收一次性资源。
function XBuffScript105501718:IsHolderAlive()
    return self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid)
end

return XBuffScript105501718
