-- LibPallyPowerSync-1.0: PallyPower's addon messages (prefix PLPWR), as texts to send and received texts as
-- tables: what a paladin knows, which aura they hold and whom they bless. It knows the format, not who may
-- do what, and sends nothing itself.
--
--   local codec = LibStub("LibPallyPowerSync-1.0"):NewCodec({ classes = lib.CLASSES_ERA })
--   C_ChatInfo.SendAddonMessage(lib.PREFIX, codec.Assign("Bo", "WARRIOR", "might"), "RAID")
--   local message = codec.Decode(text) -- { kind = "assign", name = "Bo", class = "WARRIOR", key = "might" }

-- MINOR goes up by one with every new feature, and a release's tag is the MINOR it ships (README).
local MAJOR, MINOR = "LibPallyPowerSync-1.0", 2

---@type LibPallyPowerSync?
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

---A table with each value under itself.
---@param values string[]
---@return table<string, string>
local function SelfKeyed(values)
    local enum = {}
    for _, value in ipairs(values) do
        enum[value] = value
    end
    return enum
end

lib.PREFIX = "PLPWR"
lib.REQ = "REQ"
lib.CLEAR = "CLEAR"
lib.kinds = SelfKeyed({
    "self",
    "auras",
    "assign",
    "passign",
    "massign",
    "aassign",
    "nassign",
    "status",
    "req",
    "clear",
    "leader",
})
local kinds = lib.kinds

-- The classes in PallyPower's order. Its ninth is the pets on Classic Era, where no paladin groups with a
-- shaman, and the shamans on WoW: Forever, where pets can't be blessed.
lib.CLASSES_ERA = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "PET" }
lib.CLASSES_FOREVER = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
-- The blessings and auras by their number in the messages.
lib.BLESSINGS = { wisdom = 1, might = 2, kings = 3, salvation = 4, light = 5, sanctuary = 6 }
lib.AURAS = { devotion = 1, retribution = 2, concentration = 3, shadow = 4, frost = 5, fire = 6, sanctity = 7 }

-- The spells whose cooldowns a paladin tells, in the order of the status line.
lib.COOLDOWNS = { "layOnHands", "divineIntervention" }

local MAX_LENGTH = 255
local MAX_OVERRIDES = 5 -- to one message, as PallyPower does
local BLESSING_SLOTS, AURA_SLOTS = 6, 7
-- Seconds in which the same text about the same thing goes out once, however many addons send it.
local ONCE_TIME = 1

-- Every addon that embeds the library shares this one copy, and so this memory of what went out:
-- channel and subject -> the last text and when.
lib.sent = lib.sent or {}

---What a message is about, so that a newer one about it is never held back: the message's word, and for
---one that names a paladin and maybe a class, those too. The number at the end is what changes. Kept
---this coarse, the memory holds at most a few keys per paladin.
---@param text string
---@return string
local function Subject(text)
    local word = text:match("^(%u+)") or ""
    if word == "ASSIGN" or word == "MASSIGN" or word == "AASSIGN" then return (text:gsub(" %d+$", "")) end
    if word == "PASSIGN" then return text:match("^[^@]*") end
    if word == "NASSIGN" then return text:match("^NASSIGN %S+") or word end
    return word
end

---Sends a text on the prefix, unless the same one about the same thing went out on that channel in the
---last second, from this addon or another that embeds the library. Through ChatThrottleLib when it is
---loaded.
---@param text string
---@param channel string "PARTY", "RAID", "INSTANCE_CHAT" or "WHISPER"
---@param target string? who, for a whisper
---@return boolean sent
function lib:Send(text, channel, target)
    local key = channel .. "\0" .. (target or "") .. "\0" .. Subject(text)
    local last, now = self.sent[key], GetTime()
    if last and last.text == text and now - last.at < ONCE_TIME then return false end
    self.sent[key] = last or {}
    self.sent[key].text, self.sent[key].at = text, now
    if ChatThrottleLib then
        ChatThrottleLib:SendAddonMessage("NORMAL", self.PREFIX, text, channel, target)
    else
        C_ChatInfo.SendAddonMessage(self.PREFIX, text, channel, target)
    end
    return true
end

---@param numbers table<string, number>
---@return table<number, string>
local function ByNumber(numbers)
    ---@type table<number, string>
    local out = {}
    for key, number in pairs(numbers) do
        out[number] = key
    end
    return out
end

-- NASSIGN splits its fields on spaces, so a name's own space goes as an underscore, which no name has.
---@param name string
---@return string
local function Packed(name)
    return (name:gsub(" ", "_"))
end

---@param name string
---@return string
local function Unpacked(name)
    return (name:gsub("_", " "))
end

---"<name> <number>": the name may have a space of its own, so the last word is the number.
---@param rest string
---@return string? name
---@return number number
local function NameAndNumber(rest)
    local name, number = rest:match("^(.+) (%d)$")
    return name, tonumber(number) or 0
end

---A codec for one client: the classes it has in PallyPower's order, and the blessings and auras it knows.
---Keys outside these are never written, and read as nothing.
---@param options LibPallyPowerSyncOptions
---@return LibPallyPowerSyncCodec
function lib:NewCodec(options)
    local classes = options.classes
    local blessingNumber = options.blessings or lib.BLESSINGS
    local auraNumber = options.auras or lib.AURAS
    local blessingByNumber, auraByNumber = ByNumber(blessingNumber), ByNumber(auraNumber)
    ---@type table<string, number>
    local classNumber = {}
    for number, class in ipairs(classes) do
        classNumber[class] = number
    end

    local codec = { PREFIX = lib.PREFIX, REQ = lib.REQ, CLEAR = lib.CLEAR, kinds = kinds } --[[@as LibPallyPowerSyncCodec]]

    ---Rank and talent points per slot, a hex digit each, "nn" for a spell they don't know.
    ---@param known table<string, LibPallyPowerSyncKnown>
    ---@param byNumber table<number, string>
    ---@param slots number
    ---@return string
    local function Pairs(known, byNumber, slots)
        ---@type string[]
        local out = {}
        for slot = 1, slots do
            local spell = known[byNumber[slot] or ""]
            out[slot] = spell and ("%x%x"):format(spell.rank, spell.talent) or "nn"
        end
        return table.concat(out)
    end

    ---@param text string
    ---@param byNumber table<number, string>
    ---@return table<string, LibPallyPowerSyncKnown>
    local function ReadPairs(text, byNumber)
        ---@type table<string, LibPallyPowerSyncKnown>
        local known = {}
        local slot = 0
        for pair in text:gmatch("..") do
            slot = slot + 1
            local key, rank = byNumber[slot], tonumber(pair:sub(1, 1), 16)
            if key and rank then known[key] = { rank = rank, talent = tonumber(pair:sub(2), 16) or 0 } end
        end
        return known
    end

    ---The number of a blessing or aura, 0 for none.
    ---@param numbers table<string, number>
    ---@param key string?
    ---@return number
    local function Number(numbers, key)
        return key and numbers[key] or 0
    end

    ---A blessing per class, a digit each, "n" for none.
    ---@param assign table<string, string>
    ---@return string
    local function Digits(assign)
        ---@type string[]
        local out = {}
        for number, class in ipairs(classes) do
            local key = assign[class]
            out[number] = key and tostring(Number(blessingNumber, key)) or "n"
        end
        return table.concat(out)
    end

    ---@param text string
    ---@return table<string, string>
    local function ReadDigits(text)
        ---@type table<string, string>
        local assign = {}
        for number, class in ipairs(classes) do
            assign[class] = blessingByNumber[tonumber(text:sub(number, number)) or 0]
        end
        return assign
    end

    ---What a paladin can bless and whom they are assigned.
    ---@param known table<string, LibPallyPowerSyncKnown>
    ---@param assign table<string, string>
    ---@return string
    function codec.Self(known, assign)
        return "SELF " .. Pairs(known, blessingByNumber, BLESSING_SLOTS) .. "@" .. Digits(assign)
    end

    ---@param known table<string, LibPallyPowerSyncKnown>
    ---@param aura string? the one held
    ---@return string
    function codec.Auras(known, aura)
        return "ASELF " .. Pairs(known, auraByNumber, AURA_SLOTS) .. "@" .. Number(auraNumber, aura)
    end

    ---@param name string
    ---@param class string one of the codec's classes
    ---@param key string? nil for none
    ---@return string
    function codec.Assign(name, class, key)
        return ("ASSIGN %s %d %d"):format(name, classNumber[class], Number(blessingNumber, key))
    end

    ---A paladin's blessing for every class at once.
    ---@param name string
    ---@param assign table<string, string>
    ---@return string
    function codec.Row(name, assign)
        return "PASSIGN " .. name .. "@" .. Digits(assign)
    end

    ---@param name string
    ---@param aura string? nil for none
    ---@return string
    function codec.Aura(name, aura)
        return ("AASSIGN %s %d"):format(name, Number(auraNumber, aura))
    end

    ---A paladin's blessings for single players, in as many messages as it takes. A player of a class the
    ---codec has not is left out.
    ---@param name string
    ---@param list LibPallyPowerSyncOverride[]
    ---@return string[]
    function codec.Overrides(name, list)
        ---@type string[]
        local texts = {}
        local text, entries = "", 0
        for _, override in ipairs(list) do
            local class = classNumber[override.class]
            if class then
                local entry = ("%s %d %s %d"):format(
                    Packed(name),
                    class,
                    Packed(override.player),
                    Number(blessingNumber, override.key)
                )
                if entries == 0 or entries == MAX_OVERRIDES or #text + 1 + #entry > MAX_LENGTH then
                    text, entries = "NASSIGN " .. entry, 1
                    texts[#texts + 1] = text
                else
                    text, entries = text .. "@" .. entry, entries + 1
                    texts[#texts] = text
                end
            end
        end
        return texts
    end

    -- PallyPower takes a paladin's cooldowns only once after each SELF of theirs: send that before a new status.
    ---@param free boolean whether anyone may change this paladin's assignments
    ---@param symbols number of Kings
    ---@param cooldowns table<string, LibPallyPowerSyncCooldown>? by spell, without those that are not known
    ---@return string
    function codec.Status(free, symbols, cooldowns)
        local text = ("FREEASSIGN %s | SYMCOUNT %d | COOLDOWNS"):format(free and "YES" or "NO", symbols)
        for _, spell in ipairs(lib.COOLDOWNS) do
            local cooldown = cooldowns and cooldowns[spell]
            text = text .. (cooldown and (":%d:%d"):format(cooldown.total, math.ceil(cooldown.left)) or ":n:n")
        end
        return text
    end

    -- Received texts: each reader gets what follows the message's word.
    ---@type table<string, fun(rest: string): table?>
    local readers = {}

    function readers.REQ()
        return { kind = kinds.req }
    end

    ---@param rest string
    ---@return table?
    function readers.CLEAR(rest)
        return { kind = kinds.clear, keepAuras = rest == "SKIP" }
    end

    ---@param rest string
    ---@return table?
    function readers.PPLEADER(rest)
        return { kind = kinds.leader, name = rest }
    end

    ---@param rest string
    ---@return table?
    function readers.SELF(rest)
        local known, assign = rest:match("^([%xn]+)@([%dn]*)$")
        if not known then return nil end
        return { kind = kinds.self, known = ReadPairs(known, blessingByNumber), assign = ReadDigits(assign or "") }
    end

    ---@param rest string
    ---@return table?
    function readers.ASELF(rest)
        local known, aura = rest:match("^([%xn]+)@(%d)$")
        if not known then return nil end
        return { kind = kinds.auras, known = ReadPairs(known, auraByNumber), aura = auraByNumber[tonumber(aura) or 0] }
    end

    ---@param rest string
    ---@return table?
    function readers.ASSIGN(rest)
        local front, number = NameAndNumber(rest)
        local name, class = NameAndNumber(front or "")
        if not name or not classes[class] then return nil end
        return { kind = kinds.assign, name = name, class = classes[class], key = blessingByNumber[number] }
    end

    ---@param rest string
    ---@return table?
    function readers.PASSIGN(rest)
        local name, assign = rest:match("^(.+)@([%dn]*)$")
        if not name then return nil end
        return { kind = kinds.passign, name = name, assign = ReadDigits(assign or "") }
    end

    ---@param rest string
    ---@return table?
    function readers.MASSIGN(rest)
        local name, number = NameAndNumber(rest)
        if not name then return nil end
        return { kind = kinds.massign, name = name, key = blessingByNumber[number] }
    end

    ---@param rest string
    ---@return table?
    function readers.AASSIGN(rest)
        local name, number = NameAndNumber(rest)
        if not name then return nil end
        return { kind = kinds.aassign, name = name, aura = auraByNumber[number] }
    end

    -- An entry for a blessing this codec has not (Sacrifice, say) is left out: read as none, it would take
    -- away the one there is.
    ---@param rest string
    ---@return table?
    function readers.NASSIGN(rest)
        ---@type LibPallyPowerSyncOverride[]
        local entries = {}
        for entry in rest:gmatch("[^@]+") do
            local name, class, player, number = entry:match("^(%S+) (%d+) (%S+) (%d+)$")
            local className, id = classes[tonumber(class) or 0], tonumber(number) or 0
            if name and player and className and (id == 0 or blessingByNumber[id]) then
                entries[#entries + 1] = {
                    name = Unpacked(name),
                    class = className,
                    player = Unpacked(player),
                    key = blessingByNumber[id],
                }
            end
        end
        return { kind = kinds.nassign, entries = entries }
    end

    ---@param rest string
    ---@return table<string, LibPallyPowerSyncCooldown>?
    local function ReadCooldowns(rest)
        local parts = { rest:match("COOLDOWNS:([^:]*):([^:]*):([^:]*):([^:]*)$") }
        if #parts == 0 then return nil end
        local cooldowns = {} ---@type table<string, LibPallyPowerSyncCooldown>
        for index, spell in ipairs(lib.COOLDOWNS) do
            local total, left = tonumber(parts[2 * index - 1]), tonumber(parts[2 * index])
            if total and left then cooldowns[spell] = { total = total, left = left } end
        end
        return cooldowns
    end

    ---@param rest string
    ---@return table?
    function readers.FREEASSIGN(rest)
        return {
            kind = kinds.status,
            free = rest:find("^YES") ~= nil,
            symbols = tonumber(rest:match("SYMCOUNT (%d+)")),
            cooldowns = ReadCooldowns(rest),
        }
    end

    ---A received text as a table, or nil for one that is none of PallyPower's.
    ---@param text string
    ---@return LibPallyPowerSyncMessage?
    function codec.Decode(text)
        local word, rest = text:match("^(%u+) ?(.*)$")
        local reader = readers[word or ""]
        if not reader then return nil end
        return reader(rest or "") --[[@as LibPallyPowerSyncMessage?]]
    end

    return codec
end
