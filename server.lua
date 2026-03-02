local ESX = exports['es_extended']:getSharedObject()
local RESOURCE = GetCurrentResourceName()

local function notify(src, title, msg, ntype)
    TriggerClientEvent('ox_lib:notify', src, {
        title = title or Config.Label,
        description = msg,
        type = ntype or 'inform'
    })
end

local function isGov(xPlayer)
    return xPlayer and xPlayer.job and xPlayer.job.name == Config.JobName
end

local function isBoss(xPlayer)
    return isGov(xPlayer) and xPlayer.job.grade_name == Config.RequiredGrade.bossmenu
end

-- =========================
--  RP NAME (IG) (pas pseudo CFX)
-- =========================
local function getRPName(xPlayer)
    if xPlayer and xPlayer.getName then
        local n = xPlayer.getName()
        if n and n ~= '' then return n end
    end

    if xPlayer and xPlayer.identifier then
        local row = MySQL.single.await(
            'SELECT firstname, lastname FROM users WHERE identifier = ? LIMIT 1',
            { xPlayer.identifier }
        )
        if row and row.firstname and row.lastname then
            return (row.firstname .. ' ' .. row.lastname)
        end
    end

    return 'Citoyen'
end

-- =========================
--  STASH REGISTER
-- =========================
CreateThread(function()
    Wait(1500)

    -- Stash commun
    if Config.Locations.stashShared.enabled then
        local s = Config.Locations.stashShared
        exports.ox_inventory:RegisterStash(
            s.stashId,
            s.label,
            s.slots,
            s.weight,
            false,
            { [Config.JobName] = 0 }
        )
    end

    -- ✅ Stash personnel : owner = true => 1 stash par joueur
    if Config.Locations.stashPersonal.enabled then
        local s = Config.Locations.stashPersonal
        exports.ox_inventory:RegisterStash(
            s.stashId,
            s.label,
            s.slots,
            s.weight,
            true, -- ✅ owner based
            { [Config.JobName] = 0 }
        )
    end
end)

lib.callback.register(RESOURCE .. ':getIdentifier', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    return xPlayer and xPlayer.identifier
end)

-- =========================
--  BOSS MENU SAFE
-- =========================
RegisterNetEvent(RESOURCE .. ':requestBossMenu', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not isBoss(xPlayer) then
        return notify(src, Config.Label, "Accès refusé.", 'error')
    end
    TriggerClientEvent(RESOURCE .. ':openBossClient', src)
end)

-- =========================
--  ENTREPRISES MONEY
-- =========================

print('[GOUV DEBUG] JobName config =', Config.JobName)
print('[GOUV DEBUG] Companies =', json.encode(Config.Companies))

lib.callback.register('gouv:getCompaniesMoney', function(source)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer or xPlayer.job.name ~= Config.JobName then return {} end

    local companies = Config.Companies or {}
    if #companies == 0 then return {} end

    local out = {}

    for _, c in ipairs(companies) do
        local society = tostring(c.society or '')
        if society ~= '' then
            local money = MySQL.scalar.await([[
                SELECT aad.money
                FROM addon_account_data aad
                WHERE aad.account_name = ? AND (aad.owner IS NULL OR aad.owner = '')
                LIMIT 1
            ]], { society }) or 0

            out[#out+1] = {
                label = c.label or society,
                society = society,
                money = tonumber(money) or 0
            }
        end
    end

    return out
end)

-- =========================
--  ANNONCES
-- =========================
local lastAnnounce = {}

RegisterNetEvent(RESOURCE .. ':govAnnouncement', function(msg)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not isGov(xPlayer) then return end
    if not Config.Announcements.enabled then return end

    msg = tostring(msg or ''):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == '' then return end

    local cd = tonumber(Config.Announcements.cooldownSeconds or 0) or 0
    local now = os.time()

    if cd > 0 then
        lastAnnounce[src] = lastAnnounce[src] or 0
        if (now - lastAnnounce[src]) < cd then
            return notify(src, Config.Label, ("Attends %ss avant une nouvelle annonce."):format(cd - (now - lastAnnounce[src])), 'error')
        end
        lastAnnounce[src] = now
    end

    local title = Config.Announcements.prefix or '[GOUVERNEMENT]'
    for _, id in ipairs(ESX.GetPlayers()) do
        notify(id, title, msg, 'inform')
    end
end)

-- =========================
--  ACCUEIL : DEMANDE GOUV
-- =========================
RegisterNetEvent(RESOURCE .. ':citizenRequestGov', function(subject)
    local src = source
    local citizen = ESX.GetPlayerFromId(src)
    if not citizen then return end

    subject = tostring(subject or ''):gsub("^%s+", ""):gsub("%s+$", "")
    if subject == '' then subject = 'Demande' end

    local rpName = getRPName(citizen)

    local sent = 0
    for _, id in ipairs(ESX.GetPlayers()) do
        local xp = ESX.GetPlayerFromId(id)
        if isGov(xp) then
            notify(id, 'Accueil Gouvernement', ("Demande de %s : %s"):format(rpName, subject), 'inform')
            sent += 1
        end
    end

    if sent > 0 then
        notify(src, Config.Label, "Votre demande a été transmise.", 'success')
    else
        notify(src, Config.Label, "Aucun membre du gouvernement n'est disponible.", 'error')
    end
end)

-- =========================
--  ID CARD => ITEM
-- =========================
RegisterNetEvent(RESOURCE .. ':reissueIdCard', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    local price = tonumber(Config.Prices.id_card or 0) or 0
    if price > 0 and xPlayer.getMoney() < price then
        return notify(src, Config.Label, "Pas assez d'argent.", 'error')
    end

    if price > 0 then xPlayer.removeMoney(price) end

    local rpName = getRPName(xPlayer)

    exports.ox_inventory:AddItem(src, Config.Items.id_card, 1, {
        owner = rpName,
        identifier = xPlayer.identifier,
        issued = os.date('%Y-%m-%d %H:%M')
    })

    notify(src, Config.Label, "Nouvelle carte d'identité délivrée.", 'success')
end)

-- =========================
--  DRIVING LICENSE => ITEM (si licence validée)
-- =========================
local function hasLicense(identifier, licenseType)
    if not Config.Licenses.enabled then
        return true -- si tu ne veux pas check
    end

    if GetResourceState('esx_license') ~= 'started' then
        return false
    end

    local row = MySQL.single.await([[
        SELECT 1 FROM user_licenses
        WHERE owner = ? AND type = ?
        LIMIT 1
    ]], { identifier, licenseType })

    return row ~= nil
end

RegisterNetEvent(RESOURCE .. ':deliverDrivingLicense', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    if not xPlayer then return end

    local identifier = xPlayer.identifier
    if not identifier then return end

    local licenseType = Config.Licenses.drivingType or 'drive'
    if not hasLicense(identifier, licenseType) then
        return notify(src, Config.Label, "Vous n'avez pas validé ce permis.", 'error')
    end

    local price = tonumber(Config.Prices.driver_license or 0) or 0
    if price > 0 and xPlayer.getMoney() < price then
        return notify(src, Config.Label, "Pas assez d'argent.", 'error')
    end

    if price > 0 then xPlayer.removeMoney(price) end

    local rpName = getRPName(xPlayer)

    exports.ox_inventory:AddItem(src, Config.Items.driver_license, 1, {
        owner = rpName,
        identifier = identifier,
        type = licenseType,
        issued = os.date('%Y-%m-%d %H:%M')
    })

    notify(src, Config.Label, "Permis de conduire délivré.", 'success')
end)

