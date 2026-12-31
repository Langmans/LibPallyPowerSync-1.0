---@meta
-- Editor-only types for the library. Not listed in the .toc.

---The library, from LibStub("LibPallyPowerSync-1.0").
---@class LibPallyPowerSync
---@field PREFIX string the addon message prefix, PLPWR
---@field REQ string asks every paladin to tell what they have
---@field CLEAR string takes every assignment away
---@field kinds table<string, string> what a decoded message is
---@field CLASSES_ERA string[] PallyPower's classes on Classic Era, the pets ninth
---@field CLASSES_FOREVER string[] the same on WoW: Forever, the shamans ninth
---@field COOLDOWNS string[] the spells of the status line, in its order
---@field BLESSINGS table<string, number> blessing -> its number in the messages
---@field AURAS table<string, number> aura -> its number in the messages
---@field NewCodec fun(self: LibPallyPowerSync, options: LibPallyPowerSyncOptions): LibPallyPowerSyncCodec
---@field Send fun(self: LibPallyPowerSync, text: string, channel: string, target: string?): boolean
---@field sent table<string, { text: string, at: number }> what went out last, by channel and subject

---@class ChatThrottleLibApi
---@field SendAddonMessage fun(self: ChatThrottleLibApi, priority: string, prefix: string, text: string, channel: string, target: string?)

---@type ChatThrottleLibApi?
ChatThrottleLib = nil

---Writes and reads the messages for one client's classes, blessings and auras.
---@class LibPallyPowerSyncCodec
---@field PREFIX string
---@field REQ string
---@field CLEAR string
---@field kinds table<string, string>
---@field Self fun(known: table<string, LibPallyPowerSyncKnown>, assign: table<string, string>): string
---@field Auras fun(known: table<string, LibPallyPowerSyncKnown>, aura: string?): string
---@field Assign fun(name: string, class: string, key: string?): string
---@field Row fun(name: string, assign: table<string, string>): string
---@field Aura fun(name: string, aura: string?): string
---@field Overrides fun(name: string, list: LibPallyPowerSyncOverride[]): string[]
---@field Status fun(free: boolean, symbols: number, cooldowns: table<string, LibPallyPowerSyncCooldown>?): string
---@field Decode fun(text: string): LibPallyPowerSyncMessage?

---@class LibPallyPowerSyncOptions
---@field classes string[] the nine classes in PallyPower's order
---@field blessings? table<string, number> those this client has; all of BLESSINGS without
---@field auras? table<string, number> those this client has; all of AURAS without

---How well a paladin knows a blessing or an aura.
---@class LibPallyPowerSyncKnown
---@field rank number
---@field talent number points in the talent that improves it

---A blessing for one player apart from their class.
---@class LibPallyPowerSyncOverride
---@field name? string the paladin who gives it
---@field player string
---@field class string
---@field key? string nil takes it away

---A received message; which fields it has depends on its kind.
---@class LibPallyPowerSyncCooldown
---@field total number seconds of the whole cooldown, 0 when ready
---@field left number seconds until it is ready

---@class LibPallyPowerSyncMessage
---@field kind string a kinds value
---@field name string
---@field class string
---@field key? string
---@field known table<string, LibPallyPowerSyncKnown>
---@field assign table<string, string>
---@field aura? string
---@field entries LibPallyPowerSyncOverride[]
---@field keepAuras? boolean
---@field free boolean
---@field symbols? number
---@field cooldowns? table<string, LibPallyPowerSyncCooldown> by spell, without those they do not know
