Config = {}

-- =========================
--  GENERAL (duplication)
-- =========================
Config.JobName = 'gouv_blaine'
Config.Label = 'Gouvernement Blaine County'

-- grade_name requis (boss)
Config.RequiredGrade = {
    bossmenu = 'boss'
}

Config.TargetDistance = 2.0

-- =========================
--  ENTREPRISES (menu gov)
-- =========================
Config.Companies = {
    { label = 'Pearl', society = 'society_pearl' },
    { label = 'LSCustom', society = 'society_lscustom' },
    { label = 'LS Custom', society = 'society_lscustom' },
}

-- =========================
--  ANNONCES
-- =========================
Config.Announcements = {
    enabled = true,
    cooldownSeconds = 30,
    prefix = '[GOUVERNEMENT]'
}

-- =========================
--  ITEMS (ox_inventory)
-- =========================
Config.Items = {
    id_card = 'carteidentiter',
    driver_license = 'driver_license'
}

-- =========================
--  TARIFS
-- =========================
Config.Prices = {
    id_card = 250,
    driver_license = 250
}

-- =========================
--  LICENCES (esx_license)
-- =========================
Config.Licenses = {
    enabled = true,        -- si tu utilises esx_license
    drivingType = 'drive'  -- type dans user_licenses
}

-- =========================
--  BLIPS
-- =========================
Config.Blips = {
    enabled = true,
    office = {
        sprite = 419,
        color = 2,
        scale = 0.8,
        label = 'Gouvernement - Bureau'
    }
}

-- =========================
--  POINTS / PED / STASH
-- =========================
Config.Locations = {
    -- PED ACCUEIL (citoyens)
    reception = {
        enabled = true,
        model = `s_m_m_highsec_01`,
        coords = vec3(351.1367, 6634.0425, 28.7502),
        heading = 90.0,
        label = 'Accueil - Gouvernement'
    },

    -- MENU GOUVERNEMENT (employés)
    govMenu = {
        enabled = true,
        coords = vec3(356.4011, 6648.6333, 33.1656),
        label = 'Menu Gouvernement'
    },

    -- STASH COMMUN
    stashShared = {
        enabled = true,
        coords = vec3(342.8865, 6652.3228, 28.7503),
        stashId = 'gov_blaine_shared',
        label = 'Coffre commun',
        slots = 120,
        weight = 800000
    },

    -- STASH PERSONNEL (1 par joueur)
    -- ✅ IMPORTANT: stash owner-based (ox_inventory)
    stashPersonal = {
        enabled = true,
        coords = vec3(344.20, 6652.10, 28.75),
        stashId = 'gov_blaine_personal',
        label = 'Coffre personnel',
        slots = 60,
        weight = 250000
    },

    -- BOSS MENU
    boss = {
        enabled = true,
        coords = vec3(354.6282, 6648.6895, 33.1656),
        label = 'Boss Menu'
    },

    -- ❌ GARAGE SUPPRIMÉ
}