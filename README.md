# OrbitClock

Build with `./script/build_and_run.sh` on a Mac with Xcode and macOS 14 or newer. The script opens `dist/OrbitClock.app`. The local build is ad hoc signed, not notarized. All simulation data is bundled and no network access is needed.

Click Play or press Space to run Departure, Cruise and Insertion in sequence. The phase picker jumps to the beginning of any leg. Drag the plot or the timeline to scrub. Drag the orbital scene to turn it and pinch to zoom. The Solar system, Transfer and Inner planets settings change the camera scale. Gravity wells toggles a separate potential field without moving the orbits. Tiny physical bodies have enlarged markers and some crowded labels are hidden at low zoom. Choose a row under Planet clocks to highlight a planet. The camera reset button restores the viewing angle.

Positive clock differences mean the spacecraft accumulated more time than the Earth clock. Click a chart legend to isolate gravity or motion. Cruise comparison rows switch trips at the same fractional progress. Model explains the physical assumptions and exclusions.

## Build and verify

Run ./script/build_and_run.sh --build to build without launching. The app reads Missions.json in its resources. With Node installed, regenerate the data using node script/trajectories.cjs before rebuilding. The generator checks all eight flights, including endpoint positions, powered arrival velocities, maximum engine acceleration, independent vector sums, finite clock rates and Earth’s zero reference. Run node script/trajectories.cjs --refine to repeat the solve with half steps and compare against the existing data. The refinement run leaves the file unchanged. The checks measure numerical consistency within this model.

## Dynamics

The cruise epoch is 14 November 2026 at 12:00 UTC. The same ephemeris extends backward to the parking orbit. Each route has its own earlier start time. The Sun, eight planets, Pluto, seven minor bodies, Earth’s Moon, both Martian moons, Jupiter’s four Galilean moons and Charon move under mutual Newtonian gravity. The spacecraft is a test particle. A fourth-order Runge–Kutta solver advances the bodies at 25-second intervals and caches states every 900 seconds. The integrator uses barycentric coordinates except for Phobos, Deimos and Charon, which use parent-relative coordinates to preserve precision. Cubic Hermite interpolation supplies positions and velocities during the spacecraft steps. Those steps are at most an hour in deep space and at most three minutes near the endpoints.

The planet states start from JPL approximate elements. The Earth, Mars, Jupiter and Pluto systems are split into individual bodies about their respective centers of mass. The Moon uses approximate mean ecliptic angles. The Jovian satellites use mean angles from Meeus chapter 44 and approximate equator orientation. Phobos and Deimos use JPL mean elements in their local Laplace planes and mean longitude rates propagated to the start date. The starting semimajor axes match the sidereal periods under spherical Mars gravity. The minor bodies start from elements at JD 2461200.5 propagated to departure with Keplerian motion. Their radii and gravitational parameters are rounded estimates. Phaethon uses an assumed GM of 0.000007 km³/s². Values for Pallas and Hygiea are approximate. Initial conditions, spherical gravity and omitted oblateness limit orbital accuracy, especially moon phases during long cruises. The model does not use a live ephemeris.

## Pluto and Charon

Solar system includes the complete orbit of the Pluto–Charon barycenter. Select Pluto in Clocks to highlight it. Open Pluto–Charon to see Charon’s Pluto-relative orbit, both bodies and their barycenter. Residual removes Pluto’s well and keeps Charon and the external tides. The ecliptic slice can pass far below or above Charon, which softens the displayed well. The 3D dynamics always use the full separation.

Pluto starts from the Standish and Williams 1800–2050 elements and rates for the binary barycenter. The JPL PLU060 Charon period and mean longitude set a circular relative orbit in Pluto’s equatorial plane. The two separate masses move about their shared center. Surface clocks and spacecraft acceleration use their individual positions, velocities and gravitational parameters. The four smaller moons are omitted.

## Earth departure

Each mission begins with a quarter turn in a nominal 400 km circular parking orbit. Follow departure tracks the climb in the Earth–Moon view. The marked ignition point and the Flight profile button identify the start of the escape maneuver. The speed chart uses Earth-relative speed. Local escape speed uses the instantaneous two-body Earth value.

- Coast uses a two-body Lambert solution to initialize cruise velocity. The solver varies the point on the 100,000 km sphere along with the outbound velocity, using angular momentum to target a perigee near the parking orbit. It corrects the arrival under all 25 gravity sources and integrates backward to the radial velocity reversal. The difference from circular velocity there is the idealized instantaneous prograde burn. The ship then coasts under gravity.
- Fusion points thrust along Earth-relative velocity, recalculated at every RK4 stage at the chosen acceleration. The solver adjusts ignition time and orbital phase to point the exit velocity approximately toward the transfer target. The departure Δv is the integral of thrust acceleration. Gravity changes the speed as well. The cruise solver uses the actual exit position and velocity, with no velocity reset. Thrust direction and magnitude can change at the boundary.

Departure uses integration steps of at most four seconds. Both drives use a trajectory-specific orbit plane and phase. Surface launch, atmosphere, fuel, heat rejection and power constraints are omitted. The 100,000 km boundary is a camera and guidance transition. Earth remains a gravity source throughout.

## Cruise

Gravity can deflect the spacecraft and exchange energy during encounters. The direct routes have no planned gravity-assist flybys. Fusion cruise uses two constant engine acceleration vectors, one before and one after the midpoint flip. The solver adjusts both and the duration to match the moving destination’s velocity and the engine limit. The cruise starts 100,000 km from Earth’s center and ends 50,000 km from Mars or 2,000,000 km from Jupiter.

## Orbital insertion

Play through cruise or choose Insertion to start the arrival leg. Follow approach zooms the planet-centered view as the ship closes in. Switch it off to keep the wider view of the moons. Flight profile shows planet-relative speed, altitude and both velocity changes. Click either maneuver to seek to it. Clocks keeps the cumulative totals from the cruise and also shows the net change since insertion began.

At the cruise boundary, the first impulse retains inward velocity and sets a transverse velocity using a two-body estimate for a close pass. The nominal radii are 4,500 km from Mars’s center and 200,000 km from Jupiter’s. They are illustrative targets. The full 25-body field determines the actual minimum radius. The integrator locates the radial velocity reversal by bisection, then sets the tangential speed to √(GM/r) and continues for one nominal orbital period. The step limit is 12 seconds near Mars and 60 seconds near Jupiter. The generator checks for negative planet-relative two-body energy after circularization, radial drift and orbit closure.

The two instantaneous insertion maneuvers are independent of the chosen cruise engine. Their Δv values include changes of direction. They do not establish that a particular spacecraft has enough thrust or propellant. Positions and accumulated clock offsets are continuous across the burns. Each burn frame shows the velocity immediately after the impulse.

## Clocks and flight profiles

Both clocks start together at the first parking-orbit frame. The solver integrates gravity by source and motion along the departure trajectory, shifts the zero of each integral to that frame, then seeds cruise and insertion with the previous leg’s values. Maneuvers of zero duration change velocity while leaving elapsed proper time continuous. Clocks shows the live cumulative offset and the predicted increments over each full phase. Departure uses microseconds for the live display and chart. The phase table always uses milliseconds.

Frame times and leg end times in Missions.json are days relative to cruise entry, so parking and escape are at negative times. The mission day readout subtracts the first parking timestamp. The cruise comparison shows cruise duration and cumulative clock offsets through cruise end.

Each body contributes GM × (1/rEarth − 1/rShip) / c² to the ship’s clock rate relative to Earth. The reference clock uses Earth’s mean radius for its own potential and Earth’s center for the external potentials. The motion term is the difference between the special-relativistic clock factors computed with barycentric velocities. Both terms are integrated with the trajectory. Weak-field gravity, negligible spin and a common coordinate time are assumed. Higher-order gravitational terms, light time and time-scale conversions are omitted.

Gravity lists each body's instantaneous pull and cumulative contribution to the gravitational clock difference. Net pull is a vector sum. Flight profile shows only the selected drive. Along velocity gives the signed change in speed. Net magnitude includes turning. Both include gravity and engine acceleration, with the braking value at the flip. Cruise speeds are barycentric. The drive rows select a trip while preserving fractional progress.

## Orbits and navigation

The scene plots instantaneous osculating ellipses from each body's current position and velocity. Earth–Moon, Mars moons, Jupiter moons and Pluto–Charon show the ship’s track relative to the moving planet. The grid samples the potential on the ecliptic or on a parallel plane through Earth, Mars, Jupiter or Pluto. Adaptive samples concentrate near each body's projected center, with finer rings and spokes around resolved wells. The physical height above the slice enters the distance calculation. The dotted guides connect the orbital plane to the sampled field. Depth uses an inverse hyperbolic sine scale, approximately logarithmic at large amplitudes. The grid and guides leave orbital geometry unchanged.

## Gravity well controls

- Full shows the central well and a configurable multiplier on secondary potentials. Drag the continuous logarithmic slider or click a tick at 1×, 10×, 100× or 1,000×. Choose 1× for physical relative strengths. Defaults are 1× in heliocentric scenes and Pluto–Charon, 10× for the Moon, 1,000× for the Martian moons and 500× for the Galilean moons. Each setting is independent. Multiplication occurs before nonlinear depth mapping.
- Residual excludes the Sun in Solar system, Transfer, Inner planets and Belt. It excludes Earth in Earth–Moon, Mars in Mars moons, Jupiter in Jupiter moons and Pluto in Pluto–Charon. All other sources use 1× strength. A separate scale reveals the remaining signal. The primary body, its orbit and the real spacecraft trajectory remain in view.
- Local scenes remove the constant and linear terms of distant bodies’ potential at the parent. This preserves the tidal variation without a uniform background slope or a zero clipping plane. Signed values are allowed. The planet and moon potentials are displayed with a uniform-density interior, meeting the exterior GM/r smoothly at the radius.
- All controls are display only. The underlying trajectories, clock rates and Gravity inspector always include all 25 sources at physical strength.

Run the rendering and playback checks from the repo root after building.

~~~sh
swiftc -O -parse-as-library -module-cache-path "$PWD/.build/cache" Sources/OrbitClock/Models/*.swift script/CheckGravity.swift -o .build/CheckGravity
.build/CheckGravity
swiftc -O -parse-as-library -module-cache-path "$PWD/.build/cache" Sources/OrbitClock/Models/*.swift script/CheckPlayback.swift -o .build/CheckPlayback
.build/CheckPlayback
~~~

## Adaptive playback

Departure and insertion use 385 and 457 frames respectively, slowing the playback near each planet. During cruise, Slow near planets starts enabled. At 24 frames per second, the playback bar allocates eight extra seconds each to departure and arrival, bringing cruise to about 36 seconds. The original midcourse pace is unchanged. Switch this option off for a uniform 20-second cruise. The playback bar expands the encounters in adaptive mode. Percentages and chart axes follow elapsed time in the selected leg. Clocks follow the full mission. The rate beside the switch is simulated time per second at the target frame rate.

The solver measures the time needed to move from the departure point out to 460,000 km from Earth and the time from 65,000 km at Mars or 2,250,000 km at Jupiter to the arrival point. A smooth taper based on each of those intervals allocates the extra viewing time. The generator samples 865 frames by advancing copies of integration states through fractional steps. The original solution stays unchanged. Playback slows at the two mission endpoints. Fast moons can still skip revolutions in the middle of long coasts.

Hazards displays seven selected objects and a 2.1–3.3 AU main belt guide. The guide itself has no mass. The Navigation inspector ranks seven minor bodies and seven moons by minimum modeled separation during the selected leg. Distances are minimized over linear relative segments between integration steps. Select a row to highlight the orbit or open the local moon view. Jump goes to the nearest displayed frame. M km means million kilometers. These illustrative estimates omit small debris, radiation and orbital uncertainty and cannot establish mission safety.

## References

- Standish and Williams, Orbital Ephemerides of the Sun, Moon, and Planets, table of Keplerian elements for 1800–2050. https://www.voyagepourproxima.fr/JPL-DE_LE405-Orbital%20Ephemerides%20of%20the%20Sun%2C%20Moon%2C%20and%20Planets.pdf#page=28
- https://nssdc.gsfc.nasa.gov/planetary/factsheet/plutofact.html
- https://ntrs.nasa.gov/api/citations/20000057402/downloads/20000057402.pdf
- https://science.nasa.gov/mars/moons/
- https://www.jpl.nasa.gov/news/press_kits/mro-arrival.pdf
- https://ssd.jpl.nasa.gov/planets/approx_pos.html
- https://ssd.jpl.nasa.gov/astro_par.html
- https://ssd.jpl.nasa.gov/planets/phys_par.html
- https://ssd.jpl.nasa.gov/sats/phys_par/
- https://ssd.jpl.nasa.gov/sats/elem/
- https://pymeeus.readthedocs.io/en/latest/_modules/pymeeus/JupiterMoons.html
- https://ilrs.gsfc.nasa.gov/docs/2014/196C.pdf
- https://descanso.jpl.nasa.gov/monograph/series2/Descanso2_S11.pdf
- https://courses.seas.harvard.edu/climate/eli/Courses/EPS131/Sources/more/Tides/equilibrium-tides.pdf
- https://farside.ph.utexas.edu/teaching/celestial/Celestial/node18.html

Element sources for the seven objects

- https://ssd-api.jpl.nasa.gov/sbdb.api?sstr=1&full-prec=true
- https://ssd-api.jpl.nasa.gov/sbdb.api?sstr=2&full-prec=true
- https://ssd-api.jpl.nasa.gov/sbdb.api?sstr=4&full-prec=true
- https://ssd-api.jpl.nasa.gov/sbdb.api?sstr=10&full-prec=true
- https://ssd-api.jpl.nasa.gov/sbdb.api?sstr=3200&full-prec=true
- https://astro.vanbuitenen.nl/minorplanet/Eros
- https://astro.vanbuitenen.nl/minorplanet/Ryugu

## License

OrbitClock is available under the [MIT License](LICENSE).
