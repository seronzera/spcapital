-- Configuração do Projeto ET (Fort Zancudo). Spec: docs/sp-capital-rp/specs/fort-zancudo-projeto-et.md
-- ATENÇÃO: coordenadas aproximadas a partir de referências do mapa — conferir no staging com /coords (spec §10).
SPCZ = SPCZ or {}

local function v(x, y, z, h) return { x = x, y = y, z = z, h = h or 0.0 } end

SPCZ.Config = {
    Base = v(-2150.0, 3100.0, 32.8),
    SpawnRadius = 450.0,   -- NPCs ambientes nascem dentro deste raio
    DespawnRadius = 550.0, -- e somem fora deste
    NearBaseRadius = 600.0,-- validação de eventos do cliente (avistamento, morte de soldado)

    -- Escotilha escondida (sem blip) e a instalação subterrânea (interior do bunker do jogo base)
    Hatch = v(-2023.5, 3385.0, 31.2),
    HatchRadius = 1.5,
    Underground = {
        Interior = v(899.55, -3246.04, -98.05),  -- referência do interior (GetInteriorAtCoords)
        Arrival = v(893.0, -3245.0, -98.27, 90.0),
        Exit = v(-2021.8, 3386.6, 31.2, 140.0),  -- ao subir a escada, volta ao lado da escotilha
        Ladder = v(891.5, -3245.0, -98.27),
        LeftRadius = 200.0,  -- marcado no subsolo e mais longe que isso do interior = saiu por outro caminho
        EntitySets = { 'Bunker_Style_C', 'standard_bunker_set', 'security_upgrade', 'Office_Upgrade_set', 'gun_range_lights', 'Gun_schematic_set' },
    },

    -- Sala de interrogatório (instância por jogador: SPC.Buckets.zancudo(source) do spc_core = 400000 + source; specs/spc_core.md §8.1)
    Interrogation = {
        Room = v(906.5, -3230.0, -98.29, 180.0), BucketBase = 400000,
        SceneMs = 45 * 1000,         -- cena visível com o interrogador no começo de cada noite
        QuestionsPerNight = 4, QuestionMs = 8000,
        RansomNoticeMs = 10 * 1000,  -- aviso discreto do resgate no começo de cada noite
        RansomHoldMs = 2000,         -- segurar E por 2 s para pagar
        Interrogators = { human = 's_m_m_highsec_01', alien = 's_m_m_movalien_01' },
        Questions = {
            'Quem te mandou aqui?', 'Como você descobriu a escotilha?', 'Para quem você trabalha?',
            'Quem é o seu líder?', 'Qual era o plano?', 'Você veio para matar alguém?',
            'Quantos de vocês sabem disso?', 'Quem mais está com você?',
        },
    },
    ReleasePoint = v(-1560.0, 2770.0, 17.8, 230.0),   -- estrada fora do portão principal
    HospitalPoint = v(298.6, -584.5, 43.3, 70.0),      -- até o spc_ems existir

    Alarm = { CooldownMs = 5 * 60 * 1000, SirenMs = 90 * 1000, SoundName = 'PORT_OF_LS_HEIST_FORT_ZANCUDO_ALARMS' },
    Spot = { Distance = 25.0, SeeMs = 2000, RadioMs = 4000 },
    Chase = {
        MaxSimultaneous = 3, MaxMs = 8 * 60 * 1000,
        EscapeDistance = 2500.0, EscapeHoldMs = 60 * 1000,
        CaptureHealth = 120, -- vida (100–200 do GTA) abaixo da qual o perseguido é capturado em vez de morrer
        UfoBeamMs = 5000, UfoBeamRadius = 15.0,
        Stars = 5,
    },
    -- Área restrita (polígono X/Y aproximado do muro da base) e teto do espaço aéreo controlado
    Restricted = {
        Polygon = {
            { x = -1590.0, y = 2770.0 }, { x = -1700.0, y = 3380.0 }, { x = -2150.0, y = 3520.0 },
            { x = -2750.0, y = 3480.0 }, { x = -3260.0, y = 3360.0 }, { x = -3320.0, y = 3120.0 },
            { x = -2900.0, y = 2960.0 }, { x = -2400.0, y = 2820.0 }, { x = -1900.0, y = 2740.0 },
        },
        Ceiling = 1500.0,
    },
    -- Quem entra livre: polícia (pmc, pciv, prc), SAMU (ems) e bombeiro (fire), em serviço
    ExemptDuty = { 'pmc', 'pciv', 'prc', 'ems', 'fire' },
    Visit = {
        PriceReais = 1000, DurationSec = 60 * 60,
        Desk = v(-1585.6, 2791.4, 16.9, 230.0),          -- recepção do Exército no portão principal
        DeskModel = 's_m_m_marine_01',
    },
    Intruder = { WarnMs = 10 * 1000, SeeDistance = 60.0 },
    FarSkipDistance = 5000.0, -- jogadores mais longe que isso da base (e sem visita/aviso/sobrevoo) não são conferidos no laço
    Overflight = { WarnMs = 20 * 1000, Jets = 2, JetSpawnDistance = 1500.0, GraceMs = 15 * 1000, MinZ = 60.0 }, -- MinZ: abaixo disso a aeronave está pousada
    Army = {
        Squad = 4, CaptureDistance = 4.0, RestrainMs = 3000, SurrenderMs = 3000,
        ConductTimeoutMs = 4 * 60 * 1000,               -- condução não pode travar ninguém
        IntrusionArticles = { 606 }, IntrusionReason = 'Invasão de área militar (Fort Zancudo)',
        AssaultArticles = { 401, 104 }, AssaultReason = 'Desacato e agressão a militar (Fort Zancudo)',
        Vehicles = { ground = 'crusader', air = 'valkyrie' },
    },
    -- Resistência dos alienígenas: tiros na cabeça OU no corpo
    Toughness = { common = { Head = 2, Body = 8 }, leader = { Head = 5, Body = 20 } },
    HeadComponents = { [20] = true },                    -- componente de acerto "cabeça" no weaponDamageEvent
    Npc = { CorpseMs = 60 * 1000, SpawnCheckMs = 2000 },
    Lab = { Ammo = 30, Stock = 4, GrabMs = 4000 },       -- células por pega; pegas até a próxima reposição
    Ceremony = { FuneralMs = 90 * 1000, AppointMs = 60 * 1000 },
    Ufos = 3,
    Nights = 3,
    NightMinutes = 4,
    RansomReais = 100000,
    Funeral = { CooldownMs = 5 * 60 * 1000, RespawnMs = 10 * 60 * 1000, ReportCooldownMs = 10 * 1000, Spot = v(-2340.0, 3230.0, 32.8, 240.0) },

    -- Pistas: id → local e texto. As dicas sobem de nível conforme a quantidade encontrada.
    Clues = {
        flyer_centro   = { coords = v(195.2, -934.0, 30.7),   title = 'Panfleto colado no poste', text = 'ALIENÍGENAS NO FORT ZANCUDO. ELES ESTÃO ENTRE NÓS. NÃO ACREDITE NO EXÉRCITO.' },
        flyer_paulista = { coords = v(300.0, 180.0, 104.0),   title = 'Panfleto rasgado', text = 'ALIENÍGENAS NO FORT ZANCUDO. Vi luzes saindo do chão perto dos hangares.' },
        flyer_litoral  = { coords = v(-1640.0, -1010.0, 13.0),title = 'Panfleto molhado', text = 'ALIENÍGENAS NO FORT ZANCUDO! Meu primo é soldado. Ele sumiu.' },
        flyer_leste    = { coords = v(100.0, -1930.0, 21.0),  title = 'Panfleto no muro', text = 'ALIENÍGENAS NO FORT ZANCUDO. Eles treinam eles. TREINAM.' },
        flyer_serra    = { coords = v(1960.0, 3740.0, 32.3),  title = 'Panfleto no mercadinho', text = 'ALIENÍGENAS NO FORT ZANCUDO. Ouvi uma sirene que não era daqui.' },
        flyer_porto    = { coords = v(-150.0, 6300.0, 31.5),  title = 'Panfleto no cais', text = 'ALIENÍGENAS NO FORT ZANCUDO. Procure onde a grama não cresce.' },
        lousa          = { coords = v(-2353.0, 3255.0, 32.8), title = 'Lousa da sala de briefing', text = 'PLANEJAMENTO PROS ETs\n1. Adaptação ao ar\n2. Condicionamento físico\n3. Disciplina e obediência\n4. Treino com armamento XR-9\n5. "Super alienígenas" a serviço da nação' },
        pagina_hangar  = { coords = v(-1825.0, 2975.0, 32.8), title = 'Página rasgada', text = 'RECRUTAS: X-01 (apto) · X-02 (agressivo) · X-03 (aprendeu bilhar) · X-04 (fugiu? NÃO RELATAR)' },
        radio_torre    = { coords = v(-2357.0, 3249.0, 92.9), title = 'Rádio da torre', text = '"...unidade X, retornar ao setor 4... a escotilha fica atrás do... [chiado]"' },
        pegadas        = { coords = v(-2026.0, 3383.0, 31.2), title = 'Pegadas estranhas', text = 'Marcas de pés com três dedos levam até um ponto no chão... e somem.' },
    },
    ClueHints = {
        [3] = 'Os panfletos falam de hangares. Talvez valha a pena olhar a base de perto.',
        [6] = 'Alguém na torre falou em "setor 4" e numa escotilha. Ela fica no lado norte da base.',
        [9] = 'As pegadas terminam perto de um ponto no chão atrás dos hangares do norte.',
    },

    Texts = {
        Sessions = { 'drip', 'room' }, -- gota na testa · sala apertada sem dormir
    },
}
