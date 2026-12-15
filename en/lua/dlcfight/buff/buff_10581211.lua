local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv9_1C 小节点（1~5级）：
--①进入战斗时极昼立即获得1层【大颂奏】（⭐不触发LV2效果：先挂初始化标记10581269再+1，LV2三脚本见到标记跳过）
--  Init时属性系统未必就绪 → 首帧Update里执行（_initGranted防重）
--②每当消耗1层【大颂奏】（属性49 delta<0，与技能ID解耦），有10/20/30/40/50%概率给敌人直接触发一次【裁决印记】引爆伤害：
--  目标=当前锁定目标（GetLockTarget第1返回值=searchTarget UID），无锁定→GetFirstSearchTarget索敌首选目标；
--  无视印记层数直接引爆（用户定稿）；只出伤害不清层（引爆子弹10581117自带伤害magic 10581259+奥义能量105309011|1）
--  发射走LaunchMissileToSearchTarget（2026-10-14 用户定：保留部位瞄准，与技能帧事件发射同体系）
--  ⭐lv9_1B的+1层颂奏/增伤对本路径同样生效（同magicId，2026-10-13已告知用户的联动）
---@class XBuffScript10581211 : XBuffBase
local XBuffScript10581211 = XDlcScriptManager.RegBuffScript(10581211, "XBuffScript10581211", Base)

local GrandSongAttrib = ENpcAttrib.CustomEnergyGroup2 --大颂奏（属性49）
local GrandSongAddMagic = 10530804     --[存量] 大颂奏+1（修改属性值 49|1）
local InitMarkBuff = 10581269          --[待配表] 进战初始化标记（Duration=2s；LV2三脚本见此标记跳过，故进战+1层不触发LV2）
local DetonateLaunchId = 10581117      --[待配表] 引爆子弹发射ID（10536114克隆，OffsetY -2→0：QTE配置在目标脚下-2m生成，平地战斗会埋进地板）
local DetonateMissileId = 10581117     --[待配表] 引爆伤害子弹（同lv9_1）
local ConsumePermyriad = { 1000, 2000, 3000, 4000, 5000 } --消耗触发引爆概率/级（10~50%）
--[已废弃-待review] local SearchRange = 999 --2026-10-14 改用LaunchMissileToSearchTarget后无锁定回退走GetFirstSearchTarget，SearchNpc不再使用
local LivMod2 = 10580005               --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxTalentLevel = 5

function XBuffScript10581211:Init()
    Base.Init(self)

    self._initGranted = false            --进战+1层大颂奏是否已发（首帧Update执行，防重）
end

function XBuffScript10581211:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, GrandSongAttrib)
end

---@param dt number @ delta time
function XBuffScript10581211:Update(dt)
    Base.Update(self, dt)

    --①进战立即+1层大颂奏（先挂初始化标记挡LV2，再+1）
    if not self._initGranted then
        --Mod2激活守卫：形态标记未就位则不发放、下帧重试（守卫不消耗发放机会）
        if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
            return
        end
        self._initGranted = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, InitMarkBuff, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, GrandSongAddMagic, 1)
        --XLog.Warning("[天赋树Debug] Mod2 lv9_1C 进战初始化：大颂奏+1（带10581269标记，不触发LV2）")
    end
end

-- ②消耗大颂奏 → 每层Roll一次概率引爆（多层变动按层数倍触发，对齐LV2口径）
function XBuffScript10581211:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= GrandSongAttrib or delta >= 0 then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    local level = self._proxy:GetBuffLevel() or 0
    level = math.min(math.max(level, 0), MaxTalentLevel)
    if level <= 0 then
        return
    end

    local permyriad = ConsumePermyriad[level]
    for i = 1, math.abs(delta) do
        if self._proxy:Random(1, 10000) > permyriad then
            goto continue
        end

        --目标：优先锁定目标（GetLockTarget第1返回值=searchTarget UID，保留锁定部位），
        --无锁定→索敌系统首选目标（GetFirstSearchTarget，与游戏自动索敌同体系，约等于"场上最近/最优目标"）
        local searchUID = 0
        local lockUID, lockNpcUUID = self._proxy:GetLockTarget()
        if lockUID and lockUID ~= 0 and lockNpcUUID and lockNpcUUID ~= 0
            and self._proxy:CheckNpc(lockNpcUUID) and not self._proxy:IsNpcDead(lockNpcUUID) then
            searchUID = lockUID
        else
            searchUID = self._proxy:GetFirstSearchTarget(self._uuid, ENpcTargetType.Enemy) or 0
        end

        if searchUID ~= 0 then
            local launchOk, missileUUID = self._proxy:LaunchMissileToSearchTarget(self._uuid, searchUID, DetonateLaunchId, DetonateMissileId, 1)
            --XLog.Warning("[天赋树Debug] Mod2 lv9_1C 消耗大颂奏引爆: searchUID =", searchUID, "，概率 =", permyriad / 100, "%（无视印记层数，不清层），发射结果 =", launchOk, ", missileUUID =", missileUUID)
        else
            --XLog.Warning("[天赋树Debug] Mod2 lv9_1C 消耗大颂奏Roll中但场上无有效敌人，跳过")
        end

        ::continue::
    end
end

return XBuffScript10581211
