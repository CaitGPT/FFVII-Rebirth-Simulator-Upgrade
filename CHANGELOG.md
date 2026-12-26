# Changelog

## 1.0.9 (2026-12-26)

- **Mods that change the simulator's sky** (player report, with "VR Lighting Change"): on the added stages the screen
  stayed black for about 40 seconds, and then the simulator showed instead of the stage. We waited for the simulator's
  own sky, which such a mod replaces. Now we go on after a few seconds and hide the replacement too.
- **Damage meter:** Devil Rider and Odin no longer count twice. The rider and his mount share one HP bar, and the meter
  added up both, showing about half the damage as "Unattributed".
- **Killing blows:** the last hit on an enemy sometimes went missing from the damage meter. It now always counts.

## 1.0.8 (2026-12-24)

Fixes a player report on 1.0.7.

- **Shinra Manor's floor is solid:** the trapdoor in the basement looked like floor but had nothing to land on. Walking
  over it worked, but anyone who came down on it from the air, such as Cloud after an aerial attack, fell into the pit
  below. Enemies could end up down there too.
- **Safety net:** on the added stages, party members and enemies that fall far below the floor are put back on it.

## 1.0.7 (2026-12-24)

Fixes from two player reports on 1.0.6, both in Custom Training.

- **Odin fights with his spear again:** he moves and hits together with Sleipnir, and stays in the saddle after
  Zantetsuken. The Devil Rider's bandit is joined to its bike the same way.
- **No Zu left in the arena:** opening the settings menu right as the fight starts no longer leaves the opening Zu
  hanging in the air.

## 1.0.6

- **Japanese:** the mod's text follows the game's text language (Options > Language Text & Audio): the meters panel,
  Custom Training's name and description in the course list, the wave-cleared notice, the equipment key hint, the
  stage picker and the stage names (also in the settings menu). Where the game has its own word (the party's names,
  place names, Total, MP Cost, Combat Simulator, Hard, the round's BATTLE), we show the game's; the rest is our own
  Japanese. In other languages, the game's words show in that language and ours in English. `ui_language`
  in `settings.txt` now chooses the language for the whole mod (`auto`, `en`, `ja`).
- The meters panel fits Japanese into its columns (cut by width, never mid-character, or drawn slightly narrower).
  `meters_font = game` draws it with the game's own menu font instead of the engine's (to be tried in the game; the
  default stays `engine`).

English is unchanged.

## 1.0.5 (2026-12-07)

- **Any game build:** the stages helper finds the game's package loader by name and code shape at start-up, from the
  address map library 2.0, instead of from a table of addresses for two builds. It is checked offline on the six Steam
  builds and Epic 1.005, and tested in the game on Epic and Steam 1.005.

## 1.0.4 (2026-12-07)

Fixes from a player's reports on 1.0.3.

- **Odin rides Sleipnir again in Custom Training** ("Odin has nothing but a horse"): Sleipnir came alone, because in
  the game Odin is a second enemy that has to be spawned beside his horse. Custom Training now spawns him with
  Sleipnir and seats him on it as the simulator's own Odin round does, so the two share one HP bar and move together.
  The Devil Rider's bandit gets the same: it rides its bike again.
- **Mu and Mi stay at their hole:** they come out of a hole that stays where they first appear, but Custom Training
  moved them about 3 m away to space the enemies out. They are now left where the game puts them.
- **More rounds in Round mode:** Summon Entity: Odin, round 10 of both Legendary Bouts (Bonds of Friendship, To Be a
  Hero) and round 5 of Brutal Challenge: Unending Nightmare (the Devil Rider) are offered now.
- **A smooth course list again** (the list lagged): to show Custom Training's name, each move searched every text
  block in the game for its row, up to three searches of about 0.2 s a move, and the equipment part looked the menu
  up again on every move. The name is now written as the game fills each row and the info panel, with no search, and
  the menu is looked up once. Measured on one laptop in Japanese, 24 moves down the list: 27-29 fps, as without the
  mod (27), against 9-10 on 1.0.3; idle on the list, 30 fps.
- **Faster course starts:** Custom Training starts in about 14 s from Yes (21-27 s on 1.0.3). With the simulator's own
  stage, "Begin challenge?" no longer searches the game (two searches of about 0.2 s); with a chosen stage, once
  instead of twice, and once fewer behind the black screen. Searches that ran every 2 seconds for development only are
  gone from players' installs. A vanilla course starts as fast as without the mod (about 14-16 s).
- **The settings menu in the game's language:** Custom Training's menu (F7, LB+RB) was English only. It now follows the
  game's text language. Where the game has its own word (Difficulty, Easy, Normal, Hard, Dynamic, None, Apply, Cancel,
  Back, Hidden, the kinds of enemy, the simulator's tabs, Round), the menu shows the game's word in every language;
  the rest is in Japanese, and in English for the other languages for now. `ui_language` in `settings.txt` chooses one
  (`auto`, `en`, `ja`).
- **A hidden meters panel stayed hidden in every game:** F8 and the menu's Meter row (Hidden) saved the choice, so a
  panel hidden by mistake never came back. Hiding it now lasts until the game closes. Set `meters_start_hidden = on`
  in `settings.txt` to start every game with it hidden.

English menu text is unchanged.

## 1.0.3 (2026-12-03)

Bug fixes for non-English game text, found with Japanese.

- **Custom Training's menu with Japanese text** (player report): choosing a category such as Summons and others could
  open nothing and leave the game paused, with F7 dead until the game was restarted. The menu cut long opponent names
  to fit a row byte by byte, which could split a character, and the game can't show such text. Names are now cut at
  whole characters, and full-width characters count double for the row's width. If it happens on 1.0.2, pause and
  choose Resume to get control back.
- **The meters panel with Japanese text**: the panel's subtitle dropped some characters from opponent names (ネ and ロ,
  for example) and could cut a long setup inside a character. Text patterns that Windows applies to parts of such
  characters caused both; names are now matched by their exact bytes.

English text is unchanged.

## 1.0.2 (2026-12-02)

- **The stage key right after a give-up**: F7 pressed while the course list was coming back offered no stages. The
  level helper's heartbeat pauses while the game loads, and the stages part took that as no helper, which left only
  the simulator's own stage. A helper that is ready and was heard within the last minute now counts, so a course
  confirmed during such a pause also keeps its remembered stage. If the helper really has gone, the fight still
  starts on the standard simulator after about 10 seconds.
- **The stage key after a course**: back on the course list after a give-up or a finished course, F7 could offer
  the stages of an earlier course, which the menu still showed while the list loaded. Until you move the highlight,
  it now offers the course you just played, which the list highlights.
- **The stage key only on the course list**: F7 also opened "Choose a stage" on the screens after choosing a
  course (team, summon level, "Begin challenge?"). It now does nothing there.
- **The stage key on Custom Training after the list wraps**: moving up from the top of the list onto Custom Training,
  F7 did nothing for a few seconds. It now opens the stages.
- **Fewer hitches**: the level helper wrote its status file and looked for stage requests on the game's thread, where
  a file write now and then took 50-100 ms; a background thread does that now. Moving along the course list, the
  Custom Training part searched every text block for its own rows (about 0.6 s a move); it now searches once when the
  menu opens.

## 1.0.1 (2026-12-01)

Bug fixes.

- **Custom Training no longer freezes when started again.** After a give-up, the next Custom Training start froze on
  its first opponent, and the game closed about a minute later. The course still held the party from the fight that
  had been given up, which the game had already removed. The party is now read afresh every moment, and each course
  forgets its fight when it ends.
- **Nothing is remembered across a level change.** The meters panel, Custom Training's panel and course names, the
  Equipment entry in the key guide, the simulator's menu and the settings menu's window are found again each time
  instead of being remembered. Remembered, they could crash the game after a fight or a level change on installs
  without our test harness.
- **No stage choice from within a course.** F7 opens Custom Training's settings, and it also opened "Choose a stage"
  over the fight, which stayed after the settings closed. The stage picker's key now works only on the simulator's
  course list.
- **The stage key picks for the highlighted course.** On the course list, F7 could offer the stages of the course
  highlighted before the last move, or after a fight of a course from earlier, and the stage chosen went to that course.
  It now reads the highlighted course when the key is pressed.
- **Junon Colosseum players:** the compatibility pak no longer lists Training Dummy's three courses, which Junon
  Colosseum's tables carry. They could show as three blank rows on the simulator's Tutorial tab that started
  Training Dummy fights. Custom Training replaces them.
- The first game-thread call now waits until the game is up (the player controller's first restart) instead of
  being made while mods load. Nothing changes on Windows.

## 1.0.0 (2026-11-23)

First release. Simulator Upgrade brings together:

- **Equipment in the simulator**: F3, or Start on a pad, opens the game's main menu on the course list, the stage
  picker, the team screen and "Begin challenge?", with an Equipment entry in the simulator's key guide.
- **Custom Training**, a course on the Combat Training tab:
  - any of 206 opponents, one to three copies, a mixed group of up to three different opponents, or a pre-built round
    from any simulator course;
  - Passive (held, everything refills), Aggressive (real conditions: no refills, Auto-Life only, enemies stay dead
    until Respawn) or Healing (held, the party at 1% HP);
  - Easy, Normal, Dynamic or Hard;
  - everything changeable mid-course from a settings menu in the game's own choice window (F7, or LB + RB on a pad),
    with Respawn (F4, or the menu's first row);
  - Zack and Sephiroth can join the team.
  It replaces Training Dummy's three courses.
- **Meters** in Custom Training: damage, damage taken and healing per second, by character, with the wave number and
  the last clear time in Aggressive. Battle Meters' and Training Dummy's features in one panel.
- **Simulator Stages 1.3.1**, included: stages load without other mods (the fix for the Steam reports, which affected
  Epic too). Custom Training can use every stage; opponents and rounds that need more room
  than a stage has are marked in the menu.
- A compatibility pak for Junon Colosseum players.
