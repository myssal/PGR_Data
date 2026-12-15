---@class XUrlModel : XModel
local XUrlModel = XClass(XModel, "XUrlModel")

local TableMap = {
    UrlConfig = { DirPath = XConfigUtil.DirectoryType.Client, Identifier = 'Id', ReadFunc = XConfigUtil.ReadType.Int },
}

function XUrlModel:OnInit()
    self._ConfigUtil:InitConfigByTableKey('UrlSkip', TableMap, XConfigUtil.CacheType.Normal)
    self._UrlExtendParams = table.empty

    self._ServerCfgs = table.empty
end

function XUrlModel:ClearPrivate()

end

function XUrlModel:ResetAll()
    self._UrlExtendParams = table.empty

    self._ServerCfgs = table.empty
end

---@param self XUrlModel
---@param cfg XTableUrlConfig
local InitExtendParamsById = function(self, cfg)
    if not cfg or XTool.IsTableEmpty(cfg.ExtendParams) then
        return
    end

    -- 本代已解析过就不再重复解析
    if self._UrlExtendParams[cfg.Id] ~= nil then
        return
    end

    if self._UrlExtendParams == table.empty then
        self._UrlExtendParams = {}
    end

    local params = {}
    for _, param in pairs(cfg.ExtendParams) do
        -- 把参数以‘=’划分，左边为key，右边为value
        local strs = string.Split(param, '=')
        if #strs >= 2 then
            params[strs[1]] = strs[2]
        end
    end

    self._UrlExtendParams[cfg.Id] = params
end

---@return XTableUrlConfig
function XUrlModel:GetUrlConfigById(id)
    local cfg = self:_GetRealUrlCfgById(id)

    if not XTool.IsTableEmpty(cfg) then
        InitExtendParamsById(self, cfg)
    end

    return cfg
end

function XUrlModel:GetUrlExtendParams(urlId, key)
    self:GetUrlConfigById(urlId)

    local params = self._UrlExtendParams[urlId]

    if not XTool.IsTableEmpty(params) then
        return params[key]
    end
end

function XUrlModel:OnUpdateServerCfgs(cfgs)
    cfgs = cfgs or table.empty

    -- 服务端保证全量下发：每次通知都是完整快照，派生缓存直接作废，读取时再惰性重建
    self._ServerCfgs = cfgs
    self._UrlExtendParams = table.empty
end

function XUrlModel:_GetRealUrlCfgById(id)
    -- 优先从服务端中找
    local cfg = self._ServerCfgs[id]

    if not XTool.IsTableEmpty(cfg) then
        return cfg
    end

    -- 再读本地配置
    return self._ConfigUtil:GetCfgByTableKeyAndIdKey(TableMap.UrlConfig, id)
end

return XUrlModel
