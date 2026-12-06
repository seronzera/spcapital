-- Validação da aparência enviada pelo cliente (testada em tests/lua/test_vida_basica.lua)
SPCAppearance = {}
local A = SPCAppearance
A.MAX_BYTES = 60000
A.MODELS = { mp_m_freemode_01 = true, mp_f_freemode_01 = true }

-- encodedLen: tamanho do JSON (calculado fora, para a função ficar pura)
function A.validate(app, encodedLen)
    if type(app) ~= 'table' then return false, 'not_table' end
    if type(app.model) ~= 'string' or not A.MODELS[app.model] then return false, 'bad_model' end
    if type(encodedLen) ~= 'number' or encodedLen > A.MAX_BYTES then return false, 'too_big' end
    for _, k in ipairs({ 'components', 'props' }) do
        if app[k] ~= nil and type(app[k]) ~= 'table' then return false, 'bad_' .. k end
    end
    return true
end
