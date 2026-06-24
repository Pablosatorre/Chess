# Chess

Playable 3D chess on a real, in-world board for FiveM.

You walk up to a chess table somewhere on the map, sit down, and play an actual
game of chess - pieces are physical props on the board, moved by clicking from a
locked overhead camera. You can play another player face-to-face, play against a
built-in AI on three difficulties, put cash on the line, or just pull up a chair
and spectate someone else's game. The rules engine (move generation, check,
castling, en passant, promotion, the draw rules) is written from scratch in Lua
and runs server-side, so the server is the single source of truth and the client
can't cheat a move past it. Works on ESX, QBCore, or fully standalone.

## Preview

▶️ Video: https://youtu.be/OQIW-MiO0eI

## Dependencies

This resource ships the *logic and the UI* but not the 3D models. It needs the
free **`bzzz_chess`** prop pack, which provides the table, board, chair, the
piece models for both colours, and the sit animations. Without it you'll spawn
invisible/missing props.

- Get the free `bzzz_chess` pack here: https://bzzz.tebex.io/package/7496727 and
  drop it in your `resources` folder.
- **Start `bzzz_chess` BEFORE `Chess`.** The model names are referenced at
  spawn time, so the pack has to be loaded first.

## Install

1. Drop the `Chess` folder into your `resources` directory.
2. In your `server.cfg`, ensure the prop pack first, then this resource:
   ```cfg
   ensure bzzz_chess
   ensure Chess
   ```
3. Open `config.lua` and set a **real table coordinate**. The shipped coord in
   `Config.Tables` is only an example spot - point it at a real, flat surface on
   your map (and add more entries if you want more tables).

That's it. There's no SQL and nothing else to wire up.

## Config highlights

Everything lives in `config.lua` and is commented inline. The things you'll
actually want to touch:

- **`Config.Tables`** - one entry per chess set: world `coords`, `heading`, and
  an optional map `blip` (sprite/colour/scale/label). Add as many as you like.
- **`Config.Betting`** - `enabled`, `account` (`cash`/`bank`), `min`/`max` stake,
  the quick-pick `presets` shown in the UI, and `rakePercent` (0 = the full pot
  goes to the winner, no house cut).
- **`Config.AI`** - the three difficulty levels. Each has a search `depth`
  (higher = stronger and slower), a `blunder` chance (probability the AI picks a
  near-best move instead of the best one, so Easy feels human), and a `thinkMs`
  delay so replies don't snap back instantly.
- **`Config.Spotlight`** - a warm light over the board during night hours
  (`startHour`/`endHour` wrap past midnight), with colour/brightness/range.
- **`Config.Sounds`** - global `volume` plus the trigger names; the actual blips
  are synthesised in the browser (no audio files to ship).
- **`Config.Camera`** - overhead height, tilt, FOV, and the lobby orbit speed.
- **`Config.Debug`** - flip to `true` to get verbose console logs and the
  `rc_*` dev commands; ships `false`.

## Framework note

On boot the resource detects your framework via `GetResourceState` (see
`server/framework.lua`):

- **ESX** (`es_extended`) and **QBCore** (`qb-core`) - full money support for
  betting.
- **Standalone** - everything works *except* betting, which is force-disabled
  (there's no economy to move money through). Names fall back to the Steam name.

Nothing else in the codebase calls a framework SDK directly, so adding a new
framework is a matter of filling in that one adapter file.

## Building the UI

The `Chess.zip` on the releases page already ships with the UI pre-built, so a
normal install is drag-and-drop and you do **not** need Node to run it.

The build output (`web/build`) is not committed to keep the repo clean. If you
cloned the source instead of downloading the release, build the UI once (it's a
small React + Vite app):

```sh
cd web
npm install
npm run build
```

That writes `web/build`, which is what `fxmanifest.lua` points the `ui_page` at.
Restart the resource to pick up a new build.

## Known limitations

I'd rather be honest about the rough edges than oversell:

- **No rematch button yet.** The result screen has one but it's disabled - to
  play again, just leave and sit back down at the table.
- **No database persistence.** Games live in server memory. If a player
  disconnects *before the first move* of a wagered game, it's treated as an
  abort and both stakes are refunded; if the refund can't be delivered (e.g. the
  player is already gone) it logs a `[Chess] WARNING` so you can
  compensate manually. After the first move, a disconnect is a real forfeit.
- **The AI is a from-scratch minimax** (negamax + alpha-beta + piece-square
  tables, capped search depth). It plays a reasonable club-level game and will
  punish hanging pieces, but it is not Stockfish - don't expect engine-perfect
  play, especially in the endgame.

## Credits

- The 3D table/board/chair/piece models and sit animations come from the
  **`bzzz_chess`** prop pack - full credit to its author. This resource would be
  a pile of invisible props without it.
- The SVG chess piece icons used in the NUI are the **cburnett** set by
  Colin M.L. Burnett, originally published on Wikimedia Commons and used by
  Lichess. Available under GPL / BSD / GFDL.
  <https://commons.wikimedia.org/wiki/Category:SVG_chess_pieces>
