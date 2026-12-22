# Fin Panic: sound-effects brief

**Built 2026-12-22 as Beachcomber** (Mike's pick): `scripts/sounds.gd`, `scripts/feel.gd`, `tools/sfx/final.py`. The "Before" column is the old game.

**In one line:** you should be able to dodge with your eyes shut, and laugh when you don't.

A good run has about 60 events a minute, plus an arm stroke 2-3 times a second. Up to 7 events can start within half a second.

## Effects must
- **Tell you what to do.** The wind-up climbs until the strike's line locks (0.25 s before it goes), then holds and trembles: *turn now*. Its length always matches that shark's real wind-up.
- **Own their job.** The wind-up's sound is never used for anything else, the way strike red isn't (bible CV-5).
- **Fit all three songs and silence.** Pitched sounds stay in G major. The music never moves out of the way (Mike, 2026-12-22).
- **Survive a phone speaker.** Nothing important below about 400 Hz; little steady energy at 2.5-5 kHz, where phones are shrill.
- **Vary.** Anything heard more than twice a minute gets several takes. Shells in a row climb a scale: the climb is the reward.
- **Be short.** Most under 0.8 s, none over 1.3 s (except the Megalodon's sea and wave, and the quiet waves ashore).

## Effects must never
- Scare, gross out or scold. No screams, crunching bone or alarm beeps, and nothing like the famous two-note shark theme.
- Carry something the screen doesn't also show: the game stays fully playable with sound off.
- Fight the music in its own melody range for longer than a moment.

## Who wins when several play at once
1. Wind-up and strike 2. Caught, tube pop, sting, boat horn 3. Perfect dodge, shark arrives, island 4. Pickups, shells 5. Your own swimming

While a wind-up is on, levels 3-5 drop 5 dB. **Only effects step back, never the music.** A new sound never cuts off a wind-up.

## Every event
Per minute = average over 60 bot runs at middling skill (`tools/sfx/find_take.gd`); bots, not people. ★ = in the core set.

| Event | /min | Matters | The player must learn | Before |
|---|---|---|---|---|
| ★ Swim stroke | ~150 | low | I'm moving, and how hard | **silent** |
| ★ Shell, trail coconut | 15 | medium | got it; a run is building | two beeps, climbs |
| ★ Wind-up: Great White | 10 | **highest** | it strikes in 0.65 s; when to turn | beeps + ratchet |
| ★ Wind-up: Hammerhead | 1.4 sweeps | **highest** | another sweep in 0.45 s | **first sweep only; the ratchet is 0.2 s too long** |
| ★ Wind-up: Tiger, Bull | 0.3 | **highest** | Tiger: circling, then charging. Bull: 0.9 s | same 0.65 s ratchet, so it ends early; **Tiger's turn is silent** |
| ★ Strike | 11 | high | it's coming now | whoosh; **silent for the Hammerhead** |
| Miss | 9 | medium | safe, breathe | **silent** |
| ★ Sprint | 9 | low | I'm spending stamina | noise sweep |
| ★ Shark arrives | 3.7 | high | a shark, and which one | two beeps, same for all |
| ★ Push-off splash | 3.7 | medium | off we go | noise |
| Boat horn, boat passing | 3.3 | high | a boat, get clear | beeps, noise |
| Jelly sting | 2.4 | high | that hurt, I'm slow | noise sweep |
| ★ Perfect dodge | 2.2 | high | brilliant, and it paid | three beeps |
| ★ Island | 2.2 | high | safe | four beeps |
| Shark gives up | 2.2 | low | it's gone | **silent** |
| ★ Caught | 1.5 | high | funny, again! | a gulp |
| Close call | 1.0 | medium | nearly perfect | pickup beeps, lower |
| ★ Coconut, tube, ink, surfboard | 1.5 | high | which one I got | the same beeps for all four |
| Boat hits shark, shark netted or dizzy | 0.7 | medium | ha, got it | buzz |
| Boat hits you, tube pops | 0.6 | high | ouch / saved | buzz, noise |
| Rope bump, net, whirlpool | 0.3 | high | stuck: push hard | buzz, whoosh |
| Low stamina, out of breath | 0.1 | high | find an island | **silent** |
| Megalodon: tell, wave, ride, swamped | rare | **highest** | sprint as it reaches you | rumble, whoosh; **"sprint now" is silent** |
| New best, goal done, shells banked | under 1 | medium | well done | one jingle for all |
| Opening: startled, hop, run, dive | once | medium | here we go | beeps, puff, whoosh |
| Resting on an island, title | - | low | you're safe | **silent** (sea, gulls, crabs) |
| Buttons, tabs, pause, switches | - | low | that worked | **silent** |
| Wardrobe: try on, buy, can't afford | - | medium | new hat! | jingle for buying, rest **silent** |

## Size
Target 1.0 MB for every effect (music: 6.6 MB), ceiling 1.5 MB (`sounds_test.gd` checks it). Built: 104 short mono files at 44.1 kHz, 1.14 MB.

## Where the ideas come from (ideas only, read 2026-12-22)
Read as search summaries, not in full:
- [Peggle 2](https://www.audiogang.org/peggle2-sonic-joy/) and [Peggle Blast](https://www.audiogang.org/peggle-blast-peg-hits-and-the-music-system/): repeated hits climb a scale that fits the music, so repetition becomes the reward.
- [Overwatch](https://www.pcgamesn.com/overwatch/overwatch-devs-on-creating-a-game-you-can-play-by-sound-and-announcing-dolby-atmos-support?amp): rank sounds by threat, so the game can be played by ear.
- [Untitled Goose Game](https://www.asoundeffect.com/untitled-goose-game-sound/): ordinary objects, recorded so they feel good to touch, are funnier than "funny" sounds.
- [Urgency in warnings](https://journals.sagepub.com/doi/10.1177/001872089103300206) (Edworthy and others): faster and higher reads as more urgent.
- [Mobile mixing](https://www.oliversmithsound.com/blog/how-to-make-your-mobile-game-sound-better): phones lose the lows and are shrill at 4-5 kHz.
