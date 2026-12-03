# Changelog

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
