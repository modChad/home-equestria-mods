# Kissing

- **Version:** 1.2.18
- **By:** modChad
- **Made for:** Home: Equestria 0.3.1-maredev
- **Works on:** desktop (hold K) and VR (lean in)

Kiss a pony without carrying her first. Before, the game's kiss only started once your mouth touched her face, which standing up only really happened while she was in your arms.

## How it works

- **Desktop:** face a pony within about 1.5 m and hold **K**. She turns to you, steps closer and reaches up to your lips. Let go of K before your lips meet and she stops.
- **VR:** lean in until your mouth is close to her lips (about 8 cm) for a moment. Draw back to end a light kiss. The game's own X button kiss still works too.
- **How deep:** the game's own rules decide. If she welcomes it, she kisses you back; hold the kiss for 0.6 s and it turns deep, and she keeps it going by herself for a while (press K again, or X in VR, to end it). If she doesn't welcome it, she turns her face away, and trying again straight after may earn a buck. Fillies and colts, or a young player, only ever get a kiss on the forehead.
- **Remembered:** ponies within 10 m who saw it remember it (at most once every 3 minutes per pony), so they may bring it up. The kissed pony's own memory of it is the game's.

## Her feelings build (1.1.0)

Instead of the game's loud magic flare every second, a pony's excitement now builds up and shows the way her kind shows it. It rises through a kiss (faster once it turns deep), up to a peak set by your bond: acquaintance 35%, friend 50%, close friend 70%, dating 85%, engaged 95%, married 100%. Long head scratches and the AI's excited moments build it more slowly. Once it's over it holds a moment, then fades over a few seconds.

- **Unicorns and alicorns:** the horn glows faintly at first, then brighter, with sparkles, breathing in a pulse that quickens; a soft magic hum rises with it. No cast sounds.
- **Pegasi and alicorns:** once the game has spread her wings and her feelings run past about half, a fine tremble runs through them, with a ripple now and then, stronger as it builds.
- **Earth ponies:** she grows fidgety: rocking her weight, swishing her tail, flicking her ears and tapping a forehoof.

After a kiss she steps back out of your face, and you stand up again once there's room.

## Into your arms (1.2.0)

In a deep kiss with a pony you're dating, engaged or married to, she rears up on her hind legs, forelegs folded, then rests them over your shoulders and kneads gently while you kiss. When the kiss ends she drops back down. A small pony (Canon size) can't reach a standing Anon's shoulders, so you stay bent to her. At Hoers size she bows down to you instead. The rise was keyframed in Blender on the game's own rig.

## Less clipping (1.2.1)

Her face now stays a few centimetres off your eyes (her neck turns her head back if her skull or nose gets too close), and if her neck or chest comes too close to you she backs up instead of walking in. Fixes the camera ending up inside her head or body, mostly at bigger sizes and during the rear.

## Canon size fix (1.2.2)

At Canon size her forehead and mane went through the camera during normal kisses and the rear. She now keeps her head further off your eyes.

## Rear at Canon (1.2.3)

At Canon size she now rests her forehooves on your chest instead of your shoulders, so you no longer bend down into her neck and chest.

## Rear toggle (1.2.4)

Press **Shift+K** to turn rearing kisses on or off. A message confirms it, and the choice is remembered.

## Fixes (1.2.5)

- Her muzzle (the bridge of her nose) is now kept off your eyes too, not just her skull and nose tip. Fixes clipping in normal kisses at Canon and JRHNBR sizes.
- You no longer stay bent after a kiss: she steps back further, and you straighten up within 2.5 s regardless.

## Fix (1.2.6)

When you bend down to her, your body now crouches with your view instead of staying upright, so the camera no longer sinks into your own chest.

## Head tilt (1.2.7)

She tilts her head to one side as she kisses you (a random side each kiss), so her forehead passes beside your eyes instead of into them.

## Horn Glow (1.2.8)

With the Horn Glow mod, a unicorn's build-up lights the glow around her horn (and its hum) instead of the round disc of light.

## Fix (1.2.9)

Works with Horn Glow 1.1.1.

## VR fix (1.2.10)

In VR, leaning in to kiss works again after the first kiss: once the kiss is over and you pull your head back, you can lean in for another. Before, it only worked again after pressing the kiss button or reloading.

## Changes (1.2.18)

- **Kiss on a couch (desktop):** sitting side by side, hold K with her lips within about 80 cm and the kiss starts; your view leans in toward her until your lips meet, then eases back after.
- **Kiss on a couch (VR):** leaning in now works even when your arms are round her, which used to start a hug and block the kiss. If it still won't start, the game log says why.

## Changes (1.2.17)

- **Kiss in bed or a seat:** hold K (or lean in on VR) with her lips within about 30 cm and the kiss starts.
- **Nobody moves in bed:** no walk-up, step back, backing away, rear or view bending, and the game's kiss doesn't turn her body. Cuddling ponies count too.
- **Shuffle closer:** a bed kiss isn't ended for being out of reach while you're still holding K.
- **Profile note:** her newest kiss row on her profile says whether it was a short or deep kiss, and a forehead kiss gets a row of its own.
- **Her own memory:** she remembers the kiss and what kind it was, even if nobody saw it.
- **Witness memories:** ponies within 10 m remember what they saw, and after a deep kiss they may bring it up in their own way.
- **Witness reaction:** after a deep kiss lasting 4+ seconds, the nearest pony who saw it says something in character. It's one remark at most every 2 minutes.

## VR fixes (1.2.16)

- In VR, leaning in to kiss now works while you're hugging her. The game starts a hug when your arms are round her (easily done seated, with your controllers at her sides), and no kiss could start during one; leaning your lips to hers now turns the hug into a kiss. A hug also no longer takes over a kiss that's already going.
- Kiss Intensity (devanon's) loads again alongside Kissing. Since 1.2.14 the game had been skipping it.

## VR fix (1.2.15)

- In VR, leaning in to kiss now works while she's lifting her head toward your hands to be petted (for example with your controllers resting at her head height while seated). Leaning in only looked for her muzzle, which the game stops counting once her head tips up; it now also checks her lips.
- If leaning in still won't start while your lips are near hers, the game log says why (a `[kissing] VR lean-in not starting:` line), to help with bug reports.

## VR fix (1.2.14)

- In VR, leaning in to kiss no longer stops working after a while. A kiss she started herself left the game's one-kiss-per-press lock on, and in VR nothing cleared it until you reloaded. Now, once no kiss is running and you pull your head back, you can always lean in again.

## Changes (1.2.13)

- **Less work when nopony is excited** (devanon's "Kissing: idle and typing fixes", merged with thanks): each pony's feelings now only run while she is excited or calming down, instead of every frame for every pony, and her settled fidgets and wing shivers are cleared away so far ponies can idle. Kisses look the same. If you have devanon's `kissing_patch` switched on, the game holds it back with 1.2.13: it isn't needed any more.

## Fixes (1.2.12)

- Typing a capital K in the chat (or any text box) no longer toggles rearing kisses.

## Fixes (1.2.11)

- **In bed (or any seat):** kissing no longer gets you both out of bed. While you're in a bed or seat, the mod stays out of the way and the game's own kiss runs.
- **Bridal carry:** kissing works again while carrying her. She no longer fidgets or shivers her wings in your arms, which had pulled her lips off yours.
- **Sitting or lying ponies:** trying to kiss one no longer makes her stand up. (The kiss itself may not reach yet; that's still being worked on.)

## Install

Put `kissing-v1.2.18.pck` in the game's `mods` folder and switch it on in **Settings → Mods**.

## Build from source

Copy this folder into `res://mods/kissing/` in the game project, then run `mods/build_packs.sh kissing`.

## Things to know

- Works at every pony size. At Hoers size she lowers her front to you, forelegs bending under her, and bows her neck down; once your lips meet she stops stepping in, so her chest doesn't walk into you.
- Carried ponies are left to the game's own bridal kiss.
- If her lips can't reach yours within 4 s (something in the way, or she can't get closer), the kiss is given up.
