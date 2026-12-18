# Rooftop (working title): Prototype 1, capture & haul

An asteroid hit the city during dinner. Aliens are taking the building floor by floor.
The military pays for **live specimens**. Stun them, grab them, and haul them up to the pen on the roof.

This prototype answers one question: **is dragging a struggling alien up a building with a friend fun?**
Everything is gray boxes on purpose. Don't add art until that answer is yes.

## Run it

1. Open Godot 4.7, **Import**, pick `project.godot`, then press **F5**.
2. To test two players on one PC: **Debug > Customize Run Instances > Enable Multiple Instances**, set it to **2**, and press F5.
   Click **Host** in one window and **Join** in the other.
3. To play with a friend on another network for now, the host forwards **UDP port 7777** and the friend types the host's public IP.
   Steam lobbies replace this later.

## Controls

| Input | Action |
|---|---|
| WASD / Shift / Space | Move / sprint / jump |
| Left click | Stun prod (6 charges, more with Prod Batteries; they recharge on the roof) |
| Hold right click | Grab and carry |
| Esc | Free the mouse (click to recapture) |
| B | Open the military store (on the roof only) |
| E | Use the panel inside an elevator (pick a floor, close/open the doors), a stairwell, or a zipline post |
| F | Flashlight on/off (25 s battery, charges back up while off) |
| E (on a floor) | Close or open the nearest door, or flip the breaker box |
| R | Host only: start a new run after the crew is overrun |

## The run

A run has **no last day**. The crew works together to survive as many days as it can, and **days survived is the team's score**.
Each day is **10 real minutes**, shown as game time from **6:00 AM (dawn) to midnight**, and has a **quota** you must earn before it ends.
The sky dims through the afternoon and the floor lights get dimmer, redder and flickery as midnight approaches.

| Day | 1 | 2 | 3 | 4 | 5 | 6 | 8 | 10 | then |
|---|---|---|---|---|---|---|---|---|---|
| Quota | $300 | $500 | $750 | $1,000 | $1,250 | $1,550 | $2,450 | $3,800 | +25% a day |

The climbing quota is what pushes the crew deeper: the top floors' Skitters can't keep up for long, so later days
mean the lower floors and the far sites, where the valuable (and dangerous) specimens live.

- **Earned today** counts toward the quota and resets every day. The **bank** keeps everything you've ever earned (it's what the store spends).
  Earn more than the quota and the surplus stays in the bank.
- Miss the quota by even $1 when the clock hits zero and the run ends: **OVERRUN**. The screen shows how many days the crew survived.
- Make it and you get a **day summary** (12 seconds) with tomorrow's quota, then the next day starts: the floors close and the crew is back on the roof with full prods.
- Each computer remembers its own **best run** (in `user://record.cfg`) and shows "NEW RECORD" when a run beats it. Test modes never touch that file.
  The host presses **R** to start a fresh run.
- The host's computer owns the clock; everyone else counts down locally and is corrected twice a second.
- Day 1 starts with a 16-second wait so the opening cinematic can play. Later days start after 6 seconds.
- All the numbers (`FIRST_QUOTAS`, `QUOTA_GROWTH`, `DAY_SECONDS`, and so on) are at the top of `scripts/game.gd`. They're a first guess. Tune them after playtests.

## The military store

Press **B** on the roof to open it. Purchases come out of the shared bank (never out of "earned today", so shopping can't make you miss a quota).
Upgrades are crew-wide and last the whole run. The host validates every purchase: you must be on the roof, the run must be live, and the bank must cover it.

| Item | Effect | Price per level |
|---|---|---|
| Prod Battery (3) | +2 prod charges | $120 / $220 / $350 |
| Stun Coils (3) | Stuns last 30% longer | $150 / $250 / $400 |
| Carry Harness (2) | Heavy loads slow you down much less | $180 / $320 |
| Sprint Boots (2) | Sprint 12% faster | $100 / $200 |
| Floodlights | +45 s on today's clock, twice a day | $120 each |

Prices and strengths live in `scripts/shop.gd`. They're a first guess. Tune them after playtests.

## Specimen tempers

Each species has a temper that changes what the crew has to do. The crosshair readout names it and shows a one-line hint.

| Species | Temper | Rule | Team tactic |
|---|---|---|---|
| Skitter | Skittish | One player can walk right up (flees inside 4.5 m). Two or more nearby and it flees from 8 m, 40% faster. | Approach one at a time; the rest hang back |
| Brute | Territorial | Never flees. Once stunned, it hunts whoever stunned it for 10 s, faster than it walks but slower than your walk, and shoves them on contact (drops what they carry). | The stunner leads it away while someone else grabs |
| Glimmer | Shy | Faster than a sprint (10 vs 8). **Blinks:** when a player gets within 9 m it flickers for 0.25 s, then teleports to a spot at least 10 m from everyone (5 s cooldown). A stun during the flicker cancels it. Freezes solid while a switched-on **flashlight** beam is on it (within 14 m, a 12 degree cone, and walls block the light), and a frozen Glimmer can't blink. **Volatile:** when its stun wears off it has a 3 s fuse, and if nobody stuns it again it explodes. The loot is lost and everyone within 7 m is thrown back and drops what they carry. | One player pins it in the flashlight beam, another closes in with the prod. Watch the battery, and keep a prod charge ready for the re-stun |

Fleeing specimens look for open space ahead, so they can't be pinned against walls or run off roof edges and down holes.
Specimens that get dropped away from their spawn spot walk back to it along the maze route (breadth-first search on the maze grid).

Tells: a hunting Brute pulses red ("ENRAGED!") a frozen Glimmer glows white ("FROZEN (in the light)"), and a Glimmer on its fuse blinks faster and faster ("UNSTABLE").
Numbers are at the top of `scripts/specimen.gd`. They're a first guess. Tune them after playtests.

## The elevator and the floors

The roof has an elevator (the grey box). Step inside and press **E**: pick a floor, or close/open the doors.
Everyone standing in the cab rides together, **and so does any loot in there with them**. That is how you bring catches up to the roof pen.

- Only one floor exists at a time. Since build 18 it is a **real floor plan** (hallways and rooms, see below) on a grid of 6 m cells, drawn from a seed, so every peer builds the same one without sending the layout.
- Floors are data. Floors 10, 9 and 8 are your design (75/20/5, 30/50/20, 30/30/40 skitter/brute/glimmer). Floors 7 and 6 are my extrapolation.
- Leaving a floor closes it: whatever you left behind is gone. A new descent grows a fresh maze with a fresh set of specimens.
- The elevator only runs while the day's clock is running, and a floor can only be opened while nobody is on a different one.
- Every cell of every floor is reachable from the elevator (tested over 100 mazes).

## The rules being tested

- **Prod:** a stun lasts 6s for a Skitter, 9s for a Brute, and 3.5s for a Glimmer.
- **Carrying is a spring from your hands.** Each holder can pull with 1000 N.
  An *awake* specimen struggles harder than one person can hold (1300 to 1700 N), so it breaks free.
  Two people out-pull it. That co-op rule comes from the physics, not a scripted check.
- **Weight slows you down.** You can drag a Brute (70 kg) alone, but it's slow. With two people it's much faster.
- **Deeper floors pay more.** Each floor is data (`Floors.LIST` in `scripts/floors.gd`): its maze size, how many specimens it holds and what mix of species.
- **Loot becomes data.** When a specimen reaches the pen, the physics object is deleted and becomes a ledger entry.
  Nothing piles up, so there's no Lethal Company-style loot lag or disappearing items.

All the numbers are at the top of `scripts/specimen.gd`, `scripts/player.gd` and `scripts/game.gd`. Tune them freely.

## Opening cinematic

You load in at the northeast railing of the roof, facing the city. An asteroid streaks down and hits: white-out flash,
boom, screen shake, debris, and the crater's green light column. A giant rises out of the crater and roars,
then a pack of aliens pours out, runs across the streets and climbs into the floors of your building.
It takes about 16 seconds, plays locally for each player, and you can move the whole time.
The sounds are generated in code (no audio files yet). Timing is at the top of `scripts/intro.gd`.

## The roof and the city

- The roof deck is 36 x 36 m (the building below is 30 x 30), with a see-through railing.
  **Small specimens can slip under the railing,** so don't drop your catch off the roof.
- The city sits on a street grid: sidewalks, road lines, wrecked and burning cars, and a scorched, rubble-strewn impact site.

## Files

| File | What it does |
|---|---|
| `scripts/game.gd` | Host/join, spawning, server-side stun/grab requests, the pen and ledger, test modes |
| `scripts/player.gd` | First-person movement, prod, grab, aim assist |
| `scripts/specimen.gd` | Species table, struggle physics, flee/wander AI (server only) |
| `scripts/level.gd` | Builds the roof camp, the building's outer shell, the burning city and the crater in code |
| `scripts/floors.gd` | Floor data (species mixes), pathfinding on the cell grid, the elevator cab, building a floor |
| `scripts/floorplan.gd` | Floor plans: hallways, rooms, doorways, room types per building, walls and signs |
| `scripts/props.gd` | Room furniture made of boxes (desks, beds, stalls, shelves, arcade cabinets...) |
| `scripts/hud.gd` | Menu and HUD |
| `scripts/intro.gd` | The asteroid-impact opening |

**Networking model:** each player owns their own movement. The host owns every specimen's physics and decides every stun and grab.
Clients send requests and the host validates them (for example, it checks that you're close enough).

## Tests

```
./tests/run_tests.sh /path/to/godot
```
- `--selftest`: floor mixes add up, mazes are connected and identical for a given seed, the elevator carries the crew and loot,
  a stunned specimen stays held, a stunned specimen stays held, an awake one escapes one holder,
  two holders can hold it, and the pen pays out and deletes the object.
- `--autotest-host` + `--autotest-join`: two real processes over the network. The client stuns and grabs, the host sees it,
  the delivery happens, and the client's ledger updates.

## Taller buildings (build 14)

- Our building and the three landmarks are 5 stories (30 m) taller: the street is now 48.6 m below the roof, and the city skyline keeps its old height. Tune it with `Level.STORIES_ADDED`.

## Sites, ziplines and the menu (build 13)

- Three more roofs across the city, each level with ours and reached by zipline: **Mercy Hospital** (difficulty 2/4, pays x1.5), **Grand Mall** (3/4, x2.0) and **Skyline Amusement Park** (4/4, x3.0). Each has its own elevator, specimen pen and 3 floors that are bigger and Glimmer-heavier, plus more Stalkers (danger x1.3 / x1.7 / x2.2). The numbers live in `Level.SITES` and `Floors.LIST`.
- Stand at a post on the edge of the roof and press **E** to ride. There's one post per destination at home, and one back on every other roof. You let go of any loot you're carrying, so deliver at the pen on the roof you're on. The store is only on the home roof.
- Midnight: you count as "back" if you're alive on any roof.
- **Esc** opens a menu: Resume, Restart this day (host only; the bank, upgrades and clock go back to dawn), Start a new run (host only), Quit. The game doesn't pause for the others.
- The sun no longer jumps when the asteroid hits; it's at its dawn spot the whole time.

## Sky and sun (build 12)

- A visible sun rises in the east at dawn, peaks around 12:30 PM, sets in the west near 7 PM, and a dim blue moon takes over at night. It follows `DAY_SECONDS` (10 minutes).
- Before the asteroid hits it's a bright, sunny blue-sky morning with nothing burning; the impact flash turns it into the ominous version over about 3 seconds.
- The alien pack from the crater now runs to buildings all over the city (a couple still go for ours), not just toward the player's building.

## Danger (build 11)

- Health 100. Brute slams do 20, a Glimmer explosion up to 35, a Stalker hit 25 (4 hits kills). You heal 8/s on the roof and 4/s shut inside an elevator.
- Stalkers are hunters (no value, can't be captured, only stunned). None in the morning; more as the night goes on and the deeper the floor. They path through the maze to you, and ignore anyone behind closed elevator doors, but pounding on the doors for 6 s tears them open and jams them for 5 s.
- Midnight: anyone still on a floor is lost. If at least one person is back on the roof and the quota is met, the day counts, and the military docks 20% of the bank per crew member lost. Nobody back, or the whole crew dead, ends the run. Dead players return the next day.

## Real floor plans (build 18)
The mazes are gone. Every floor is now laid out like a real building.
- **Layout:** a 3 m hallway runs down the west side (where the elevator is), down the east side, and across every third row. The space between hallways is cut into rooms of 1 to 3 cells (6 to 18 m), some one row deep and some two. Every room opens onto a hallway through a 2 m doorway, and about a quarter have a second doorway, so there are loops to run around during a chase.
- **Rooms per building** (`FloorPlan.SITE_ROOMS` and `FloorPlan.KINDS`):
  - Every floor has a men's and a women's restroom and a stairwell, plus a janitor's closet or supply room.
  - Our office tower: offices, open offices, conference rooms, break rooms, copy rooms, storage. Deepest floor: boiler room and server room.
  - Mercy Hospital: patient rooms, wards, nurses' station, operating rooms, pharmacy, waiting room, lab. Deepest: boiler room and morgue.
  - Grand Mall: clothing, electronics, shoe and toy stores, food court, cafe, stockroom, security office. Deepest: loading dock and boiler room.
  - Skyline Park: arcade, gift shop, snack bar, staff lockers, first aid, costume storage, ride control, funhouse. Deepest: boiler room and ride control.
- **Furniture** (`Props.ITEMS`) stands along the walls and never in front of a doorway or in the middle of a cell, so specimens can still walk between cells and spawn spots stay clear. Only the big part of each item is solid, which keeps the physics cheap.
- **Signs** over every doorway name the room ("Morgue", "Food Court"), so the crew can call out where they are.
- **Lights** match the building: cold white in the hospital, warm in the mall, pink in the park, and still redder on deeper floors and near midnight.
- Walls along the same line are merged into one box, so a floor has far fewer nodes than the maze had.
- `--shot-floors` renders a few small screenshots of each building's first floor.

## Stairwells (build 19)
- Every floor has a stairwell (yellow STAIRS sign). Stand in it and press **E**: go one floor down, one floor up, or from the top floor climb to the roof (you come out by the roof elevator).
- Only one floor exists at a time, so going to another floor takes everyone on this floor: they all have to be in the stairwell, and the button says how many are missing. Climbing to the roof doesn't need that (the floor stays open for whoever is still down there).
- Anything standing in the stairwell, including what you carry, comes along, like in the elevator.
- No specimens are placed within 12 m of the stairwell you arrive at.
- Why stairs: they let you go deeper without going back to the roof first, and they still work while a Stalker has jammed the elevator doors.
- Furniture now stays within 1.55 m of the walls (`Props.MAX_REACH`) and specimens appear within 0.75 m of a cell's centre (`SPAWN_JITTER`), so nothing spawns inside a bed. Beds and operating tables lie along the wall.

## Team survival: no last day (build 20)
- The 4-day win is gone. The crew survives as many days as it can and the quota keeps climbing: the first four days are $300, $500, $750 and $1,000, then each day is 25% more (rounded to $50).
- Days survived is the team's score. The run-over screen shows it, and each computer keeps its best run and shows NEW RECORD when you beat it.
- The day summary shows tomorrow's quota, so the crew can plan which floor or site to hit next.
- Why: you asked for team play over a scoreboard, with a rising quota that forces the crew onto deadlier monsters. By day 8 or so the home floors can't pay enough, so you have to go deeper and to the far sites.

## Flashlight Glimmer (build 21)
- Press **F** for a flashlight: a narrow, bright beam on top of the dim head lamp. It runs 25 seconds on a full battery and charges back at half speed while it's off. Every new day starts with it full. The HUD shows the battery.
- A Glimmer caught in any switched-on beam freezes solid and can't blink. It replaces the old rule (two players staring at it), which felt too close to a famous monster from another game, and it works solo too.
- Walls and furniture block the beam. The host counts every battery itself, so a hacked client can't keep a beam on forever.
- The point: one player holds the light while a teammate closes in with the prod, and the battery forces you to time it.

## Doors and the breaker box (build 22)
- Every doorway now has a real door that swings into its room. Stand within 2 m and press **E** to close or open it. It won't close on anyone or anything standing in the doorway.
- A closed door is solid, and specimens can't route through it, so you can shut a Brute or a Skitter in a room, or shut yourself in. A Stalker plans straight through closed doors and smashes one open after pounding on it for 3 seconds.
- Every floor has one **breaker box** in a utility room (boiler room, janitor's closet, supply room, security office or lockers) with an orange BREAKER sign. **E** there cuts or restores the floor's lights.
- In the dark a Stalker only finds you within 8 m, or 30 m if your flashlight is on. Cutting the power is a way to lose a Stalker, but you have to work by flashlight, and the battery is short.
- Why: you asked for real places you can interact with. Doors and breakers are things every real building has, and they give the crew choices during a chase.

## Carts and gurneys (build 23)
- Every floor you open parks two carts in the hallway outside its elevator: mail carts in the office tower, gurneys in the hospital, shopping carts in the mall and supply carts in the amusement park. At most 4 carts exist at once; they all go away when the day ends.
- **Hold right click** on a cart to push it. It rolls along the floor and is never lifted.
- Drop a **stunned** specimen within about 1.3 m of a cart and it gets strapped on, two at most. Strapped down, its stun wears off at half speed. Grab it to take it off. If it wakes up, it climbs off (a Glimmer then starts its fuse as usual).
- Pushing a loaded cart is much faster than carrying: a Brute on a cart slows you to about half speed, against a third of your speed carrying it.
- Wheel the cart into the elevator, up to the roof and into the pen: whatever is strapped on is sold, and the cart stays for the next trip. The prod passes straight past carts.
- Why: you asked for real places you can use during play. Hospitals have gurneys and malls have carts, and hauling is the heart of the game, so this gives the crew a way to plan a big haul instead of one specimen per trip.

## Sparker (build 24)
- A new loot specimen worth $220 that lives in the room with the floor's breaker box. There's one on most floors and two on the lower floors of the mall and the amusement park (none on the first floor of the office tower).
- While the floor has power it is **live**: it crackles and glows, shocks anyone within 2.2 m (12 damage a second and a shove), makes holders let go, and the prod does nothing to it.
- Cut the power at the breaker box and it goes dead. Then stun it, grab it and haul it out like anything else. If someone turns the power back on before it's stunned, it's live again.
- On the roof there's no building power, so a Sparker is always safe up there.
- It's a team job: cutting the power also blinds you, and Stalkers keep hunting in the dark (by flashlight they spot you from further off).
- Why: you asked for monsters with different ways to tackle them. The Sparker turns the breaker box into part of the hunt, and it is nothing like any Lethal Company monster.

## Bloater (build 25)
- A new loot specimen worth $180: big, slow and gentle. One person can carry it even while it's awake. None on the first floor, one a floor in the office tower, two elsewhere.
- If you **let go of it while it's awake**, it pops: the loot is gone and a gas cloud (4 m) hangs there for 6 seconds, hurting anyone inside.
- A stunned Bloater is limp, so you can set it down safely. Set it down beside a cart with room and it rides the cart, awake or not.
- The gas knocks out any Stalker caught in the burst, and keeps hunters out while it lasts. Popping one on purpose costs $180 but can save the crew.
- Why: a monster you have to handle gently, with a hard choice attached, is a different kind of challenge from the fighters and runners.

## Copycat (build 26)
- A new loot specimen worth $260. It sits still disguised as a stack of wooden crates, the same crates the storerooms and loading docks have. None on the first two floors, one a floor, two on the lower amusement park floors.
- The tell: real crates always stand against a wall. A Copycat waits in the middle of a room. Nothing shows under the crosshair when you point at it, and aim help skips it, so you have to point at the right crate.
- A flashlight beam on it shows two glowing eyes.
- Walk within 2 m of it with your back turned and it bites (15 hp) and shoves you, then runs. Once nobody is within 8 m it hides again somewhere new.
- A prod on the right crate knocks it out of its disguise, and then it's ordinary loot to carry. Guessing wrong wastes a prod charge.
- Why: a monster you have to find and read the room for, rather than outrun or outfight.

## Burrower (build 27)
- A new loot specimen worth $300. It lives in the bottom two floors of each building, the basements, with two on the amusement park's deepest floor.
- It moves under the floor, so all you see is a bulge in the floor sliding along. You can walk over it, and you can't prod or grab it while it's down there.
- It hunts by sound. Sprinting within 16 m draws it; walking, or carrying something heavy, is quiet. Catch up to a runner and it bursts up under them (20 hp and a shove).
- Make noise and then stop, and it comes up where it last heard you, without hurting anyone. It stays up for 4 seconds: prod it then, or it digs back down.
- The team play: one person sprints as bait and stops, another waits there with the prod.
- Why: a monster you lure instead of chase, and that punishes the habit of sprinting everywhere.
- Changed from the first plan: the plan said it would move through vents and be lured with food. The game has no vents, so it moves under the floor and is lured by noise, or by Food Bait (below).

## Food Bait (build 28)
- A new store item: $60 each, up to three a day, shared by the crew like the bank. Leftover bait spoils overnight.
- Press G on a floor to drop one where you stand. Any Burrower within 25 m smells it, tunnels over and comes up quietly to eat it, staying up for 10 seconds instead of 4. Bait beats noise: a hungry Burrower ignores runners.
- Bait lies on the floor for 60 seconds, and is gone when the crew leaves the floor.
- The host keeps the count and decides where bait lies, so a client can't fake bait it never bought.
- Why: a quiet, planned way to catch a Burrower, for crews who'd rather spend money than risk a runner.

## Credits screen (build 29)
- A Credits button on the title screen and in the Esc menu opens a scrolling list of who made what, where it came from and its license, ending with the Godot Engine's MIT license text. Esc backs out of it.
- The list lives in scripts/credits.gd. Every file put under assets/ must have an entry there with its author, source and license, or the selftest fails. So nothing downloaded can ship uncredited.
- Build 30 added the first downloaded assets (Poly Haven textures, below), each with its own entry.

## Photo textures (build 30)
- Eight CC0 textures from Poly Haven (https://polyhaven.com) now cover the surfaces you look at most: tile floors (`floor_tile`), mall hallways (`floor_marble`), wood floors (`floor_wood`), carpet (`floor_carpet`), stairwell and boiler room floors (`floor_metal`), inside walls (`plaster`), streets (`asphalt`) and sidewalks (`sidewalk`).
- Each one is a 512 px grey detail map plus a 256 px normal map, so the game's room colours still tint them (a pale green hospital ward, a purple arcade). In the game they take about 2 MB, GPU-compressed with mipmaps (see the `.import` files).
- `Textures.PHOTO` lists them. Room floors map through `FloorPlan.FLOOR_SURFACE`, so props (desks, sofas, sinks) keep their own looks. If a file is ever missing, the surface falls back to the painted-in-code texture.
- Sources, authors and licenses: the Credits screen, `scripts/credits.gd` and `assets/LICENSES.md`.

## Poly Haven models (build 31)
- Five CC0 models from Poly Haven, real size, textures shrunk to 256 px (about 1 MB on disk): a plastic chair (patient rooms), a wet floor sign (restrooms and janitor's closets), a red barrel (boiler rooms and loading docks), a fire extinguisher (storage rooms and security offices) and a medical case (first aid and supply rooms).
- `Props.MODELS` says which furniture item each one replaces. The model is shown instead of that item's boxes; solid boxes stay as invisible collision, so movement and pathing are unchanged. If a model file is missing, the old boxes show.
- Each is on the Credits screen and in `assets/LICENSES.md`.

## Real sounds (build 32)
40 short CC0 clips from OpenGameArt in `assets/sounds/` (244 KB, mono OGG), played through `scripts/sfx.gd` (`Sfx`). Every computer plays its own copy from things it already knows (a door's state, a monster's mood, how far someone moved), so sounds add almost no network traffic. Every clip is on the credits screen.
- **Footsteps** for every player. Sprinting is louder and carries further, which is also what a Burrower hears.
- **Doors** open, shut and get smashed in; the **breaker** clunks; the **flashlight** clicks; **carts** rattle while pushed and clank when something is strapped on.
- **Each monster has a voice**: Skitters chitter, Brutes grunt and roar when provoked, Glimmers chirp and whoosh when they blink, Stalkers breathe and snarl while hunting, Bloaters burble, a hidden Copycat is silent until it springs, a Burrower rumbles under the floor, and a live Sparker buzzes until the power is cut.
- Hits sound like what hit you (a shock, a bite, a thump), at most every 0.4 s.

## Monster bodies (build 33)
Every monster now has a real body, built in code by `scripts/creatures.gd` (`Creatures`) from a handful of shared shapes, so it adds no files and almost no memory. Bodies animate on every computer from how fast the monster is moving, so this adds no network traffic, and monsters out of sight (or past 45 m) skip the work.
- **Skitter**: a low six-legged beetle with a split shell, four small eyes and twitching feelers. It scuttles on a tripod gait.
- **Brute**: an armoured four-legged charger with a bone face shield, two horns, back plates and a tail.
- **Glimmer**: a hovering glass lantern with a bright core, three orbiting shards and dangling threads.
- **Sparker**: a brass machine bug with a glowing filament under a dome and two copper prongs where the sparks jump.
- **Bloater**: a spotted balloon on tiny feet that breathes in and out and waddles.
- **Copycat**: when it drops the disguise, a crate-shaped mouth on spindly legs that chomps as it runs.
- **Burrower**: a segmented mole-worm with a pink snout and shovel claws.
- **Stalker**: a gaunt crawler with long arms, a cluster of six eyes and a swaying tail.

A knocked-out monster slumps onto its side, and a hunting one moves faster. The selftest checks that every body has its parts, stands on the floor (the Glimmer floats), fits its collision box and moves its legs. `--shot-monsters` saves a close-up of each one.

## Background sound (build 34)
Each building now sounds like itself, through `scripts/ambience.gd` (`Ambience`): 12 more CC0 clips in `assets/sounds/ambient/` (298 KB). It's all worked out on each computer from the floor, the power and where you stand, so it adds no network traffic.
- **A quiet bed for each building**: ventilation in the office tower, fluorescent hum in the hospital, big empty air in the mall, water running through the amusement park's rides.
- **Rooms make their own noise**: boiler rooms rumble, server rooms, the morgue and the food court have motors running, arcades, the park's control room and the funhouse whir, and the taps drip in every restroom. You hear them only within about 13 m, so a sound tells you which room is behind a wall.
- **Cut the breaker and the building goes quiet**: the hum and the machines stop and a low rumble is left (the water keeps running), so you can hear when the power is off. They come back with the lights.
- **Now and then a pipe knocks or a vent gusts** somewhere in the walls, 12 to 22 m away.

## Real furniture (build 35)
Six more CC0 models from Poly Haven replace the boxes for the most common furniture: metal office desks with a chair, worn wooden bookshelves, steel storage shelves, sofas, benches and conference tables with chairs. The solid collision boxes were resized to each model, so what you bump into is what you see. Textures are shrunk to 256 px (1.3 MB for all six). `--shot-props` saves a close-up of each modelled item.

## Real mall and park layouts (build 36)
The mall and the amusement park no longer use the office-style hallway bands (`FloorPlan._generate_mall`, `_generate_park`).
- **Mall:** a two-cell-wide public concourse runs through the middle and opens into a centre court with a fountain, planters, benches, kiosks and directory signs, under skylights. Shops line both sides with open storefronts (a doorway on every cell of frontage, glass shop windows and a coloured sign band). Each floor has a food court and a department store. Restrooms, stockrooms, security, the janitor, the boiler room and the loading dock are back of house, off the service corridors that ring the building and meet the freight elevator.
- **Park:** an open midway in the middle with a carousel, teacups, ticket booths, lamp posts and snack carts, ride buildings standing in it (funhouse, haunted house, bumper cars, each with a way in and a way out), and game booths, snack bars, the arcade, gift shops, restrooms and first aid facing it. Staff lockers, ride control, costumes, the boiler room and the stairwell are backstage on the service path, with a walkway into the midway on each side.
- Shops and attractions have made-up names over their doorways (no real brands). Free-standing decor (`scripts/attractions.gd`) only stands where four hallway cells meet, so it never blocks a spawn spot or a route.

## Not in yet (next steps, in order)

1. Steam lobbies and invites (GodotSteam) instead of IP + port.
2. Proximity voice chat.
3. The infestation climbing the floors, and the rooftop last stand.
4. More real art: models for the props, and music.

## Textures (build 15)
Everything is still built in code: no image files. `scripts/textures.gd` (`Textures`) generates tileable noise textures at startup (about 0.75 s) for asphalt, sidewalk slabs, gravel roofs, tile floors, car paint/glass/tyres, rusty metal and the cracked glowing rock.
- Buildings use a small shader: concrete wall plus window grid, with a few lit windows (`lit_chance` in `FACADE_SHADER`).
- `Level.box(..., kind)` picks the surface ("asphalt", "sidewalk", "roof", "metal", "tile", "paint", "glass", "tire", "rock", "facade:<seed>").
- The asteroid and crater boulder are lumpy noise-displaced meshes (`Textures.rock_mesh`) with glowing cracks.
- Players and specimens are intentionally untextured, and glowing things stay plain so they stay bright.
- These are procedural, so "realistic-ish", not photographic. Real photo textures would need image assets added to the project.

## Dinner and restaurant (build 16)
The home roof is now a rooftop restaurant, and a new run begins at dinner instead of with the asteroid.
- Flow: you step out of the elevator (a short walk, Space skips) and see your wife wave. You get control, but the day has NOT started (`Phase.DINNER`). Walk to her table and press E to begin the evening: the asteroid hits, the diners run to the elevator and vanish (placeholder until we decide what they do), military helicopters bring the specimen cage and float a radio down on a parachute to a random other table. Then the normal day-one briefing runs.
- `scripts/restaurant.gd` (`Restaurant`): tables with white cloths, plates, glasses, planters, trees, string lights, the cage, the radio and the helicopters. Every animation is a function of `evening_t`, so only the start time and the radio table are sent over the network.
- `scripts/opening.gd` (`Opening`): the walk out of the elevator, host only. Joiners spawn just outside the elevator.
- The elevator is against the east wall with its door facing the middle of the roof (`Level.ROOF_CAB_FRONT`).
- The store (B) only opens next to the landed radio.
- Everything is made of simple shapes, so people are recognizable but not photoreal.
- `--shot-dinner` renders screenshots of the whole sequence.

## Table menu, broadcast and TV (build 17)
- **Menu:** Esc now offers Resume, Main menu and Quit. There is no restart-day, restart-run or R key any more. "Main menu" closes the connection and reloads the scene, so the next time you host the whole opening plays again.
- **Skipping:** Esc or Space skips the opening walk (`Opening`).
- **Sitting down:** E at your wife's table (host only) sits you in the chair (`Game.sit_down`, `Game.sitting`) and opens "Tonight's menu": Start the game, Change outfit / skin (placeholder, no function yet), Stand up. While you sit the camera is fixed and `Player` stays pinned to the seat.
- **Your wife's head** follows the local player's eyes (`Restaurant.watch`, `wife_look_target`) but is limited to `WIFE_TURN_MAX` (about 69 degrees), so she never turns past her shoulders.
- **Broadcast:** "Start the game" starts `Restaurant.broadcast_t`. Your phone on the table rings, then an emergency broadcast appears line by line (`Restaurant.broadcast_lines`, drawn by `Hud._refresh_broadcast`): the object is occupied by aliens, the city is evacuating, the military needs them captured, a bounty for each species (taken from `Specimen.SPECIES`). When it ends (about 41 s, or Space to skip) the host calls `_begin_impact`: the asteroid falls and you stand up once it has hit.
- **The TV** replaced the radio (`tv_table`, `tv_near`, `tv_ready`). B or E next to it opens the Alien Bounty Network: the species list, and a "Military store" button. A species' details stay locked until the crew makes contact (stuns it, grabs it, or is hit by it): `Game.seen`, `Game._discover`.
- **Elevators** are rebuilt as one real-looking cab in `Floors.build_cab` (brushed steel, frame, call buttons, handrails, mirror, button panel). All four roofs use it. The coloured pads under the zipline posts are gone.
- **More furniture:** a bar with stools, a lounge (sofas, armchairs, rug, coffee table, lamps), benches, umbrellas, a dessert trolley, a wine stand and a chalkboard menu.
- `--shot-dinner` now also renders the elevator, furniture, table menu, broadcast and TV.

## Real textures on walls, doors, ceilings and furniture (build 37)

Six more photo-scanned Poly Haven textures (CC0), each cut down to a 512 px grey detail map and a
256 px normal map so the game's own colours still tint them (about 400 KB in all):

- **Walls:** the hospital and amusement park use smooth painted plaster, the office and mall keep the
  grey plaster.
- **Ceilings:** a real ceiling texture over every floor.
- **Back rooms:** storage, boiler rooms, stockrooms and the loading dock have worn concrete floors.
- **Doors and wooden furniture:** fine-grained wood.
- **Shelves, lockers, cabinets, machines:** rusty painted metal, so the metal looks used and scratched.
- **Seats, beds and curtains:** a woven fabric.

If any of these files goes missing, the surface falls back to the old painted-in-code look.

The selftest now counts waits in physics steps instead of wall-clock time, so a busy machine can't
make a test fail by dropping frames.

## Grittier crew and monster bodies (build 38)

- **Crew:** each player is now a full crew member instead of a capsule: a worn hazmat suit in their
  colour (woven fabric texture), an olive chest rig with pouches and a radio, reflective tape on the
  arms, legs and chest, rubber boots and gloves, a belt, two air tanks with a hose on the back, and a
  hard helmet with a dark visor, a respirator and a headlamp. Arms and legs swing as they walk (worked
  out from position, so no extra network traffic), and the arms come up when they carry something.
  You never see your own body, so it can't block your view. Built in scripts/crew.gd.
- **Monsters:** leathery hide on the animals, scratched metal on the Sparker and wood grain on the
  Copycat's crate mouth, with bumps from a normal map and dark grime blotches on top. Colours are a
  little duller and the calm glow is lower, so they read as living things in the dark, not toys.
  The state glows (stunned, angry, live) still light the whole body.
- New texture: Brown Leather by Rob Tuytel (Poly Haven, CC0), credited in-game and in assets/LICENSES.md.

## Music (build 39)

- **Three pieces, quiet under the background sound.** A calm piece at home (the restaurant camp,
  the menus, dinner), a sparse, empty piece while you search a floor, and a tense, pulsing piece
  when things turn dangerous: after about 9 PM on the clock, or on a floor whose power is cut.
  Pieces crossfade over a few seconds. Worked out on each computer, so no network traffic.
- **M turns the music on or off.** Music plays on its own "Music" audio bus, so muting it leaves
  the monsters, footsteps and background sound alone.
- Built in scripts/music.gd. All three files together are about 1.2 MB (mono 32 kHz Ogg Vorbis).
- Tracks (all CC0 on OpenGameArt, credited in-game and in assets/LICENSES.md): Contemplation by
  Joth (home), EmptyCity: Background Music by yd (floors), I swear I saw it - background track by
  yd (danger).
