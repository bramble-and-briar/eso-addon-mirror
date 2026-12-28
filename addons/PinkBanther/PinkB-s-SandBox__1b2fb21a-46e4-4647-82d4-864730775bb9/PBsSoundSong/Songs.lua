PBSS = PBSS or {}

-- A slot is an instrument or a note; each one plays a single key of the client's SOUNDS table.
-- The notes start empty on purpose: the API says nothing about a sound's pitch, so they
-- have to be picked by ear in game (/pbs n, then /pbs set c).
PBSS.SlotOrder = { 'k', 's', 'h', 'x', 'y', 'z', 'l', 'c', 'd', 'e', 'f', 'g', 'a' }
PBSS.SlotLabels = {
    k = '低い打音', s = '高い打音', h = '刻み', x = '飾り小', y = '飾り中', z = '飾り大',
    l = '低いソ', c = 'ド', d = 'レ', e = 'ミ', f = 'ファ', g = 'ソ', a = 'ラ',
}
PBSS.DefaultSlots = {
    k = 'LOCKPICKING_CHAMBER_LOCKED',
    s = 'ENCHANTING_POTENCY_RUNE_PLACED',
    h = 'COUNTDOWN_TICK',
    x = 'SCRYING_CAPTURE_HEX_SMALL',
    y = 'SCRYING_CAPTURE_HEX_MEDIUM',
    z = 'SCRYING_CAPTURE_HEX_LARGE',
}

-- A slot left empty borrows another one: the low G is a single note in one song, and the G an
-- octave up is close enough to save picking a sound for it.
PBSS.FallbackSlots = { l = 'g' }

-- One character is one step; '.' is a rest. Tracks of a song play together. Spaces only
-- separate the bars for reading.
PBSS.Songs = {
    {
        name = 'リズム曲',
        stepMs = 125, -- sixteenth notes at 120 BPM
        tracks = {
            'k...k...k...k... k...k...k...k.k. k...k...k...k... k...k...k.k.k...',
            '....s.......s... ....s.......s... ....s.......s... ....s.......s...',
            'h.h.h.h.h.h.h.h. h.h.h.h.h.h.h.h. h.h.h.h.h.h.h.h. h.h.h.h.h.......',
            'x.....y.....x... x.....y.....z... x.....y.....x... x...y.......z...',
        },
    },
    {
        name = 'きらきら星',
        stepMs = 250, -- eighth notes at 120 BPM
        tracks = { 'c.c.g.g. a.a.g... f.f.e.e. d.d.c...' },
    },
    {
        name = '歓喜の歌',
        stepMs = 200, -- eighth notes at 150 BPM
        tracks = {
            -- The last phrase enters a beat early and is held over the bar line, as Beethoven wrote it.
            'e.e.f.g. g.f.e.d. c.c.d.e. e..dd...'
                .. 'e.e.f.g. g.f.e.d. c.c.d.e. d..cc...'
                .. 'd.d.e.c. d.efe.c. d.efe.d. c.d.l.e.'
                .. '..e.f.g. g.f.e.d. c.c.d.e. d..cc...',
            ('k.......'):rep(16),
        },
    },
}
