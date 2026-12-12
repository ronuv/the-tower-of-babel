# The Tower of Babel

> *"Come, let us build ourselves a city, with a tower whose top is in the heavens,
> and let us make a name for ourselves."* (Genesis 11:4)

A top-down horde shooter, growing into a roguelike, made in **Godot 4.6** with hand-drawn pixel art.

After the Flood, the descendants of Noah gather in the plain of Shinar and start to build.
Not a temple, not a home, but a tower that reaches the heavens, so that *their* name will
last forever instead of God's. For such hubris there is only one answer: the heavens send
their minions to tear the tower down, and its builders with it.

You are one of Noah's sons. Hold your floor. Survive the waves. Climb.

---

## Contents

- [The game today](#the-game-today)
- [Controls](#controls)
- [How to run it](#how-to-run-it)
- [Project layout](#project-layout)
- [Roadmap](#roadmap)
- [Credits](#credits)

---

## The game today

The first floor of the tower is playable from start to finish.

- **Play as Shem**, eldest son of Noah, armed with a pouch of pebbles. Pebbles fly a short
  distance, then drop and break, so you have to get close enough to land a hit.
- **Five waves** of **shadows**, God's lowliest minions. Each wave brings more of them,
  arriving faster. A red target marks where the next one will appear.
- **The final wave** brings two **creeplings**, the floor's bosses, along with ten shadows.
  A creepling grows angrier and faster as it takes damage.
- **Three hearts.** A hit empties one, and you get a short moment of grace before the next
  one can. Lose all three and the tower claims you.
- **Score and combos.** Kills chain into a combo multiplier if you keep them coming within
  two seconds. Hitting and felling a creepling pays extra, and so does clearing a wave.
- **A death certificate** when you fall and **a victory screen** when you stand on the last
  wave, each with your score, time survived, kills, bosses defeated and highest combo.
- **Your high score is saved** between sessions.

## Controls

| Action | Key |
| --- | --- |
| Move | `W` `A` `S` `D` |
| Throw a pebble | Arrow keys (`↑` `↓` `←` `→`), hold two for a diagonal |
| Start a run | Click **Start** |

Movement uses physical key positions, so it lands in the same place on AZERTY and other layouts.
Controller support is not in yet.

## How to run it

1. Install **[Godot 4.6](https://godotengine.org/download)** (the standard build, not .NET).
2. Clone this repository:
   ```bash
   git clone https://github.com/ronuv/the-tower-of-babel.git
   ```
3. Open Godot, click **Import**, and pick the `project.godot` file in the cloned folder.
4. Press **F5** (or the ▶ Play button in the top right) to start the game.

The high score is stored in Godot's user data folder as `save.cfg`
(on Windows: `%APPDATA%\Godot\app_userdata\The Tower of Babel\`). Delete it to reset.

A downloadable build will come with the itch.io release.

## Project layout

| Path | What it is |
| --- | --- |
| `main.tscn` / `main.gd` | The arena and game controller: waves, spawning, score, combos, winning and losing, saving the high score |
| `player.tscn` / `player.gd` | Shem: movement, throwing, hearts, death |
| `shadow.tscn` / `shadow.gd` | The shadow, the basic enemy |
| `boss.tscn` / `boss.gd` | The creepling, the boss of the final wave |
| `spawn_marker.tscn` / `spawn_marker.gd` | The red target that warns where an enemy will appear |
| `bullet.tscn` / `bullet.gd` | The pebble: flight, range and breaking |
| `hud.tscn` / `hud.gd` | Hearts, score, wave banners, counters, death certificate and victory screen |
| `art/` | All sprites and tiles |
| `fonts/` | The Augusta typeface used for the UI |

## Roadmap

The aim is a finished, polished first floor released on **itch.io**, and then to keep climbing.

**Next: make it feel good**
- [ ] Animation: a proper walk cycle, idle, and facing up, down and sideways
- [ ] Game feel: hit flash, screen shake, knockback, enemy death effects
- [ ] Sound and music in the spirit of the ancient Near East, inspired by the *Hurrian Hymn*
      (the oldest written melody we know of)
- [ ] Explore a 2.5D look for the tower

**Then: make it play deeper**
- [ ] More kinds of minions, each with its own pattern of attack
- [ ] A reward between waves: choose an upgrade before the next one hits
- [ ] A main menu

**Finally: build the tower**
- [ ] All three sons playable, **Shem**, **Ham** and **Japheth**, each with their own strengths
- [ ] Multiple floors, each harder than the last, with the final judgement at the top
- [ ] Items and roguelike progression

## Credits

- **Design, code and pixel art:** [ronuv](https://github.com/ronuv). Every sprite in `art/` is hand-drawn.
- **Engine:** [Godot Engine](https://godotengine.org), MIT license.
- **Font:** Augusta (`fonts/augusta/`).
- **Inspiration:** *The Binding of Isaac*, and Genesis 11:1–9.

---

*And the tower was never finished. Let's see how far you get.*
