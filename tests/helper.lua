-- Loaded once by busted before the spec files (see .busted), from the repository root. The library touches
-- the game only through LibStub, GetTime and the two ways to send an addon message, so this is the whole
-- test client.

---Runs the library's file, as an addon that embeds it does.
function LoadLibrary()
    assert(loadfile("LibPallyPowerSync-1.0.lua"))("LibPallyPowerSync-1.0", {})
end

---A fresh client with the library loaded. client.sent: what went out, { prefix, text, channel, target,
---priority }; client.time: the clock. throttle: ChatThrottleLib is loaded.
---@param opts { throttle: boolean? }?
---@return { lib: LibPallyPowerSync, sent: table[], time: number }
function NewClient(opts)
    local client = { sent = {}, time = 100 }
    LibStub, ChatThrottleLib = nil, nil
    function GetTime()
        return client.time
    end
    C_ChatInfo = {
        SendAddonMessage = function(prefix, text, channel, target)
            table.insert(client.sent, { prefix, text, channel, target })
        end,
    }
    if opts and opts.throttle then
        ChatThrottleLib = {
            SendAddonMessage = function(_, priority, prefix, text, channel, target)
                table.insert(client.sent, { prefix, text, channel, target, priority })
            end,
        }
    end
    dofile("Libs/LibStub/LibStub.lua")
    LoadLibrary()
    client.lib = LibStub("LibPallyPowerSync-1.0") --[[@as LibPallyPowerSync]]
    return client
end
