-- PallyPower's messages: what a codec writes is what PallyPower's ParseMessage reads, and what PallyPower
-- sends a codec reads.

describe("the PLPWR messages", function()
    local lib, codec, kinds
    before_each(function()
        lib = NewClient().lib
        codec = lib:NewCodec({ classes = lib.CLASSES_FOREVER })
        kinds = lib.kinds
    end)

    it("SELF: ranks and talents in hex, then a blessing per class", function()
        local known = { might = { rank = 7, talent = 5 }, kings = { rank = 1, talent = 0 } }
        local text = codec.Self(known, { WARRIOR = "kings", SHAMAN = "might" })
        assert.are.equal("SELF nn7510nnnnnn@3nnnnnnn2", text)
        local message = codec.Decode(text)
        assert.are.equal(kinds.self, message.kind)
        assert.are.same(known, message.known)
        assert.are.same({ WARRIOR = "kings", SHAMAN = "might" }, message.assign)
    end)

    it("ASELF: the auras, and the one held", function()
        local known = { devotion = { rank = 7, talent = 0 }, fire = { rank = 3, talent = 0 } }
        local text = codec.Auras(known, "fire")
        assert.are.equal("ASELF 70nnnnnnnn30nn@6", text)
        local message = codec.Decode(text)
        assert.are.same(known, message.known)
        assert.are.equal("fire", message.aura)
        assert.is_nil(codec.Decode("ASELF nnnnnnnnnnnnnn@0").aura)
    end)

    it("keep the last word and number apart from a name with a space", function()
        assert.are.equal("ASSIGN Aldo Dawn 1 3", codec.Assign("Aldo Dawn", "WARRIOR", "kings"))
        assert.are.same(
            { kind = kinds.assign, name = "Aldo Dawn", class = "WARRIOR", key = "kings" },
            codec.Decode("ASSIGN Aldo Dawn 1 3")
        )
        assert.are.same({ kind = kinds.assign, name = "Bo", class = "MAGE" }, codec.Decode("ASSIGN Bo 7 0"))
        assert.are.same({ kind = kinds.massign, name = "Bo Lee", key = "might" }, codec.Decode("MASSIGN Bo Lee 2"))
        assert.are.same({ kind = kinds.aassign, name = "Bo Lee", aura = "devotion" }, codec.Decode("AASSIGN Bo Lee 1"))
        assert.are.equal("AASSIGN Bo Lee 1", codec.Aura("Bo Lee", "devotion"))
        assert.are.equal("AASSIGN Bo Lee 0", codec.Aura("Bo Lee", nil))
    end)

    it("PASSIGN: a whole row", function()
        assert.are.equal("PASSIGN Bo Lee@nn1nnnnnn", codec.Row("Bo Lee", { PRIEST = "wisdom" }))
        assert.are.same(
            { kind = kinds.passign, name = "Bo Lee", assign = { PRIEST = "wisdom" } },
            codec.Decode("PASSIGN Bo Lee@001nnnnnn")
        )
    end)

    it("NASSIGN: five to a message, spaces as underscores, never past 255 bytes", function()
        local list = {}
        for i = 1, 6 do
            list[i] = { player = "Player " .. i, class = "ROGUE", key = i == 6 and "kings" or nil }
        end
        local texts = codec.Overrides("Bo Lee", list)
        assert.are.equal(2, #texts)
        assert.are.equal("NASSIGN Bo_Lee 2 Player_6 3", texts[2])
        local message = codec.Decode(texts[1])
        assert.are.equal(5, #message.entries)
        assert.are.same({ name = "Bo Lee", class = "ROGUE", player = "Player 1" }, message.entries[1])
        for i = 1, 5 do
            list[i].player = ("Verylongname%d Verylongsurname"):format(i)
        end
        for _, text in ipairs(codec.Overrides("Verylongname Verylongsurname", list)) do
            assert.is_true(#text <= 255)
        end
    end)

    it("skip an override for a blessing the codec has not, instead of reading it as none", function()
        assert.are.same({}, codec.Decode("NASSIGN Bo 2 Al 7").entries)
        assert.are.same({}, codec.Decode("NASSIGN Bo 12 Al 1").entries)
    end)

    it("the status line: free assign and the symbols", function()
        assert.are.equal("FREEASSIGN YES | SYMCOUNT 12 | COOLDOWNS:n:n:n:n", codec.Status(true, 12))
        assert.are.equal("FREEASSIGN NO | SYMCOUNT 0 | COOLDOWNS:n:n:n:n", codec.Status(false, 0))
        assert.are.same({ kind = kinds.status, free = true, symbols = 12 }, codec.Decode(codec.Status(true, 12)))
    end)

    it("the short ones", function()
        assert.are.same({ kind = kinds.req }, codec.Decode(lib.REQ))
        assert.are.same({ kind = kinds.clear, keepAuras = false }, codec.Decode(lib.CLEAR))
        assert.are.same({ kind = kinds.clear, keepAuras = true }, codec.Decode("CLEAR SKIP"))
        assert.are.same({ kind = kinds.leader, name = "Bo Lee" }, codec.Decode("PPLEADER Bo Lee"))
        assert.are.equal("PLPWR", codec.PREFIX)
    end)

    it("give nil for anything else", function()
        for _, text in ipairs({ "", "HELLO", "ASSIGN Bo 12 1", "ASSIGN Bo", "SELF", "SELF xx@1" }) do
            assert.is_nil(codec.Decode(text), text)
        end
    end)

    it("know only the classes, blessings and auras of the client given", function()
        local era = lib:NewCodec({ classes = lib.CLASSES_ERA })
        assert.are.same({ ROGUE = "salvation", PET = "might" }, era.Decode("SELF nnnnnnnnnnnn@n4nnnnnn2").assign)
        assert.are.equal("sanctity", era.Decode("AASSIGN Bo 7").aura)
        local forever = lib:NewCodec({
            classes = lib.CLASSES_FOREVER,
            blessings = { wisdom = 1, might = 2, kings = 3 },
            auras = { devotion = 1 },
        })
        assert.are.same({ SHAMAN = "might" }, forever.Decode("SELF nnnnnnnnnnnn@n4nnnnnn2").assign)
        assert.is_nil(forever.Decode("AASSIGN Bo 7").aura)
        assert.are.equal("ASSIGN Bo 2 0", forever.Assign("Bo", "ROGUE", "salvation"), "never written")
        assert.are.same(
            { "NASSIGN Bo 3 Al 1" },
            forever.Overrides("Bo", {
                { player = "Pip", class = "PET", key = "might" },
                { player = "Al", class = "PRIEST", key = "wisdom" },
            })
        )
    end)
end)
