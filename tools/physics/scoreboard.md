# Physics scoreboard

106 scenarios on Studio 0.747.0.7471481 and ree (legacy free flight, binary SHA-256 `f84d408842ea`). 0 exact, 0 within spread, 59 diverged, 47 errors.

Errors are relative to Roblox take 1. Spread is the largest distance between Roblox takes. A dash means no measurement. The time ratio divides ree milliseconds per simulated second by Roblox’s. A diverged scene can do different work on the two engines.

| Scenario | Status | Takes | First divergent frame | Max / final position error (studs) | Max rotation error (°) | Max velocity error (studs/s / rad/s) | Roblox position spread (studs) | Events matched / missing / extra | ree / Roblox time |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| measure-constraints/alignment | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/alignment-gains | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/animation-joint | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/applied-forces | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/axis-and-defaults | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/control-edge-cases | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/driven-joints | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/joint-axes | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/joint-membership | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/legacy-movers | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/pair-collision | error (the probe did not finish (status error: Active is not a valid member of NoCollisionConstraint "Workspace.Folder.Part.NoC) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/rocket-propulsion | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/servo-and-stops | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/slack-winch | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/springs-and-lengths | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-constraints/velocity-movers | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/awake-count | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/drop-shapes | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/incline | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/moving-base | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/overlap | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/rebound-cutoff | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/rebound-grid | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/rebound-height | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/rebound-threshold | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/recovery-clock | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/rolling-spin | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/sleep-speeds | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/sleep-writes | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/slide-grid | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/step-birth | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/step-flight | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/step-reversal | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/step-stall | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/thin-wall | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-contact/tower-mass | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/body-height-scale | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/floor-footprint | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/floor-pad-scan | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/jump-arc | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/jump-gravity | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/rig-comparison | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/slopes-steps | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/standing-dimensions | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/standing-height | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/walking | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| measure-humanoid/walking-cost | error (missing truth) | — | — | — / — | — | — / — | — | — | — |
| chaos/hundred-link-chain | diverged | 2 | 240 | 194.4 / 122.6 | 179.4 | 434.3 / 47.62 | 127.8 | 0 / 0 / 0 | 0.0004102 |
| vehicles/linked-carts | diverged | 2 | 22 | 192.2 / 192.2 | 179.9 | 259.9 / 21.36 | 75.38 | 0 / 8 / 0 | — |
| vehicles/banked-sled | diverged | 2 | 63 | 157.9 / 157.9 | 179.5 | 218.5 / 17.21 | 23.68 | 0 / 23 / 0 | — |
| vehicles/four-wheel-jump | diverged | 2 | 95 | 153.2 / 153.2 | 179.7 | 209.5 / 7.231 | 100.2 | 0 / 17 / 0 | — |
| games/ten-pin-lane | diverged | 2 | 1 | 132.6 / 132.6 | 179.8 | 170.4 / 68.68 | 23.43 | 0 / 48 / 0 | — |
| vehicles/rolling-drum-cart | diverged | 2 | 65 | 95.23 / 95.23 | 180 | 120.1 / 13.07 | 230 | 0 / 16 / 0 | — |
| vehicles/towed-trailer | diverged | 2 | 15 | 76.89 / 76.89 | 63.43 | 31.14 / 4.678 | 3.299 | 0 / 1 / 0 | — |
| vehicles/glider-approach | diverged | 2 | 77 | 73.59 / 73.59 | 6.341 | 25.34 / 6.454 | 1.594 | 0 / 5 / 0 | — |
| seed/ramp | diverged | 2 | 1 | 71.22 / 71.22 | 58.15 | 75.22 / 13.61 | 0.5735 | 0 / 0 / 0 | — |
| vehicles/sprung-buggy | diverged | 2 | 93 | 65.5 / 65.5 | 8.944 | 36.05 / 2.747 | 0.5249 | 0 / 14 / 0 | — |
| machines/pendulum-bricks | diverged | 2 | 26 | 58.25 / 58.25 | 179.9 | 81.11 / 87.71 | 10.82 | 0 / 9 / 0 | — |
| games/tilt-board | diverged | 2 | 1 | 57.92 / 57.92 | 178.9 | 82.98 / 45.85 | 176.8 | 0 / 14 / 0 | — |
| machines/drawbridge-crossing | diverged | 2 | 85 | 52.82 / 52.82 | 177.8 | 75.22 / 3.974 | 17.05 | 0 / 9 / 0 | — |
| chaos/brick-panel | diverged | 2 | 30 | 44.47 / 44.47 | 177.4 | 63.25 / 40.47 | 17.31 | 0 / 176 / 0 | 0.0001929 |
| games/block-extraction | diverged | 2 | 31 | 43.77 / 43.77 | 126.8 | 81.24 / 21.58 | 1.379 | 0 / 29 / 0 | — |
| games/obstacle-lane | diverged | 2 | 1 | 41.71 / 41.71 | 179.3 | 42.41 / 21.64 | 5.402 | 1 / 12 / 0 | — |
| machines/counterweight-scoop | diverged | 2 | 15 | 37.26 / 37.26 | 179.5 | 86.17 / 22.94 | 7.202 | 0 / 9 / 0 | — |
| characters/loose-limbs-stairs | diverged | 2 | 180 | 36.98 / 36.98 | 180 | 62.11 / 87.41 | 26.36 | 3 / 0 / 0 | — |
| vehicles/ice-raft | diverged | 2 | 85 | 36.8 / 36.8 | 0.01321 | 5.445 / 0.005645 | 0.2776 | 0 / 4 / 0 | — |
| games/marble-switchback | diverged | 2 | 4 | 36.64 / 36.64 | 178.7 | 68.94 / 51.99 | 7.697 | 0 / 18 / 0 | — |
| games/mini-golf-bank | diverged | 2 | 41 | 35.28 / 20.53 | 177.6 | 71.83 / 52.54 | 7.014 | 0 / 3 / 0 | — |
| games/platform-course | diverged | 2 | 1 | 31.19 / 31.19 | 179.9 | 16.59 / 12.21 | 4.323 | 1 / 3 / 0 | — |
| characters/belt-boarding | diverged | 2 | 1 | 29.1 / 29.1 | 90 | 19.42 / 11.86 | 0.4854 | 1 / 0 / 0 | — |
| characters/slope-summit | diverged | 2 | 1 | 28.3 / 28.3 | 90 | 16.25 / 12.21 | 2.067 | 1 / 3 / 0 | — |
| games/pool-break | diverged | 2 | 1 | 28.24 / 28.24 | 179.8 | 58.32 / 42.92 | 6.465 | 0 / 18 / 0 | — |
| games/shuffleboard | diverged | 2 | 48 | 27.64 / 27.64 | 67.76 | 35.8 / 9.552 | 0.8541 | 0 / 1 / 0 | — |
| machines/belt-to-bin | diverged | 2 | 53 | 25.63 / 23.14 | 180 | 66.28 / 25.24 | 3.644 | 0 / 57 / 0 | — |
| chaos/mixed-stack | diverged | 2 | 3 | 25.62 / 25.62 | 179.9 | 88.25 / 62.82 | 22.89 | 0 / 29 / 0 | 0.000497 |
| characters/staircase | diverged | 2 | 1 | 23.23 / 23.23 | 90 | 17.05 / 12.21 | 2.4 | 1 / 1 / 0 | — |
| characters/socket-ragdoll | diverged | 2 | 210 | 21.96 / 21.95 | 176.7 | 40.04 / 35.73 | 8.053 | 2 / 0 / 0 | — |
| characters/ledge-to-floor | diverged | 2 | 1 | 21.86 / 21.86 | 90 | 64.16 / 12.21 | 3.067 | 1 / 3 / 0 | — |
| characters/r15-corner-walk | diverged | 2 | 1 | 21.82 / 21.82 | 177.2 | 16.04 / 12.5 | 0.5273 | 1 / 2 / 0 | — |
| characters/r6-corner-walk | diverged | 2 | 1 | 21.74 / 21.74 | 177.1 | 16 / 12.5 | 0.4062 | 1 / 2 / 0 | — |
| chaos/funnel-pour | diverged | 2 | 24 | 20.15 / 20.08 | 179.8 | 67.03 / 46.75 | 5.731 | 0 / 836 / 0 | 0.0004149 |
| games/balancing-tray | diverged | 2 | 33 | 19.2 / 19.2 | 179 | 50.9 / 41.04 | 4.434 | 0 / 12 / 0 | — |
| machines/reciprocating-pusher | diverged | 2 | 40 | 17.7 / 17.7 | 35.77 | 51.02 / 10.71 | 1.745 | 0 / 17 / 0 | — |
| chaos/welded-clusters | diverged | 2 | 19 | 16.27 / 16.27 | 159.9 | 62.13 / 33.8 | 3.173 | 0 / 19 / 0 | 0.001616 |
| seed/ball-drop | diverged | 2 | 1 | 15.63 / 15.02 | 0 | 76.03 / 0 | 0.8379 | 0 / 11 / 0 | 0.0007776 |
| vehicles/guideway-shuttle | diverged | 2 | 1 | 15 / 0.5747 | 0.05042 | 21.08 / 0.005801 | 0.2833 | 0 / 4 / 0 | — |
| characters/ferry-passenger | diverged | 2 | 1 | 15 / 15 | 6.967e-8 | 8.004 / 1.546e-7 | 0.3667 | 1 / 0 / 0 | — |
| machines/bridge-load-release | diverged | 2 | 40 | 14.04 / 14.04 | 104.8 | 64.86 / 27.55 | 4.076 | 0 / 29 / 0 | — |
| games/knockback-ring | diverged | 2 | 20 | 13.35 / 13.35 | 36.39 | 35.97 / 16.73 | 1.63 | 0 / 8 / 0 | — |
| machines/marble-release-line | diverged | 2 | 79 | 12.79 / 7.418 | 179.8 | 71.12 / 23.36 | 4.588 | 0 / 9 / 0 | — |
| chaos/settling-shelves | diverged | 2 | 2 | 12.65 / 12.63 | 118.5 | 65.4 / 15.09 | 6.819 | 0 / 41 / 0 | 0.001831 |
| games/drop-through-gates | diverged | 2 | 1 | 12.6 / 12.36 | 0 | 49.05 / 0 | 0.353 | 0 / 11 / 0 | — |
| characters/box-jump | diverged | 2 | 1 | 11.36 / 11.34 | 89.83 | 53.02 / 12.21 | 0.9158 | 1 / 7 / 0 | — |
| games/servo-flipper | diverged | 2 | 2 | 7.951 / 7.951 | 177.7 | 71.09 / 57.38 | 0.5736 | 0 / 17 / 0 | — |
| machines/rotor-pendulum | diverged | 2 | 33 | 7.618 / 4.095 | 179.7 | 57.6 / 18.68 | 1.067 | 0 / 23 / 0 | — |
| games/pendulum-cradle | diverged | 2 | 21 | 6.247 / 4.788 | 12 | 28.15 / 0.6762 | 1.189 | 0 / 6 / 0 | — |
| seed/hinged-door | diverged | 2 | 1 | 6.003 / 5.981 | 179.8 | 16.96 / 2.977 | 0.1481 | 0 / 0 / 0 | — |
| machines/winch-basket | diverged | 2 | 2 | 4.862 / 4.853 | 1.124 | 6.007 / 0.1096 | 0.2001 | 0 / 1 / 0 | — |
| characters/tipping-seat | diverged | 2 | 1 | 3.298 / 3.298 | 65 | 3.445 / 3 | 0.075 | 1 / 2 / 0 | — |
| games/domino-fork | diverged | 2 | 1 | 3.219 / 3.217 | 92.48 | 39.79 / 14.91 | 1.614 | 0 / 15 / 0 | — |
| machines/pressure-platform | diverged | 2 | 1 | 3.024 / 0.3551 | 0.000004648 | 29.86 / 0.000004447 | 0.4079 | 0 / 1 / 0 | — |
| games/domino-lane | diverged | 2 | 1 | 2.928 / 2.928 | 97.48 | 32.06 / 15.1 | 0.7621 | 0 / 16 / 0 | — |
| games/domino-spiral | diverged | 2 | 1 | 2.812 / 2.812 | 92.26 | 32.8 / 16.53 | 1.105 | 0 / 10 / 0 | — |
| seed/stack | diverged | 2 | 150 | 1.625 / 1.497 | 6.682 | 23.71 / 10.65 | 0 | 0 / 0 / 0 | — |
| characters/pressure-push | diverged | 2 | 1 | 0.8378 / 0.8376 | 5.106 | 24.05 / 3.876 | 0.003333 | 1 / 16 / 0 | — |
| seed/spinning-cube | diverged | 2 | 1 | 0.4995 / 0.4995 | 4.29 | 2.453 / 0.003753 | 0.4995 | 0 / 0 / 0 | — |
