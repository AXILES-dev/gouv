local ESX = exports['es_extended']:getSharedObject()
local RESOURCE = GetCurrentResourceName()

local function PlayerData()
    return ESX.GetPlayerData()
end

local function isGov()
    local p = PlayerData()
    return p and p.job and p.job.name == Config.JobName
end

local function isBoss()
    local p = PlayerData()
    return p and p.job and p.job.name == Config.JobName and p.job.grade_name == Config.RequiredGrade.bossmenu
end

local function Notify(title, msg, ntype)
    lib.notify({ title = title, description = msg, type = ntype or 'inform' })
end

-- Boss menu safe
RegisterNetEvent(RESOURCE .. ':openBossClient', function()
    if not isBoss() then return end
    TriggerEvent('esx_society:openBossMenu', Config.JobName, function() end, { wash = false })
end)

-- =========================
--  MENUS
-- =========================
local function openGovMenu()
    if not isGov() then return end

    local opts = {}

    opts[#opts + 1] = {
        title = "Voir l'argent des entreprises",
        icon = 'building',
        onSelect = function()
            local rows = lib.callback.await(RESOURCE .. ':getCompaniesMoney', false) or {}
            if #rows == 0 then
                return Notify('Entreprises', 'Aucune entreprise configurée.', 'inform')
            end

            local lines = {}
            for _, r in ipairs(rows) do
                lines[#lines + 1] = ("%s : %s$"):format(r.label, r.money)
            end

            Notify('Entreprises', table.concat(lines, '\n'), 'inform')
        end
    }

    if Config.Announcements.enabled then
        opts[#opts + 1] = {
            title = "Annonce gouvernementale",
            icon = 'bullhorn',
            onSelect = function()
                local input = lib.inputDialog('Annonce Gouvernement', {
                    { type = 'textarea', label = 'Message', required = true, placeholder = "Texte de l'annonce..." },
                })
                if not input then return end
                TriggerServerEvent(RESOURCE .. ':govAnnouncement', input[1])
            end
        }
    end

    lib.registerContext({
        id = RESOURCE .. '_gov_menu',
        title = Config.Label .. ' - Administration',
        options = opts
    })
    lib.showContext(RESOURCE .. '_gov_menu')
end

local function openReceptionMenu()
    local opts = {}

    opts[#opts + 1] = {
        title = "Demander une personne du gouvernement",
        icon = 'bell',
        description = "Envoie une demande aux employés connectés",
        onSelect = function()
            local input = lib.inputDialog('Demande Gouvernement', {
                { type = 'input', label = 'Objet', required = true, placeholder = "Ex: Rendez-vous, question, plainte..." },
            })
            if not input then return end
            TriggerServerEvent(RESOURCE .. ':citizenRequestGov', input[1])
        end
    }

    opts[#opts + 1] = {
        title = "Refaire sa carte d'identité",
        icon = 'id-card',
        description = ("Prix: %s$"):format(Config.Prices.id_card),
        onSelect = function()
            TriggerServerEvent(RESOURCE .. ':reissueIdCard')
        end
    }

    opts[#opts + 1] = {
        title = "Récupérer son permis de conduire",
        icon = 'credit-card',
        description = ("Prix: %s$ (si validé)"):format(Config.Prices.driver_license),
        onSelect = function()
            TriggerServerEvent(RESOURCE .. ':deliverDrivingLicense')
        end
    }

    lib.registerContext({
        id = RESOURCE .. '_reception',
        title = Config.Label .. ' - Accueil',
        options = opts
    })
    lib.showContext(RESOURCE .. '_reception')
end

-- =========================
--  INIT ZONES / PED / BLIPS
-- =========================
CreateThread(function()
    while not ESX.IsPlayerLoaded() do Wait(250) end

    -- Blip bureau
    if Config.Blips.enabled and Config.Blips.office then
        local c = Config.Locations.reception.coords
        local b = AddBlipForCoord(c.x, c.y, c.z)
        SetBlipSprite(b, Config.Blips.office.sprite)
        SetBlipColour(b, Config.Blips.office.color)
        SetBlipScale(b, Config.Blips.office.scale)
        SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(Config.Blips.office.label)
        EndTextCommandSetBlipName(b)
    end

    -- PED accueil (citoyens)
    if Config.Locations.reception.enabled then
        local p = Config.Locations.reception
        RequestModel(p.model)
        while not HasModelLoaded(p.model) do Wait(50) end

        local ped = CreatePed(4, p.model, p.coords.x, p.coords.y, p.coords.z - 1.0, p.heading, false, true)
        SetEntityInvincible(ped, true)
        FreezeEntityPosition(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)

        exports.ox_target:addLocalEntity(ped, {
            {
                name = RESOURCE .. ':reception',
                label = p.label,
                icon = 'fa-solid fa-landmark',
                distance = Config.TargetDistance,
                onSelect = openReceptionMenu
            }
        })
    end

    -- Stash commun
    if Config.Locations.stashShared.enabled then
        local s = Config.Locations.stashShared
        exports.ox_target:addSphereZone({
            coords = s.coords,
            radius = 1.6,
            options = {
                {
                    name = RESOURCE .. ':stash_shared',
                    label = s.label,
                    icon = 'fa-solid fa-vault',
                    distance = Config.TargetDistance,
                    canInteract = isGov,
                    onSelect = function()
                        exports.ox_inventory:openInventory('stash', s.stashId)
                    end
                }
            }
        })
    end

    -- ✅ Stash personnel (owner-based) => OPEN AVEC owner sinon "vous ne pouvez pas ouvrir cet inventaire"
    if Config.Locations.stashPersonal.enabled then
        local s = Config.Locations.stashPersonal
        exports.ox_target:addSphereZone({
            coords = s.coords,
            radius = 1.6,
            options = {
                {
                    name = RESOURCE .. ':stash_personal',
                    label = s.label,
                    icon = 'fa-solid fa-user-lock',
                    distance = Config.TargetDistance,
                    canInteract = isGov,
                    onSelect = function()
                        local owner = lib.callback.await(RESOURCE .. ':getIdentifier', false)
                        if not owner then
                            return Notify('Coffre', "Impossible de récupérer ton identifiant.", 'error')
                        end

                        exports.ox_inventory:openInventory('stash', {
                            id = s.stashId,
                            owner = owner
                        })
                    end
                }
            }
        })
    end

    -- Boss menu
    if Config.Locations.boss.enabled then
        local b = Config.Locations.boss
        exports.ox_target:addSphereZone({
            coords = b.coords,
            radius = 1.6,
            options = {
                {
                    name = RESOURCE .. ':boss',
                    label = b.label,
                    icon = 'fa-solid fa-crown',
                    distance = Config.TargetDistance,
                    canInteract = isBoss,
                    onSelect = function()
                        TriggerServerEvent(RESOURCE .. ':requestBossMenu')
                    end
                }
            }
        })
    end

    -- Menu gouvernement
    if Config.Locations.govMenu.enabled then
        local m = Config.Locations.govMenu
        exports.ox_target:addSphereZone({
            coords = m.coords,
            radius = 1.8,
            options = {
                {
                    name = RESOURCE .. ':gov_menu',
                    label = m.label,
                    icon = 'fa-solid fa-scale-balanced',
                    distance = Config.TargetDistance,
                    canInteract = isGov,
                    onSelect = openGovMenu
                }
            }
        })
    end
end)
