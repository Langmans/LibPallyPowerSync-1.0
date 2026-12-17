-- Sending (lib:Send): every addon that embeds the library shares one copy, so a text two of them send
-- about the same thing goes out once.

describe("sending", function()
    local client, lib
    before_each(function()
        client = NewClient()
        lib = client.lib
    end)
    ---The texts that went out, in order.
    local function texts()
        local out = {}
        for _, sent in ipairs(client.sent) do
            out[#out + 1] = sent[2]
        end
        return out
    end

    it("goes on PallyPower's prefix, through the game", function()
        assert.is_true(lib:Send("REQ", "RAID"))
        assert.are.same({ { "PLPWR", "REQ", "RAID" } }, client.sent)
    end)

    it("through ChatThrottleLib when it is there", function()
        client = NewClient({ throttle = true })
        client.lib:Send("ASSIGN Bo 1 2", "WHISPER", "Al")
        assert.are.same({ { "PLPWR", "ASSIGN Bo 1 2", "WHISPER", "Al", "NORMAL" } }, client.sent)
    end)

    it("once when two addons send the same about the same thing", function()
        lib:Send("ASSIGN Bo 1 2", "RAID")
        lib:Send("AASSIGN Bo 1", "RAID")
        assert.is_false(LibStub("LibPallyPowerSync-1.0"):Send("ASSIGN Bo 1 2", "RAID"), "the other addon")
        assert.is_false(lib:Send("AASSIGN Bo 1", "RAID"))
        assert.are.same({ "ASSIGN Bo 1 2", "AASSIGN Bo 1" }, texts())
    end)

    it("again on another channel, after a second, or once something else was said about it", function()
        lib:Send("ASSIGN Bo 1 2", "RAID")
        lib:Send("ASSIGN Bo 1 2", "PARTY")
        lib:Send("ASSIGN Bo 1 3", "RAID")
        lib:Send("ASSIGN Bo 1 2", "RAID")
        lib:Send("ASSIGN Bo 2 2", "RAID")
        client.time = client.time + 1
        lib:Send("ASSIGN Bo 2 2", "RAID")
        assert.are.same(
            { "ASSIGN Bo 1 2", "ASSIGN Bo 1 2", "ASSIGN Bo 1 3", "ASSIGN Bo 1 2", "ASSIGN Bo 2 2", "ASSIGN Bo 2 2" },
            texts()
        )
    end)

    it("tells a row, a status and single players apart by whom they are about", function()
        for _, text in ipairs({
            "PASSIGN Bo@1nnnnnnnn",
            "PASSIGN Al@1nnnnnnnn",
            "FREEASSIGN YES | SYMCOUNT 2 | COOLDOWNS:n:n:n:n",
            "NASSIGN Bo 1 Cy 2",
            "PASSIGN Bo@1nnnnnnnn",
            "FREEASSIGN YES | SYMCOUNT 2 | COOLDOWNS:n:n:n:n",
            "NASSIGN Bo 1 Cy 2",
            -- Bo's single players are one subject: after another text about them, this one goes again.
            "NASSIGN Bo 1 Di 2",
            "NASSIGN Bo 1 Cy 2",
        }) do
            lib:Send(text, "RAID")
        end
        assert.are.equal(6, #client.sent)
    end)

    it("remembers a few keys per paladin, not every text", function()
        for i = 1, 20 do
            lib:Send(("NASSIGN Bo 1 Player%d 2"):format(i), "RAID")
            lib:Send(("ASSIGN Bo 1 %d"):format(i % 3), "RAID")
        end
        local keys = 0
        for _ in pairs(lib.sent) do
            keys = keys + 1
        end
        assert.are.equal(2, keys)
    end)

    it("keeps what went out when a newer copy of the library loads", function()
        lib:Send("REQ", "RAID")
        local sent = lib.sent
        LoadLibrary()
        assert.are.equal(sent, LibStub("LibPallyPowerSync-1.0").sent)
    end)
end)
