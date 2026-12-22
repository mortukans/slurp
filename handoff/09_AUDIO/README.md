# Sound for Slurp!

**What this is:** sounds and music made entirely by code. No samples and no third-party recordings, so nothing needs a licence or a credit.
**What it is not:** nobody has listened to it yet. It was made by an AI that cannot hear. Every file was measured for clicks, clipping and loudness. Please listen before release, also on the speaker of an iPhone.

## Files
- One `.m4a` per event, named like the event. If an event has variants (`slurp_short_1` to `_4`), the plain name equals variant 1. Pick a random variant, never the same twice in a row.
- `sounds.json`: name, file, seconds, loudness, when to play, suggested volume, haptic, variants. It also names `.wav` files; those are the uncompressed originals and are not in this package. Use the `m4a` entries.
- `music_loop.m4a`: warm lo-fi marimba and plucked strings, F major, 88 beats per minute, 65.5 seconds, loops without a gap. Win, stars, hint and combo sounds use notes from the same key.
- `cloche_lift` (silver lid lifts) and `burn` (pepper noodle burns) were added last, two variants each, made with the same tools and loudness.

## For the developer
- Loop the music with `AVAudioPlayerNode.scheduleBuffer(buffer, options: .loops)`. If you hear a gap, trim the buffer to `loop_frames` from sounds.json.
- Use the `.ambient` audio session, so the silent switch works and the player's own music goes on.
- Pause music during a full-screen ad, fade it in again over 600 ms.
- At most 8 effects at once and 3 of the same kind. A random speed change of plus or minus 3% on slurp and bonk helps. Not on combos, stars and coins: they are tuned.

## Replace the slurp first
The whole game rests on it. Prompts for ElevenLabs Sound Effects, Stable Audio or a similar tool. Check that your plan allows commercial use, make at least 4 takes, trim them to start at once.

> Short playful cartoon noodle slurp, wet lips pulling in one noodle, pitch rising quickly, ends with a tiny soft lip pop, close and dry, cute not disgusting, no voice, no music, 0.4 seconds

> Long playful cartoon noodle slurp, one long wobbly noodle being pulled in, small bubbles, pitch rises at the end, finishes with a soft lip pop, close and dry, cute not disgusting, no voice, no music, 1.1 seconds

If you also want recorded versions of the lid and the burn:

> Light silver dome lid lifted off a plate, soft high metallic ring with a small puff of steam, elegant, dry, no music, 0.7 seconds

> Tiny cartoon sizzle and puff, something small gets too hot, short fizz falling in pitch, funny not dangerous, dry, no music, 0.5 seconds

Music by a human performance, if you want it. Keep the key:

> Warm lo-fi instrumental, marimba lead and nylon guitar plucks, soft upright bass, light shaker, swung, relaxed ramen shop at night, F major, 88 BPM, no vocals, seamless loop, 60 seconds
