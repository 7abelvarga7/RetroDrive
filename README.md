# LEONIDA · The Weight of No Chains

A single-player driving sandbox with five original districts and ten new regions around them. Run the Windows x64 executable directly. For Hungarian, open **Settings → Language → Magyar** using the arrow keys. **The Weight of No Chains** begins at the trailer park. Jason has $500, a yellow pickup and a meeting at Low Tide. Press **E** to get in. Use **M**, then **Space** for the local map to find Low Tide, approach the gold marker on the highway side of the bar and press **E** from the driver's seat to talk to Brian.

Open `project.godot` in Godot 4.3 or later and press **F5**, or run `godot --headless --path . --editor --import` once before `godot --path .` from the project root. The Windows export is a standalone x64 executable with the game data embedded. The Compatibility renderer keeps the overhead view and HUD on a 640 × 360 grid. First-person and chase views render at 1280 × 720, or 1920 × 1080 on full HD screens, with multisampling and softer distant outlines. The game starts fullscreen. F11 toggles windowed mode even in menus. The picture fills the available area with nearest-neighbor scaling, including exact 3× scaling at 1920 × 1080. Other aspect ratios stretch to fit.

In cars, use the left stick for steering and RT / LT for acceleration and brake or reverse. On unmapped controllers, the vertical left stick can drive until a pedal is detected. Disconnecting the active controller or switching windows while driving pauses the car, including during street laps and Tour Drive. RB offers digital acceleration. Ease the throttle to reduce acceleration. Hold the opposite trigger to brake to a stop and continue in reverse. The Shore chase view pulls back and widens at speed. Precision follows part of the slip angle during a drift. Look around with the right stick.

Set a waypoint on the map for upcoming turns, distance to the junction, arrival and wrong-way guidance. The highlighted route advances along your road and recalculates after a diversion. Boats and aircraft use direct distances.

## World Tour

Leonida opens at Tour HQ. Choose **Story** to continue your street save or **Free Drive** if you have enabled Mode 2. Open HQ again from the street with **F12** or **Start → R3**. The direct race, arena and garage shortcuts still work. Launching with `--classic` skips HQ and keeps the original mission set.

Choose **Drivers** first to create or switch a local profile. Guest also saves progress. Choose **World Tour** for a 25-stop season. **N / Y** starts the first unfinished event from HQ, or takes you to the next unfinished stop after a successful result. All three districts are open from the start. Each includes four Jet Rally races, a freestyle park, an arena challenge, a street race and a Grand Prix.

| In the tour book | Keyboard | Gamepad |
| --- | --- | --- |
| Pick an event | Up / Down | D-pad or left stick |
| Change district | Q / E | LB / RB |
| Set pace from Cruise to Apex | Left / Right | D-pad or left stick |
| Open your tour garage | F8 | X |
| Choose driver | F2 | View |
| Set street GPS and return to driving | M | R3 |
| Drive to the selected stop | F5 | L3 |
| Start selected event | Enter | A |
| Return to HQ | Esc | B |

Your tour car follows you between disciplines. Street races and Grand Prix use road handling. Jet Rally and Afterburn use aerial controls. The seven tour paces adjust rivals and clocks independently of the Grand Prix ranking system. Freestyle parks and Glassworks have fixed objectives. Personal garage builds, pace, stamps, practice times and event records follow the selected driver. Story saves, custom circuits and ordinary street presets stay on this device. Existing common arena presets are copied into a driver's garage on first use. The previous readable version of each driver and garage configuration is kept for recovery.

- Finish on the podium on Lento Lights, Glades Run and Port Circuit. These routes run through the street map without replacing the routes you draw in the editor. Take a podium at each of the three regional Grand Prix circuits as well.
- Win each arena challenge and Jet Rally race without recovery assistance. Earn 1,000 points in each freestyle park, then pause and press **N / Y** to move on. You can stay to improve your score.
- Collect 24 stamps to open **Midnight Crown**. Beat the pace car across two laps, 36 gates and five different ball types to earn the ice trail. Earlier Jet Rally stamps still count.
- For a practice lap, drive through the checkered arch at any of the ten open-world motor parks in the direction of the arrows. Follow the mint sector markers on the road and minimap. After a full lap, the timer rolls into the next attempt and compares your splits against your fastest lap with that driver. Leaving the track or changing cars ends the attempt.

Run `godot --headless --path . -s tests/headquarters.gd` to check the driver saves, GPS, menus, route previews, event transitions, practice timing and championship finish.

## Tour Drive

Choose **Tour Drive** in HQ or press **F5 / L3** in the book. You arrive at the selected venue in your garage car. Jump, dodge, slide and boost on the streets using the arena inputs. The battery recharges on the ground, faster while drifting. The trip uses the free-drive world. Selecting Story at HQ restores the last story checkpoint and leaves your saved Mode 2 preference alone.

| On the road | Keyboard | Gamepad |
| --- | --- | --- |
| Start the event near its gate | Enter | D-pad up |
| Return to the gate | F5 | D-pad down |
| Travel to the next stop | Period | D-pad right |
| Cycle the ball and serve it again at a shooting gate | T | D-pad left |
| Recover on the road | R | R3 |
| Step out on the ground | F | Y |
| Open HQ and garage | F12 then F8 | Start then R3, then X |

Use F8 for a pit stop directly from the car. At a successful finish, **N / Y** takes you to the next event's location. Back out to resume driving at the same stop. Crossing the start arch at any of the ten motor parks also starts a timed skill lap. Thread mint gates, jump through blue rings, knock the ball through pink rings and slide through gold. Each success restores boost. Link consecutive hits for up to 4× points. Best lap time and best score are saved separately.

## Choosing a ball and aiming

In **Afterburn**, highlight **The Hangar** or **Tideline Duel** and use **T / Start** or click the ball chip. In the Hangar you can also press **T / D-pad left** while driving. Your selection follows your driver into Tour Drive. Special challenges keep their own rules. Hangar and Duel records are separated by ball.

| Ball | How it plays |
| --- | --- |
| Pulse | Standard weight, spin and rebound. Start here for controlled touches. |
| Foam | Large and light. Gets airborne with a gentle bumper hit. |
| Core | Small and heavy. Rebounds stay low and hard hits slow the car more. |
| Comet | The smallest and fastest. Banks sharply off the side walls. |
| Orbit | Lower gravity and longer aerial carries. |

Use **Tab / Y** for ball camera in an arena. Approach straight for a centred hit and move the contact toward a corner to cut across the ball. Mint dots show the likely outgoing shot if you hold your inputs. The gold dot ends the preview. The preview includes wall and floor rebounds and stops near bumpers. It assumes the ball travels freely after the strike, without another player or a second hit. Toggle **Shot Guide** in **Afterburn → Pit Setup**. Run `godot --headless --path . -s tests/drive.gd` to check all five shots and the street-to-event transitions.

## Jet Rally

Press **F1** on the street or in Grand Prix setup. On a controller use **Start → L3** from the street, **L3** in Grand Prix setup or **View** in the Afterburn menu. Pick a Grand Prix driver with **F6 → F2** before you start if you want a separate stamp book. Guest has its own progress.

Each region contains four races, a freestyle park, a full Grand Prix podium challenge against opponents and an Afterburn win. The races follow the compact practice roads and rounded city loops. The street GPS leads to the corresponding motor park or neighbourhood. Launching an event freezes the street scene and loads its closed-course version. Your street position and traffic return when you leave.

| Region | Races | Park | Grand Prix | Afterburn |
| --- | --- | --- | --- | --- |
| South Coast | Coast Kick, Key Lento Express, Mango Minute, Runway 09 | Tidal Basin | Coral Promenade | Sunset Circuit |
| High Country | Dust Devil, Swamp Freight, Canopy Run, Solar Eclipse | The Quarry | Red Mesa | Glassworks |
| City Lights | Crane Chase, Night Mail, Big Top, Bella Finale | Free Port | Port Meridian | Tideline Duel |

- **Drive** through the checkpoints in order. **Pink** means shoot the ball across the gate first. The rails guide a forward shot through bends. Hit the centre in under 1.6 seconds for a power shot. Missing the ball resets the attempt while the clock runs.
- **Blue** arrows launch you. Hit the blue ring in the air or cut across the lane through a mint ring for a clean gate. Three clean gates in a row give 2.4 seconds of free boost. Draft close behind the pace car or hold a controlled powerslide to refill.
- **Pace Duel** pits you against a non-contact pace car. Clean gates briefly slow it down. **Ball Relay** alternates shots with flying gates. **Time Bank** starts with a partial clock and pays time at each crossing. **Slalom** rewards switching lanes and taking launch pads. Each has seven pace settings.
- **Freestyle** has unlimited boost and no time limit. Fly through blue rings and shoot balls through pink rings. Chain hits within 5.5 seconds for up to 8× points. Score 1,000 for the park stamp. The Quarry adds bumpers and Free Port puts three balls in play. Completing a region's seven stamps changes the high-speed trail for Jet Rally and Afterburn.
- **Records** are per driver, route, pace, vehicle and applicable handling tune. Jet Rally never changes competitive RP. Pick the next round from the finish screen or retry immediately.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Pick event / adjust pace | Up, down / left, right | D-pad |
| Change car / open garage | Q, E / F8 | LB, RB / R3 |
| Route to event on street GPS | M | Start |
| Take selected build to regional Grand Prix | F6 | Y |
| Select regional Afterburn event | F9 | L3 |
| Start / pause | Enter / Esc | A / Start |
| Recover car and missed shot | R | R3 |
| Cycle, recall or lob park ball | T, F, G | D-pad left, up, right |
| Retry / next event at finish | Enter / N | A / Y |
| Return to tour from pause or finish | Backspace | B |

Use the Afterburn driving controls below. Run `godot --headless --path . -s tests/rush.gd` for full runs at Sport pace, controller navigation, park scoring, profile checks and street restoration.

## Shore Drive

Open **F10 → F8**, or **Start → View → click the right stick**. This garage has 27 vehicles adapted from WorldCraft alongside Manta, Talon and Pickup. Rotate the preview with the right stick. Choose a car with **Q / E** or **LB / RB**. Use arrows or the D-pad to change rows and values. Changes save per vehicle when you leave with Enter, Esc, A or B. R or X resets just the current car.

- **Handling** and **Camera** switch independently between Shore and Precision. Shore has progressive steering, a short jump buffer, a second jump available throughout flight, stick-controlled rotation and a speed-sensitive chase view. Precision keeps the calibrated arena handling. The five school drills use the original three competition hulls.
- Tune engine, gearing, brakes, steering lock and response, grip, downforce and aerial agility. The eight sliders apply to Shore handling. Paint, accent and rim options depend on the model. The board and eleven small vehicles also take any of twelve riders with independent fur colours.
- **Grand Prix** has a vehicle slot for the current Shore garage build. Go left from Rally to find it. Press F8 or X on that slot to change cars and tune the build. Its lap records and ghosts are separate. Cosmetic changes keep existing times.
- **Mode 2** lets you take a loan car onto the street. Open the Shore garage while on foot outdoors and press **F4 / Y**. This reuses one loan car and checks for space around the player. The original street controls apply. Stop to tune the loan car with F8.
- **Chase view** is the default in all ten events. Afterburn and Jet Rally start with the Manta and Precision controls. The arena garage stores handling and camera choices separately from road builds. On first selection it carries across saved colours and tuning values. R or X in this garage restores Precision for that vehicle. Tap **Tab / Y** for ball or gate tracking. Hold **V / D-pad down** to look behind. RT and LT drive, A jumps, B boosts, X slides or rolls in the air. Use the left stick for pitch and yaw. Tapes preserve the handling and vehicle used at recording time.

### Shore Run

While driving in the Hangar, press **F1 / left stick click** for a ten-gate course. The clock starts on movement. Use the blue launch pad before the high ring. Drums, cones and tyre stacks move when hit. Press **R / right stick click** to restart or **F1 / left stick click** to return to the ball.

Press **T / D-pad left** on the standard course to build a route. Drive or fly to a location and use **F / D-pad up** to place a gate, **G / D-pad right** to undo and **T / D-pad left** to save and race. Place 3–24 gates at least 8 metres apart, away from the boundary. The last saved course loads first. On that course, T or D-pad left switches back to the standard course. Each route and handling setup has its own best time.

## Afterburn

Open **F10**, choose **Afterburn** from Pause, or press **Start then View** on a controller. Use up/down to browse events, left/right for difficulty or the practice ball, and Q/E or LB/RB to pick a chassis. Press Enter or A to launch. Esc or Start pauses. From pause, use R or X to restart, Backspace or B to return to the event list. Leave the list with Esc or B to return to the city or the pause menu you came from.

Press **F9** or click the **left stick** in the event list for **Driving School**. Use up/down for a drill and left/right for a car. Enter or A starts the countdown. Backspace or View instantly retries during a drill. Esc or B from the school list returns to the previous event.

| Drill | What counts |
| --- | --- |
| Power Shot | Put the whole ball across the far goal line. |
| Meet the Lob | Touch the ball at least two metres up before the first bounce. |
| Last Defender | Turn the incoming shot back towards midfield. |
| Wall Run | Pass through the ring while driving on the wall. |
| Drift Gates | Cross four gates in sequence with at least 0.15 seconds of powersliding while steering. |

The school saves separate medals and times for each chassis. Slalom gates also show your split against the previous best. Training tapes stay in The Hangar.

Press **F3 or X** on the event list to open Pit Setup. Adjust steering, air control, stick and dodge thresholds, inversion, camera, vibration and Manta paint. Q/E or LB/RB jumps between settings and bindings. Select an action and press Enter or A, then press a key or button. A conflicting binding swaps places. Esc or B saves changes. F2 or Y opens pad calibration.

For a short competition car, choose **Manta**. It has a short wheelbase, a wide contact patch and exposed wheels. Try the Talon for reach and straight-line speed, or the pickup for stronger hits. The arena uses its own 120 Hz movement simulation. Road cars use the ground handling model with the selected build’s power and grip. Jumping, boost flight and the wall transitions are arena mechanics.

| Action | Controller | Keyboard or mouse |
| --- | --- | --- |
| Accelerate / brake and reverse | RT / LT | W / S or ↑ / ↓ |
| Steer or yaw | Left stick horizontal | A / D or ← / → |
| Pitch nose up / down in flight | Pull back / push forward | S / W |
| Jump, hold for height | A | Space or right click |
| Boost | B | Shift or left click |
| Powerslide or free air roll | X and steer | Ctrl and steer |
| Roll left / right | LB / RB | Q / E or C |
| Switch between follow and ball or gate camera | Y | Tab |
| Look around / hold rear view | Right stick / D-pad down | Middle-button drag / V |
| Car recovery / Hangar ball reset | Right stick click / D-pad up | R / F |
| Hangar full reset | View | Backspace |
| Hangar lob / change ball | D-pad right / left | G / T |
| Select next live ball in Prism Pool | D-pad left | T |

**Recovery** resets your car in the Hangar, restarts a drill or Shore Run, or recovers you during an event. Using recovery in a scored event lets you finish without posting a record. In a duel or save challenge the ball stays live. Existing custom bindings take precedence over defaults.

Shore uses separate axes for steering and pitch, with 15% dead zones on each and 5% on the triggers. The right stick orbits the last upright heading during a flip. The arrow keys let you accelerate without pitching. In the air only boost adds forward thrust. Pit Setup has separate dead zone and dodge controls for Shore and Precision.

In **The Hangar**, press F6 to start recording from the marked grid. Press it again to save, or drive for 30 seconds. F7 replays the last take and pauses at the end. F5 shows the hitbox, wheel contacts, velocity and a gravity-only flight estimate. While paused, F8 advances one simulation tick. F5 hides diagnostics. See [Afterburn calibration](AFTERBURN_CALIBRATION.md) for measurements and test coverage.

For a double jump, press jump again with the stick centred. Hold a direction on the second tap to dodge. Counter-pitch during a flip to cut its rotation short. Try dodging just before touchdown to carry speed along the floor. Jump from a curved wall, roll over and catch an airborne ball squarely on all four wheels to earn another dodge. Gold pads restore boost and blue pads launch you. A dashed circle marks the ball's shadow. Four short white ticks estimate its landing before a rebound.

| Event | Objective |
| --- | --- |
| The Hangar | Practise wall launches and aerial shots with unlimited fuel. Keep a five-ball selection on hand and beat your longest uninterrupted juggle. |
| Tideline Duel | Score in the pink goal against a rival. First to three or lead at 150 seconds. A tie goes to sudden death. |
| Mango Relay | Take the heavy Core through six zones in order. |
| Pinball Pier | Bank the Comet off spring bumpers and break six targets on two levels. |
| Sunset Circuit | Beat the rival through 20 gates, including two raised crossings each lap. |
| Last Light | Defend the mint goal against ten serves. Save seven to pass. |
| Glassworks | Knock out all 18 crystals with the Core before time expires. |
| Moonshot | Land three shots through the raised hoop from above. Try rolling the ball over a blue launcher. |
| Prism Pool | Sink three balls in matching magnetic pockets, avoiding the bumpers. |
| Cloud Run | Fly through 12 elevated rings with unlimited boost. |

Duel, Circuit and Last Light use 25 levels. Timed solo events have fixed medal targets. Practice resets are disabled in scored events. Use the pause menu to restart a scored attempt. Personal bests and race splits stay in `user://afterburn.cfg` by event, car and applicable level. Run `godot --headless --path . -s tests/arcade.gd` to test the mode.

## Highlands and the ten motor parks

The world spans **25.6 × 19.712 km**, about **505 km² including water**. Four highway connections lead out from the original islands. The coast, estuaries and lagoons share one shoreline field between the map and terrain. Zoom in to see individual roofs and drives. The outer loop and inland passes add 180 km of roads, four mountain tunnels and over 5,000 homes and workshops. Try the west canyon road, the northern switchbacks through Cedar Summit or the drive from Mango Estate to Laguna Palms.

Open **M / View** and select a pink chequered pin for road directions. When free to travel on foot, press **F / D-pad up** to ride the bus there. Find a car at the paddock, enter through the gap to the right of the timing gantry and drive a practice lap. **F6 / Start then X** selects the local venue. These ten practice loops keep their footprints on the island. Timed events load the extended course in a separate race session, then return you to the same vehicle and location.

## Tuning

After choosing a circuit and vehicle, open the **Garage** row or press **F8 / X**. Rotate a car with **Q / E**, the right stick, the bumpers or a click on the preview. For the eleven standard race cars, **T / Y** applies a suggested setup for the selected track. This keeps your paint and other bodywork. The Shore slot opens its own garage. In the main world take a car or truck and press **F8** or **Pause then LB**. Use arrows, left stick or D-pad to select and adjust. **Enter / A** saves the build, **R / X** resets the draft and **Esc / B** cancels. Profiles in `user://workshop.cfg` are shared by model across race and free drive. They leave inventory and garage purchases intact.

- Increase power for acceleration and top speed. Taller gearing adds straight-line speed at the expense of acceleration. The speed estimates exclude optional purchased parts and nitro.
- Adjust brakes, tyre grip, steering response and suspension. Try less grip for drifting.
- Preview body colour, wheels, aero kit, wing and accent. Wheel finishes are available on the sculpted models with separate rims. On competition circuits a taller rear wing adds high-speed downforce and drag. The live readout shows the gearing limit, engine torque, grip and brake strength. Actual top speed depends on drag, slope and wind.
- Circuit speed limits are 46% higher and acceleration and braking are 30% stronger before tuning. Opponents share the vehicle physics, plan corner speeds and braking distances, and commit to passing lanes. Start at the rear of the pack or choose a solo run.

## Grand Prix

Press **F6** or choose **Grand Prix** from Pause. On a controller press **Start**, then **X**. Use the arrows, D-pad or left stick to select a row and change its value. Choose **Start race** with **Enter** or **A**. Pick one of eleven cars or the current Shore build, one to five laps and up to five opponents. Changing circuits selects a recommended car. You can override it on the vehicle row. Choose zero for a time trial.

- **Driver profiles — F2 / View.** Select an empty slot and enter a name with the keyboard, mouse or D-pad. On a controller use **A** to type, **X** to delete and **Y** to save. Sign in by selecting a driver. The last active driver is remembered. The six local profiles keep independent results, records, ghost runs and casual settings in this installation. Guest keeps earlier records. Cars and custom tracks are shared. There is no network account or password.
- **Casual — F3 / R3 toggles mode.** Pick any of 300 levels. The original 200 retain their original performance. Ten more bands add 100 steps above Grandmaster, ending with Impossible at 300. Use left/right to adjust by one, **Q / E** or **LB / RB** on the difficulty row to jump eight, **Home / End** for the endpoints or drag the bar. Level 200 uses high-performance rivals with stronger engines, brakes and tyres. Rivals plan braking from the road ahead and run their own pace throughout the race. Starting a race remembers your choice. Casual racing and test drives never change your rating.
- **Competitive** requires a named driver. Race five rivals on any of the 30 permanent circuits. Five placement races lead into eight ranks, Bronze to Champion, with a 0–3,000 point rating. Each finish updates the next race using your position, expected performance, gap to the fastest rival and recoveries. Your recent road, Formula and rally results adjust each discipline separately by up to 15 levels. The profile shows recent races, your peak rating, wins, podiums, clean runs, streak and retirements. Leaving or restarting after the green light costs 50 points, including a game closed mid-race. Custom courses and time trials use Casual. Opening the builder switches back to Casual.

In a time trial, complete a clean run to save a translucent, collision-free ghost. The next run on the same route, lap count, car and tuning shows your time difference. A negative split means you are ahead. Toggle playback with **G / RB** in setup with zero opponents. Each lap has three timed sectors. The results show your final lap against the previous ghost. Using recovery or exceeding the two-hour recording limit leaves your saved ghost untouched. These local recordings live in separate `user://gp-*.dat` files. The extended circuits have separate records. The original times stay in the local save, and custom street loops keep their previous times and ghosts.

The speed display includes gear and revs. On competition circuits it also shows the road surface and grade. The setup graph shows elevation and total climb, with gold segments for tunnels. Corner chevrons indicate direction and severity. A pink braking cue estimates when to slow down from your current speed and tuning. A controller disconnect or loss of window focus pauses an active race.

The finish camera follows your car in slow motion. Press **Enter / A** to skip to the live standings. Rivals still on the road keep racing. Each finish is timed within the simulation step. Press **Enter / A** on the results screen to retry or **Esc / B** to return to setup.

The 30 Grand Prix circuits cover **281.47 km** for one lap of each course. The original 20 now span **170.35 km** together, up from 84.62 km. They have longer approaches, extra sectors and increased elevation changes. The ten motor parks in free drive retain compact practice layouts. Open Grand Prix for the full-length races.

Use **Page Up / Page Down** to go back or forward ten events. **LB** cycles forward through the three pages. From Coral Promenade, tap LB twice to jump to Sapphire GP. The track preview and elevation strip share the same surface colours. Mint marks asphalt, blue marks wet pavement and earth colours mark loose surfaces. The HUD warns you before a surface change. Use the 150, 100 and 50 metre boards on longer approaches to learn your braking points.

| New event | Lap | What to try |
| --- | ---: | --- |
| 21 · Sapphire GP | 9.23 km | Build speed along the pit straight in the Vortex F, then link the double apex. |
| 22 · Devil's Wash | 10.31 km | Keep your 4×4 settled as the riverbed changes from gravel to rock, sand and clay. |
| 23 · Polar Switch | 10.55 km | Brake before turning on snow. Watch for wet patches between mountain tunnels. |
| 24 · Bella Notte | 9.23 km | Thread a single-seater through a neon street course after dark. |
| 25 · Blackwater | 8.89 km | Brake early for the two mud sections and accelerate as you reach firmer ground. |
| 26 · Skyline 300 | 10.89 km | Take a Formula car over a mountain pass and through four tunnels. |
| 27 · Twin Caldera | 12.17 km | Carry speed across sand and rock in the lightweight buggy. |
| 28 · Breakwater GT | 11.26 km | Use the dry section between wet dockside straights to pass. |
| 29 · Timberline | 11.28 km | Hold a pickup steady through forest switchbacks, mud and loose stone. |
| 30 · Sunset Twelve | 17.31 km | Manage four tunnels, gravel and wet pavement on the longest lap. |

**Driving the expanded circuits.** The Vortex F uses an eight-speed sequential automatic. Road and rally cars have different six-speed gearing. Pickups and 4×4s run a five-speed box. A shift briefly cuts drive, and lifting the throttle gives stronger engine braking higher in the rev range. The audio and rev bar follow the gearbox. On descents, leave extra braking room. Each tyre shares its grip between braking and cornering, so ease off the brakes as you turn in. A wheel over the shoulder loses grip independently. Suspension and body attitude follow the road at all four wheels, including the changing crossfall of rough tracks.

The racing model uses a track height profile and horizontal collision boundaries, with assisted steering, brake modulation and traction control. Custom city loops retain the street handling model. Full-distance checks run five rivals at levels 1, 100, 200 and 300 on all 30 circuits with `godot --headless --path . -s tests/endurance.gd`. The short suite checks stopping and turning on different surfaces, gear sequences, wheelspin, airtime and layout continuity.

### Circuit builder

Open **Circuit Builder** from Grand Prix with **F7 / Y**. The separate Route Editor still builds short races on the original city streets.

1. Choose one of eight local slots. New slots start with editable templates. The themes are Formula, Baja 4×4, Forest Rally, Snow Rally, Night GP, Endurance, Mud Cross and Coast GT. Adjust hills, ramp permission, scenery variation and direction. The biome changes surfaces, landmarks, the recommended car and opponents. **Load Template** replaces the draft shape. **Clear Pins** starts a blank canvas.
2. Drag pins on the terrain map to preview new bends in turquoise. Pink lines flag an invalid move. Click to add or split a segment, and use the wheel to zoom around the pointer. Pan with the middle button. **Tab / LB** switches between settings and the 180 m grid. Move with arrows or the D-pad. **Enter / A** adds, picks up or drops a pin. **Delete / RB** removes a point. **Backspace / X** or right click undoes the last geometry edit. **C / View** redoes it. Use **+ / −** to zoom, **0** to fit the map or **R3** to cycle zoom.
3. Build a loop with 4 to 32 points. Keep the edges apart and avoid crossings and excessively sharp corners. The longest straight holds the starting grid. The map shows district names and a distance scale over the circuit's terrain heights and road geometry. Trees and buildings indicate the district type. Point at the route for local grade, altitude, surface and a marker on the elevation chart. Gold dashes show tunnels and pink dots show ramps. Ramps only appear where slope, braking room, surface and tunnel clearances allow.
4. **T / L3** test-drives a valid draft from the nearest section to the cursor in edit mode, or the start line in settings. **Esc / B** returns to the same draft without changing your save.
5. **Space / Y** saves the circuit. Confirm a changed existing slot by saving again. **Esc / B** cancels a point move, leaves the grid, then backs out. Choose Garage or Start Race after saving. Saved courses follow the city slots in the circuit selector. Each layout has its own lap times and ghost recordings.

### Reading the circuit

The 30 competition venues now have separate scenery sequences. Watch the caption above the map as you change districts. Summit Pass, Pine Ridge, Red Mesa, Solar Valley, Apex International, Crown Endurance, Sapphire GP, Polar Switch, Breakwater GT and Sunset Twelve have larger elevation changes. The revised profiles use new records so previous times stay in the save.

Copper Baja, Frostline, Sunsea Dunes, Cypress Cross, Iron Pit, Devil's Wash, Polar Switch, Blackwater, Twin Caldera and Timberline have 141 ramp sections between them. The painted arrows mark takeoff. Amber gates indicate a tabletop, turquoise gates a step down and coral gates paired rollers. On a double, save enough suspension travel for the second compression.

- **Breakwater GT and Neon Quays.** Blue pools reduce grip most at high speed. Braking with just the left or right wheels in water can pull the car off line. Look for ice on Polar Switch, soft clay at Blackwater and loose rubber on the outside of asphalt bends.
- **Twin Caldera and Copper Baja.** Yellow crest boards stand about 40 m before the rise. Ease off before the crest to stay planted. If you launch, straighten the wheels before landing. The minimap caption gives the distance to the next ramp when you approach it.
- **Skyline 300 and Aero Club.** Windsocks show the local direction. The arrows below the speed display warn of a strong crosswind in km/h. Expect a change at tunnel portals. Follow directly behind a fast rival to reduce drag. The DRAFT indicator disappears as you pull out to pass.
- **Runoff.** The outside of a corner can open into pavement, gravel, mud, sand or snow. You can cross the kerb and steer back before the rail. Ease off and rejoin at a shallow angle. Orange cones can tumble away when clipped. They reset on a race restart.
- **Feedback.** Watch the tyre spray and tracks. Listen for changes in wind, gravel and rumble-strip noise. Compatible controllers give short pulses on kerbs, landings and impacts. Time trials use separate records for the new conditions to keep older saves intact.

**Route editor** opens the selected district. Choose Key Lento, Port Leonida or Glades with left and right. Visit at least four neighboring intersections and return to the first pin. The gold dashed line marks a valid closing link. A district keeps your last saved loop. Editing a route leaves the previous version intact until you save. Records are separate for each layout, vehicle, mechanical setup and lap count in user://grandprix.cfg.

| Action | Keyboard or mouse | Controller |
| --- | --- | --- |
| Place pin | Arrows and Enter or click | D-pad and A |
| Undo / clear | Backspace or right-click / Delete | X to undo |
| Close and save | Space or select first pin | Y or select first pin |
| Recover on track, two-second penalty | R | Y |
| Change view | F4 | L3 |
| Pause / resume | Esc | Start |
| Restart while paused | R | Y |
| Quit to race setup while paused | Backspace | X |
| Return to free drive or story from setup | Esc | B |

A race suspends the world, mission clock and traffic. Returning restores your vehicle and mission. The position display counts completed laps and distance along the course. Follow the chevrons, especially at street junctions.

## Mode 2

Choose **Pause → Mode 2** and confirm with **Enter** or **A**. This reloads the scene. The setting persists in user://play.cfg. Story progress stays separate. Mode 2 starts beside a parked rally car and keeps exploration, the map, first person and Grand Prix available. Use parked vehicles or take the wheel of a stopped civilian car. The mode omits crime missions, combat, wanted levels, pedestrian knockdowns and damage. Toggle it off to resume the story from its save. It is a gameplay setting, with no parental lock.

## Controls

| Input | Action |
| --- | --- |
| WASD | Move relative to the screen. In a vehicle, W accelerates, S brakes or reverses and A/D steer. |
| Shift | Run on foot. In the seaplane, gain speed with W first, then hold Shift to climb. |
| Ctrl | Descend in the seaplane. Slow flight also loses altitude. |
| E | Enter or exit a vehicle, interact at an objective, or repair at Mari's unlocked garage. |
| E or Enter | Advance dialogue. Enter returns after BOOKED or WASTED. |
| 1 / 2 and A / B | Choose at the pier and at the bridge respectively. |
| J / right stick click | Sound the road vehicle horn. Map controls take priority while browsing. |
| Space | Handbrake on the road or release a crate in flight. |
| Tab | Tap to switch between Jason and Mari. Hold for the wheel, use Q to change pages and point before releasing. Keys 1–9 select page one directly. |
| P | Open the phone. Up/down selects an app, left/right changes the option and Enter confirms. |
| I / T | Browse gear with the arrows, Enter to use. In a vehicle, T moves a stack between your inventory and trunk. |
| F4 | Cycle overhead, first person, close chase and wide chase. Look with the mouse. Use Esc for the pause menu and mouse cursor. |
| C / H | Toggle crouch / enter a nearby property on foot. Boarding, switching heroes and reloading reset crouch. Inside, walk to the counter and use F, V for a register raid where available, or E to exit. |
| F / G | On foot, F boards a nearby vehicle directly, even at an objective. While driving, F uses the vehicle utility. G opens the mod shop with a vehicle at Mari’s Auto or Metro Customs. |
| F5 / F9 | Save / reload the latest profile. |
| X / B | Surrender at three or more stars / pay $500 bail in prison. To escape, use E at the yard panel and again at the west gate. |
| Right / left mouse | Aim / use the selected item on foot. |
| M | Toggle the map. Space toggles the local Key Lento map. On the atlas, scroll to zoom, use arrows or drag with the middle button to pan, click for GPS, right-click to clear and press V to filter. Gold marks the objective, red marks threats and turquoise marks shortcuts. |
| Esc | Pause. Use arrows to adjust VSync, preview lighting, hold or accelerate the day, toggle the profiler or switch between English and Magyar. The language choice is saved separately from the story checkpoint. |
| F3 / F11 | Toggle the frame-rate and draw-call display / fullscreen. |
| R | Recover at the current checkpoint. Chases restart at their staging areas. |

## Controller

**GameSir Nova Lite on Windows** is the default layout. For USB or the wireless receiver, use green XInput mode. Hold View + Menu to cycle modes if needed. If a button repeats and the light flashes red, double-tap M to disable turbo. See [GameSir’s Nova Lite FAQ](https://gamesir.com/pages/faq-questions-about-nova-lite).

RT accelerates, LT brakes and reverses, the left stick steers and the right stick looks around. In the city, Y enters or exits and L3 changes view. In a closed arena, Y tracks the ball. A jumps, B boosts and X slides with a rocket car. Open **Pause → RB** to inspect live inputs. Previously calibrated layouts take priority. Press **F3** inside setup to remove the override for the selected controller.

If LT moves the camera, open **Tour HQ → F7 / RB → LT + Camera**. With both sticks centred and both triggers released, tap A. Fully squeeze and release LT, then RT. Move the right stick right, let it centre, then move it down and let it centre. The game saves the four inputs for the connected controller. Your steering and face buttons stay unchanged. From the street, **F2 then F4** opens the same setup.

For a full remap from the street, press **F2** or **Pause → RB** to learn its layout. Start with both sticks centred and the triggers released. Follow the prompts on that controller, releasing each input before the next one. Press A to return. The layout is saved by device name and GUID in `user://controller.cfg`. F3 inside setup restores the default layout.

Press a button or move a stick to switch to controller prompts. The layout uses Xbox button names. Keyboard and mouse remain available.

| Input | Action |
| --- | --- |
| Left stick · RT · LT | Walk or steer, accelerate, brake or reverse |
| A · B | Run on foot. In vehicles use A for the handbrake or a supply drop, B for installed nitro |
| Y · X | Board or leave a vehicle, otherwise interact · board directly on foot, use a vehicle utility or transfer inventory. When a car overlaps an objective, D-pad left interacts. |
| Left stick click (L3) | Cycle overhead, first person, close chase and wide chase on foot, in vehicles and on the train. Left stick movement and steering stay available. |
| RB · right stick | Toggle crouch on foot, accelerate in a car · look around in first person and chase views, pan in overhead driving or aim on foot. Aircraft retain vertical lift control. |
| LB · RB | Tap LB to switch character or hold it and aim the right stick to select on the wheel. RB changes page |
| D-pad ↑ ↓ ← → | Phone, inventory, enter property or use register, customs or bail |
| Menu · View | Pause or open map |
| Map | Left stick moves the pointer, right stick pans, LB/RB zoom, A sets GPS, X clears, Y switches maps, ↑ takes the bus, ↓ filters, B closes |
| Menus | Left stick or D-pad navigates, A confirms, B returns. Use A/B for story choices |

## Island roads and water routes

Press **M** to see the entire island chain. A cyan line follows the road network to your pin, with direct guidance for sea and air travel. A claimed parking spot stays empty for at least three minutes of simulation time. It can refill only after you are more than 135 m away. The original 8.192 × 6.144 km island chart sits in the middle of the larger map. Its coastal routes measure about 43 km along their centerlines. The highlands, tidal flats and offshore keys stream in 128 m cells.

- **Go straight to a new town** on foot before meeting Brian or while free roaming. Open **P → GPS**, cycle with the left and right arrows, pick **Sunset Key** or **Skyline**, press **Enter**, then **F** on the atlas. The bus sets you down by the covered parking spaces. Select the Key Lento pin to return to the trailers. Active jobs, pursuits and later Act 1 checkpoints disable the bus.
- **Drive the coast** east through Bayside Vice to Coral Point. Follow the southern exit from the city toward Sunset Key for a chain of sea crossings. Head past Pinecrest Ridge to take the forest road to Skyline. Slow down on the steeper tracks or bring an off-roader.
- **Launch a boat** at one of the 19 light blue markers on the zoomed atlas. Use E beside a moored craft or swim up to it. Cross under the raised highway spans. A mini-sub can dive at the offshore wrecks.
- **Race for $1,800** from **P → Contracts**. Coastal Express, Keys Marathon, Marsh Run and Ridge Ascent use road vehicles. Sky Islands starts at the airport and requires flight above 4 m. The approach timer gives you 15 minutes to reach the first marker. The race timer begins when you cross it.

## City routes and scenery

- Press **M** then **Space** for the Key Lento map. The orange lines show two bus circuits. Select a gold stop and press **F** or D-pad up while on foot to travel. The same stops appear at high atlas zoom. Pursuits and active jobs restrict travel.
- Buses dwell at six stops. The traffic lights share a 38-second cycle with a pedestrian crossing interval. The monorail slows at all four stations and opens its doors while stopped. Its front and rear bogies pivot independently on curves.
- Look for the two stepped promenades on the south beach, service courts behind the shops and the raised hairpins north of Pinecrest. The hospital entrance restores health while on foot with no wanted stars. The new paramedic and brush trucks support the existing rescue jobs.
- Breakable bins, bags, wooden fences, barriers and beach furniture leave the collision grid on impact. Debris, pedestrians and unclaimed traffic reuse scene nodes. Regional trees and shrubs share a nearest-filtered atlas and one foliage batch per cell. Opaque leaves conceal actors at every camera distance.

## The Weight of No Chains

1. **Brian's Ledger & Zero-Friction Highway** — Follow Dale's ice cream van to the north pier. Choose **1** for a $400 collection and two stars, or **2** to push the junk sedan off the pier and gain access to Mari's garage.
2. **Off the Spline** — Use the marked alleys to lose the patrols. At impound, get out, select **9** for a Diner Bagel and click the red lens. Walk to the key and press **E**. Deacon is on the houseboat at the north pier.
3. **Sunset Seaplane & Gate Smash** — Board the seaplane from the pier, accelerate and climb above the patrol boats. Drop when the predicted landing ring turns green. Supply all three different beach X marks. Land, take the tow truck or a garbage truck and hit both beach fences and both median gates at over 33 km/h.
4. **The Twilight Reckoning** — Board Jason's pickup at the west junction. Stay close to Vic through the north turn. Reach him at the bridge, then choose **A** or **B**. The Anchor route continues through the handoff, the beach barrel, a quiet coastal drive and breakfast at Dot's. Both endings unlock permanent free roam.

## District guide

| District | Getting there and what to try |
| --- | --- |
| Key Lento | Visit the north marina for watercraft. Walk into open water to swim with WASD. Press E next to a boat, steer with WASD and press E to disembark. Use F in the mini-sub to dive or surface. Follow the dollar symbols to 16 wrecks around the archipelago. |
| Bayside Vice | Take the eastern causeway. Use E on foot at a monorail station or the lifts by Central Bank and Sky Lounge. Drive the east-west tunnel or take the raised north-south road. Look for exotics along the southern avenue. |
| Gator Glades | Follow the highway west. Find the airboat in the southern channel, the dirt strip to the north and bikes near the main road. |
| Port Leonida | Drive north on North Bridge. The airport has planes and helicopters. Find the service vehicles and trailers south of the central road, west of the main junction. |
| Pinecrest Ridge | Continue north through the port. Drive east across the rally ramps and take the bridge to Prison Island. |

## After Act 1

Use **P → Campaign → Resume Story** after either ending. Follow the gold marker and press E. Speed and jump objectives register as you pass through. The 12 regional chapters follow three routes.

- **Act 2** follows Brian’s receipts into Bayside Vice. Take the lift on foot, cross Ocean Drive at speed, then plan **Bank Holiday** at the trailer park safehouse.
- **Act 3** follows river caches through Gator Glades. Board the airboat, use E at each checkpoint, then fly from the dirt strip to the airport and land. Recover the manifest and plan **The Bonded Vault**.
- **Act 4** starts on Pinecrest’s rally route. Approach the ramp from the west at speed. Visit Prison Island, return over North Bridge and take the Sky Lounge lift to the rooftop broadcast before returning to Dot’s.

The safehouse costs $400. On the board, left/right changes the approach, up/down selects a partner and Enter confirms. The loud route requires the armored van at the depot and vault. The quiet route supplies a valet jacket at the depot. Get out and crouch at the vault. Bring a vehicle for the escape. Deacon takes 20% and Mari takes 35% with lower heat. Gross payouts are $10,000 and $20,000.

## Free roam and saving

- Jason has driving and combat bonuses. Mari gets faster gadget recovery and $75 upgrades instead of $100. Use the phone to locate a property, see skills, browse 23 contracts, or choose a radio station. Talk 88 uses synthesized sounds and captions.
- The fleet has 96 entries including trailers. F toggles towing or trailer attachment, hydraulics, emergency vehicle utilities, or the mini-sub dive. Hold Shift with nitro installed. E in flight deploys the parachute. Modified vehicles are stored by model. Buy the safehouse for phone delivery on foot.
- Buy the auto shop, taxi depot, airboat dock or club at the counter. An operating business pays $150 every 90 seconds. If Chirp reports trouble, lose your wanted level and return to that counter.
- The profile at **user://saves/leonida.json** saves every 15 seconds of play and at checkpoints. An existing Act 1 checkpoint migrates on the next save. Act 1 resumes at the story checkpoint. Later chapters preserve your position and current ride. Ambient traffic resets. The original two jobs remain available with **godot --path . -- --classic** from source.

## Checks and performance

In the Windows build, pause with **Esc** and press **F7** for a performance test in a separate session. Allow about 65 seconds. Results appear in the game and in **user://display-benchmark.json**. For source checks, run these commands from the repository root.

```sh
godot --headless --path . --editor --import
godot --headless --path . --quit
godot --headless --path . -s tests/run.gd
godot --headless --path . -s tests/benchmark.gd
godot --path . -s tests/render.gd
godot --path . -s tests/display_benchmark.gd
```

- The gameplay suite covers the viewport, camera, damage, palettes, road curves, AI, escalating heat, the wheel, the two legacy jobs and both branches of the campaign. The mission checks stage positions and velocities for repeatable contacts and drops.
- The headless benchmark samples CPU simulation time over 600 ticks per scenario after warmup. It excludes rendering. Dummy display runs still build the image sheets but skip attaching GPU sprite textures and playing audio.
- The rendering pass needs a display. It checks 40 views, including the selected bagel, a grayscale freeze and both endings, rejects frames with 500 or more draw calls, and writes disposable PNGs under `.godot/captures/`. CI uses software OpenGL for shader and scene checks.
- The fullscreen benchmark measures four 15-second intervals on the actual display. Leave the window focused. It prints adapter, resolution, VSync mode, FPS, p95/p99 frame times, frames over 20 ms and peak draw calls to `.godot/display-benchmark.json`.
- The hardware target is a 12th-generation i5, Iris Xe and 16 GB RAM at 60 FPS with VSync. Check the adapter name and frame intervals on that machine. Software rendering and CPU timings cannot establish frame pacing or absence of tearing.

## Imported art and sound

`assets_manifest.txt` inventories the full production workspace, including optional licensed files. The public source keeps the Miami license and readme. For licensed local builds, put the original Miami `glb/` directory and `miami_palette.png` in `assets/models/miami/PSX_Miami_Taster_20/` before import. Its license prohibits publishing raw models and textures. Without it only the optional beach dressing is omitted. Do not commit the source pack. FBX alternatives, the spare character exports and non-vehicle Foley remain outside Godot import.

`data/asset_catalog.json` records source, scale and yaw. `art/catalog.gd` centres the true vertex bounds at ground level, applies nearest sampling and batches surfaces by texture. The forward axis is −Z, with a final half-turn for the +Z car simulation. Measured stock car widths range from 2.03 to 2.31 m. A shop doorway measures 1.85 × 2.55 m. The thrift and pawn shells measure 15.05 × 5.25 × 12.515 m including trim. Low Tide is 25.35 m wide. The brick modules use existing masonry textures because their original image files were missing.

`world/landmarks.gd` registers the same wall sections in the driving grid and Godot physics. `art/civilian.gd` animates Jason, Mari, the story cast, pedestrians and officers on the same modular rigs. The leads retain their own outfits and hair. Open vehicles attach the driver to the suspension transform, with hand placement derived from the grips or wheel. Mission state remains independent of the animation rig. `art/vehicle_audio.gd` uses two synthesized idle variants with cylinder-specific pitch and shift profiles, separate heavy and motorbike clips, and separate player and roadside voices. The aircraft and watercraft retain their original audio.

PSX Character Creator Free by heyheythere - https://heyheythere.itch.io/psx-character-creator - CC BY 4.0

[License](https://creativecommons.org/licenses/by/4.0/). Changes include relocated resource references, modular styling, lighting, and animation control. The complete notice is in `assets/characters/psx_creator/ATTRIBUTION.txt`. The original Shuriken Studio and vehicle SFX license files accompany their packs.

## Implementation

The main cast and pedestrians use the same animated skeletons. Compatible atlas pieces share a single skinned mesh per outfit and each actor controls its own animation. Jason and Mari walk to nearby clear spots and pause when off duty. Car exits check pavement, other vehicles and the upper road railing before selecting a door.

Traffic can pass a parked vehicle on a clear straight and signal before merging back. Drivers check for approaching cars, reserved bus stops and room on the road. Pedestrians retrace their steps after a scare, including people sitting or chatting near the beach. Distant walkers update in staggered groups, while crossings and reactions retain the full physics rate.

The classic fleet uses contoured panels and separate damage pieces. The garage rotates seats, lamp mounts and the chassis together. The two accessible Vice terraces share their height and ledge coordinates with the walking controller. Other towers vary their entrance, crown and window rhythm by address.

Regional walkers follow pavement circuits checked against the road network, walls and parking bays. Individual routines control their pace and stops. Key Lento uses its sidewalk graph and timed crossings. Structural variations in `world/frontage.gd` are seeded by the address, so the same shop or house keeps its layout when its cell reloads. Tree crowns are checked against building footprints before registering trunk collisions.

The road surface queries in `world/terrain.gd` interpolate the same deck triangles used for the mesh. Bayside's upper road is selected at the ramps and stored separately from steering direction. The regression tests in `tests/streetlife.gd` run as part of the headless suite.

The orthographic camera snaps its right and up coordinates to the active pixel grid, with 15 pixels per metre on foot and a steady 10 pixels per metre while driving with speed-dependent look-ahead. The outline pass works at native resolution with four adjacent depth samples and a depth-derived normal change. Materials use three lighting bands. Fixed camera-facing foliage is batched by species and block, with cutout shadows. Static architecture uses chunked meshes with vertex colors. Cars share cached meshes by model, paint and missing panels. Sleeping cars skip integration, and a sweep along the highway limits collision pairs. Street lighting uses seven pooled lights, an emergency beacon and six headlight beams. Signal lenses and vehicle lights use instanced meshes.

Run `godot --headless --path . -s tests/atlas.gd` to redraw the travel chart in `.godot/islands/LEONIDA-Atlas.png` from the game data.

The mission script and color palettes are JSON. GDScript generates the original geometry, sprite sheets, portraits, lettering and synthesized sound. The asset catalog and engine audio bank extend these systems.

### Highlands road and opponent survey

Run `godot --headless --path . -s tests/highlands.gd` for the longer check. It loads the ten motor parks, samples the roads, checks pit access and times five AI cars at 60 Hz across 300 difficulties and 33 routes (49,500 finishes). The player stays on the grid to test overtaking a stopped car.
