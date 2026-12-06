-- App icon at 48 px (2026-12-06, art/QUEUE.md job 34): the two Rs of
-- `app_icon` (see its header), hand-drawn again at this size, never scaled,
-- for the exe's .ico at release. Not loaded by the game.
-- 48x48, one frame: each R 18x24, the stroke 5 px (rim, three fill, rim),
-- the water cut 2 px, a 2 px square rim.
-- The drone jelly behind, framing them (see `app_icon`): six tentacles,
-- three canals a side.
-- HAND-DRAWN IN PIXELORAMA: art/pxo/app_icon_48.pxo is the master copy. This
-- file is derived from it with `lovec art/tool --from-pxo=app_icon_48 --flatten` (rows
-- copied unchanged; only this header and the anim name added). Never run
-- `--pxo-only=app_icon_48` or `--pxo-force`.
return {
    frameW = 48, frameH = 48,
    anims = {
        { name = "icon", frames = {
            {
                "...kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk...",
                ".kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk.",
                ".kkjjjjjjjjjjjjjjjjjjjlmmkjjjjjjjjjjjjjjjjjjjkk.",
                "kkjjjjjjjjjjjjjjjjllllqmmqkkkkjjjjjjjjjjjjjjjjkk",
                "kkjjjjjjjjjjjjjlllppppqllqppppkkkjjjjjjjjjjjjjkk",
                "kkjjjjjjjjjjlllpppqqqqllllqqqqpppkkkjjjjjjjjjjkk",
                "kkjjjjjjjjllpppqqqqqjjjjjjjjjjjjjjjpkkjjjjjjjjkk",
                "kkjjjjjjllppqqqqqlqjjiiiiiiiiiiiiijjppkkjjjjjjkk",
                "kkjjjjjlpqqqqqqqlqqjigggggggggggggijjqppkjjjjjkk",
                "kkjjjjlpqqqqqqqlqqqjhggggggggggggggijjqppkjjjjkk",
                "kkjjjlpqqqqqqqlqqqljhgggggggggggggggijjqppkjjjkk",
                "kkjjlpqqqqqqqlqqqqljhgggghhhhhhhhggggijqqppkjjkk",
                "kkjjlpqqqqqqlqqqqlqjhggghjjjjjjjjhggghjqqppkjjkk",
                "kkjlpqqqqqqlqqqqqlqjhggghjjjjjjjjhggghjqqqppkjkk",
                "kkjlpqqqqqlqqqqqlqqjjjjjhjjjjjjjjhggghjqqqppkjkk",
                "kkjkpqqqqljjjjjjjjjjjjjjjjjjjjjjjhggghjqqqppkjkk",
                "kkjkpqqqljjIIIIIIIIIIIIIjjjjjjjjjhggghjlqqppkjkk",
                "kkjkpqqlqjIFFFFFFFFFFFFFIjjiiiiiigggghjqlqppkjkk",
                "kkjkpqlqqjGFFFFFFFFFFFFFFIjjggggggggghjqqlppkjkk",
                "kkjkmnnnnjGFFFFFFFFFFFFFFFIjjggggggghjjmmmmmkjkk",
                "kkjkllllljGFFFFGGGGGGGGFFFFIjjggggghjjllllllkjkk",
                "kkjkpppppjGFFFGjjjjjjjjGFFFGjjghhhhjjpppppppkjkk",
                "kkjkqmqkjjGFFFGjjjjjjjjGFFFGjjhjjjjjqkjjkqmqkjkk",
                "kkjjkmkjjjGFFFGjjjjjjjjGFFFGjjgijjkmkjjjjkmkjjkk",
                "kkjjjmjjjjGFFFGjjjjjjjjGFFFGjjggijjmjjjjjjmjjjkk",
                "kkjjjmjjjjGFFFGjjjjjjjjGFFFGjjgggijjjjjjjjmjjjkk",
                "kkjjjmjjjjGFFFFIIIIIIIIFFFFGjjhgggijjjjjjjmjjjkk",
                "kkjjjmjjjjGFFFFFFFFFFFFFFFFGjjjhgggijjjjjjmjjjkk",
                "kkjjjmjjjjGFFFFFFFFFFFFFFFGjjjjjhgggijjjjjmjjjkk",
                "kkjjjmjjjjGFFFFFFFFFFFFFFGjjmjjjjhgggijjjjmjjjkk",
                "kkjjmjjjjjGFFFFGFFFFFGGGGjjjjmjjjjhhhhjjjjjmjjkk",
                "kkjjljjjjjGFFFGjGFFFGjjjjjjjjljjjjjjjjjjjjjljjkk",
                "kkjjljjjjjGFFFGjjGFFFIjjjjjjjljjjjljjjjjjjjljjkk",
                "kkjjljjjjjGFFFGjjjGFFFIjjjjjjljjjjljjjjjjjjljjkk",
                "kkjjljjjjjGFFFGjjjjGFFFIjjjjjljjjjljjjjjjjjljjkk",
                "kkjjjljjjjGFFFGjjjjjGFFFIjjjljjjjjjljjjjjjljjjkk",
                "kkjjjljjjjGFFFGjjjjjjGFFFIjjljjjjjjljjjjjjljjjkk",
                "kkjjjljjjjGFFFGjjjjljjGFFFIjjjjjjjjljjjjjjljjjkk",
                "kkjjjkjjjjGFFFGjjjjkjjjGFFFIjjjjjjjkjjjjjjkjjjkk",
                "kkjjjkjjjjjGGGjjjjjkjjjjGGGGjjjjjjjkjjjjjjkjjjkk",
                "kkjjjjkjjjjjjjjjjjjjkjjjjjjjjjjjjjjjkjjjjkjjjjkk",
                "kkjjjjkjjjjkjjjjjjjjkjjjjjjkjjjjjjjjkjjjjkjjjjkk",
                "kkjjjjkjjjjkjjjjjjjjkjjjjjjkjjjjjjjjkjjjjkjjjjkk",
                "kkjjjjkjjjjkjjjjjjjjkjjjjjjkjjjjjjjjkjjjjkjjjjkk",
                "kkjjjkjjjjjjkjjjjjjjjjjjjjjjjjjjjjjkjjjjjjkjjjkk",
                ".kkjjkjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjjkjjkk.",
                ".kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk.",
                "...kkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkkk...",
            },
        } },
    },
}
