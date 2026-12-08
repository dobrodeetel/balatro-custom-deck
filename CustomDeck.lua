-- Custom Deck (Колода-конструктор)
-- A deck you set up before the run, in this mod's Config tab (Mods > Custom Deck > Config):
--   * one enhancement, one edition and one seal for every card;
--   * random ranks and suits, like the Erratic Deck;
--   * or a random enhancement, edition and seal on each card (then the three above are ignored).
-- Settings are read when a run starts, so a run in progress keeps the cards it was dealt.

local MOD = SMODS.current_mod

local function ru()
  return G.SETTINGS and G.SETTINGS.language == 'ru'
end

local function L(en, ru_text)
  return ru() and ru_text or en
end

-- Lists of what can be chosen, built from the game's pools so other mods' enhancements,
-- editions and seals show up too. Each list is { {key=..., name=...}, ... }.
local function loc_name(set, key)
  local ok, name = pcall(localize, { type = 'name_text', set = set, key = key })
  if ok and type(name) == 'string' and name ~= 'ERROR' then return name end
  return key
end

local function enhancements()
  local t = {}
  for _, c in ipairs(G.P_CENTER_POOLS.Enhanced or {}) do
    t[#t + 1] = { key = c.key, name = loc_name('Enhanced', c.key) }
  end
  return t
end

local function editions()
  local t = {}
  for _, c in ipairs(G.P_CENTER_POOLS.Edition or {}) do
    if c.key ~= 'e_base' then
      t[#t + 1] = { key = c.key, name = loc_name('Edition', c.key) }
    end
  end
  return t
end

local function seals()
  local t = {}
  for _, c in ipairs(G.P_CENTER_POOLS.Seal or {}) do
    t[#t + 1] = { key = c.key, name = loc_name('Other', c.key:lower() .. '_seal') }
  end
  return t
end

local function none_name() return L('None', 'Нет') end

local function name_of(list, key)
  if key == 'none' then return none_name() end
  for _, v in ipairs(list) do
    if v.key == key then return v.name end
  end
  return none_name()
end

local function has(list, key)
  for _, v in ipairs(list) do
    if v.key == key then return true end
  end
  return false
end

local function pick(list, seed)
  if #list == 0 then return nil end
  return pseudorandom_element(list, pseudoseed(seed)).key
end

-- our own deck back: assets/1x/back.png (71x95) and assets/2x/back.png (142x190)
SMODS.Atlas {
  key = 'back',
  path = 'back.png',
  px = 71,
  py = 95,
}

SMODS.Back {
  key = 'custom',
  atlas = 'back',
  pos = { x = 0, y = 0 },
  loc_txt = {
    ['default'] = {
      name = 'Custom Deck',
      text = {
        'Enhancement: {C:attention}#1#{}',
        'Edition: {C:dark_edition}#2#{}',
        'Seal: {C:attention}#3#{}',
        'Random ranks and suits: {C:attention}#4#{}',
        '{C:inactive}Set up in Mods > Custom Deck > Config{}',
      },
    },
    ['ru'] = {
      name = 'Колода-конструктор',
      text = {
        'Улучшение: {C:attention}#1#{}',
        'Выпуск: {C:dark_edition}#2#{}',
        'Печать: {C:attention}#3#{}',
        'Случайные масти и ранги: {C:attention}#4#{}',
        '{C:inactive}Настройка: Моды > Custom Deck > Config{}',
      },
    },
  },
  loc_vars = function(self, info_queue)
    local cfg = MOD.config
    local yes, no = L('Yes', 'Да'), L('No', 'Нет')
    if cfg.random_each then
      local r = L('random on each card', 'случайно на каждой карте')
      return { vars = { r, r, r, cfg.erratic and yes or no } }
    end
    return { vars = {
      name_of(enhancements(), cfg.enhancement),
      name_of(editions(), cfg.edition),
      name_of(seals(), cfg.seal),
      cfg.erratic and yes or no,
    } }
  end,
  apply = function(self, back)
    -- copy the settings now, so changing them mid-run does nothing to this run
    local cfg = {}
    for k, v in pairs(MOD.config) do cfg[k] = v end

    if cfg.erratic then
      -- the deck is built after apply(), so this works just like the Erratic Deck
      G.GAME.starting_params.erratic_suits_and_ranks = true
    end

    local enh, ed, sl = enhancements(), editions(), seals()
    G.E_MANAGER:add_event(Event({
      func = function()
        for _, card in ipairs(G.playing_cards) do
          local e, d, s
          if cfg.random_each then
            e, d, s = pick(enh, 'cdeck_enh'), pick(ed, 'cdeck_ed'), pick(sl, 'cdeck_seal')
          else
            e = has(enh, cfg.enhancement) and cfg.enhancement or nil
            d = has(ed, cfg.edition) and cfg.edition or nil
            s = has(sl, cfg.seal) and cfg.seal or nil
          end
          if e then card:set_ability(G.P_CENTERS[e], nil, true) end
          if d then card:set_edition(d, true, true) end
          if s then card:set_seal(s, true, true) end
        end
        if sendInfoMessage then
          sendInfoMessage(('built %d cards: enhancement=%s edition=%s seal=%s erratic=%s random_each=%s'):format(
            #G.playing_cards, tostring(cfg.enhancement), tostring(cfg.edition), tostring(cfg.seal),
            tostring(cfg.erratic), tostring(cfg.random_each)), 'CustomDeck')
        end
        return true
      end
    }))
  end,
}

-- Config tab ---------------------------------------------------------------------------------

-- one option cycle; the callback stores the chosen key in MOD.config[field]
local function cycle(field, label, list)
  local names, keys, current = { none_name() }, { 'none' }, 1
  for i, v in ipairs(list) do
    names[i + 1] = v.name
    keys[i + 1] = v.key
    if v.key == MOD.config[field] then current = i + 1 end
  end
  local cb = 'cdeck_set_' .. field
  G.FUNCS[cb] = function(args)
    MOD.config[field] = keys[args.to_key] or 'none'
  end
  return { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
    create_option_cycle({
      label = label, options = names, current_option = current, opt_callback = cb,
      w = 4.5, scale = 0.8, colour = G.C.RED,
    }),
  } }
end

local function toggle(field, label)
  return { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
    create_toggle({ label = label, ref_table = MOD.config, ref_value = field, w = 5 }),
  } }
end

local function note(text)
  return { n = G.UIT.R, config = { align = 'cm', padding = 0.05 }, nodes = {
    { n = G.UIT.T, config = { text = text, scale = 0.3, colour = G.C.UI.TEXT_LIGHT } },
  } }
end

MOD.config_tab = function()
  return { n = G.UIT.ROOT, config = { align = 'cm', padding = 0.1, r = 0.1, colour = G.C.BLACK, minw = 8 }, nodes = {
    cycle('enhancement', L('Enhancement (all cards)', 'Улучшение (всем картам)'), enhancements()),
    cycle('edition', L('Edition (all cards)', 'Выпуск (всем картам)'), editions()),
    cycle('seal', L('Seal (all cards)', 'Печать (всем картам)'), seals()),
    toggle('erratic', L('Random ranks and suits (like Erratic Deck)', 'Случайные масти и ранги (как у Неустойчивой)')),
    toggle('random_each', L('Random enhancement, edition and seal on each card', 'Случайные улучшение, выпуск и печать у каждой карты')),
    note(L('When the last switch is on, the three choices above are not used.',
      'Если последний переключатель включён, три выбора сверху не действуют.')),
    note(L('Settings apply to the next new run.', 'Настройки действуют со следующего нового забега.')),
  } }
end
