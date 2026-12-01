/// The single source of truth for where the game is. Every screen change
/// goes through `YeehawGame._enter`, so overlays can never stack and timers,
/// sensors and music never keep running where they shouldn't.
enum GameState {
  boot,
  intro,
  title,
  tutorial,
  playing,
  paused,
  boss,
  gamble,
  victory,
  gameOver,
}
