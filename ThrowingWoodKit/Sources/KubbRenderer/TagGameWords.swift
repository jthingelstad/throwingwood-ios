import KubbPitch

/// A kept game's words on its tag's screen (the web's src/ui/tag-page.js `seatName`,
/// `gameResultWords` and a seat's note), with the bots named by their level.
public enum TagGameWords {
  /// A seat as the screen shows it: a bot by its level ("Club Bot"), a person by their
  /// name, a guest with none as "Guest".
  public static func seat(_ s: TagGame.Seat, level: String?) -> String {
    s.bot ? SeatWords.botName(level) : (s.name ?? TagWords.aGuest)
  }
  /// "Brave Birch won": the winning side's team name (a bot's side by its words), else
  /// its one player, else "Team A won"; "Match over" with no verified winner.
  public static func result(_ g: TagGame) -> String {
    guard let w = g.winner else { return TagWords.over }
    if let team = g.teams[w] { return TagWords.won(SeatWords.shown(team, level: g.botLevel)) }
    let seats = g.players.filter { $0.side == w }
    if seats.count == 1 { return TagWords.won(seat(seats[0], level: g.botLevel)) }
    return TagWords.won(TagWords.team(w))
  }
  /// A seat's note: its side's team name when that is not its own name, else "Team A".
  public static func note(_ s: TagGame.Seat, in g: TagGame) -> String? {
    guard let side = s.side else { return nil }
    if let team = g.teams[side], team != seat(s, level: g.botLevel) {
      return SeatWords.shown(team, level: g.botLevel)
    }
    return TagWords.team(side)
  }
}
