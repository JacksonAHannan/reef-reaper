-- Family gems for the interface (the systems synthesis, 2026-12-02): one
-- 11x11 gem a family, drawn centred (pivot 5,5) by main.lua ui.drawGems in
-- place of the drawn diamond, beside each family word. Hand-drawn in
-- Pixelorama; the master is art/pxo/ui_gems.pxo. Each in its family's frame
-- and plate-gem steps (STYLE.md "Card frames by family"), lit from the upper
-- left, and each its own cut so the families read apart without colour:
--   venom  a four-facet diamond (violet), an ivory spark
--   acid   a round bubble brilliant (cool mint), its rim lit at upper left
--   light  a four-point star (amber), an ivory spark at its heart
--   spore  a cluster of three spore beads (chartreuse), warm amber glints
--   ink    an ink drop (glow blue), an ivory spark
--   blood  a step-cut ruby (coral), an ivory spark on its table
--   shell  a pearl (cream and haze), a pink and blue orient at lower right
return {
    frameW = 11, frameH = 11,
    pivot = { 5, 5 },
    anims = {
        { name = "venom", frames = {
            {
                ".....i.....",
                "....iih....",
                "...iiihh...",
                "..ii7ihhh..",
                ".iiiihhhhg.",
                "hhhhhhggggg",
                ".hhhhgfffg.",
                "..hhggffg..",
                "...ggffg...",
                "....gfg....",
                ".....g.....",
            },
        } },
        { name = "acid", frames = {
            {
                "...ddccb...",
                "..deddccb..",
                ".de7ddcccb.",
                "ddeddcccccb",
                "dddddccccbb",
                "dddcccccbbb",
                "cccccccbbab",
                "ccccccbbaab",
                ".cccbbbaab.",
                "..cbbbaab..",
                "...bbbbb...",
            },
        } },
        { name = "light", frames = {
            {
                ".....x.....",
                ".....w.....",
                "....xwv....",
                "...xx7wv...",
                "..xxwwwvv..",
                "wwxwwwvvvuu",
                "..wwwvvuu..",
                "...wvvuu...",
                "....vuu....",
                ".....u.....",
                ".....u.....",
            },
        } },
        { name = "spore", frames = {
            {
                "...........",
                "....CCB....",
                "...CxCBA...",
                "...CCBBA...",
                "...BBBAA...",
                "....AAA....",
                ".CCB...CCB.",
                "CxCBA.CxCBA",
                "CCBBA.CCBBA",
                "BBBAA.BBBAA",
                ".AAA...AAA.",
            },
        } },
        { name = "ink", frames = {
            {
                ".....m.....",
                "....mml....",
                "...mmllk...",
                "...mnllk...",
                "..mn7llkk..",
                ".mnmlllkkk.",
                ".mlllllkkk.",
                ".llllkkkjk.",
                "..lkkkkjk..",
                "...kkkkk...",
                "...........",
            },
        } },
        { name = "blood", frames = {
            {
                "...ssssr...",
                "..sttttsr..",
                ".stsssssqr.",
                ".sts7ssrqr.",
                ".stssssrqr.",
                ".stsssrrqr.",
                ".stssrrrqr.",
                ".strrrrrqr.",
                ".sqqqqqqqr.",
                "..rqqqqqr..",
                "...rrrrr...",
            },
        } },
        { name = "shell", frames = {
            {
                "...88866...",
                "..8778666..",
                ".877786665.",
                "87786666665",
                "87866666665",
                "88666666I55",
                "6666666II55",
                "666666nI555",
                ".66665n555.",
                "..6655555..",
                "...55555...",
            },
        } },
    },
}
