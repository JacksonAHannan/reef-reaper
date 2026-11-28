-- UI button (nine-slice, 4 px margins): reroll, skip and menu items.
-- Chamfered bone corners, a gristle lining and a coral_deep fill for ivory
-- text.
--   normal    haze and steel bone, coral_dark lining, coral_deep fill
--   focus     ivory-lit bone, a coral_mid (blood) lining, a coral_dark fill
--             and an ivory fang point in each corner
--   disabled  steel all round, a RULE lining, a PANEL fill: no blood
-- Uniform edges and centre: stretch with Sprites:drawNineSlice.
return {
    frameW = 12, frameH = 12,
    meta = { nineSlice = { left = 4, right = 4, top = 4, bottom = 4 } },
    anims = {
        { name = "normal", frames = {
            {
                ".6666666666.",
                "6qqqqqqqqqq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qppppppppq5",
                "6qqqqqqqqqq5",
                ".5555555555.",
            },
        } },
        { name = "focus", frames = {
            {
                ".7777777777.",
                "77rrrrrrrr76",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "7rqqqqqqqqr6",
                "77rrrrrrrr76",
                ".6666666666.",
            },
        } },
        { name = "disabled", frames = {
            {
                ".5555555555.",
                "533333333335",
                "531111111135",
                "531111111135",
                "531111111135",
                "531111111135",
                "531111111135",
                "531111111135",
                "531111111135",
                "531111111135",
                "533333333335",
                ".5555555555.",
            },
        } },
    },
}
