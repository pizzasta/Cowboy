import 'interactive_props.dart';

/// The story campaign, split into chapters the player can resume from.
///
/// Chapters 1-4 are the original Waves 1-10 (Justice Was Served stays the
/// milestone at the end of Chapter 4); Chapters 5-9 are the extended story,
/// Waves 11-25, three waves per location with the location's boss on the
/// third. Wave 25 ends with the twist, and Chapter 10 (Waves 26-30) is the
/// secret final chapter it unlocks: never named or shown before it's
/// reached. Night Shift is a separate survival mode and never touches these.
///
/// Reaching a chapter's first wave unlocks it for good: losing at Wave 24
/// means retrying Chapter 9 from Wave 23, not starting over at Wave 1.
enum Chapter {
  driveThru(1, 1, 'The Lunch Rush', Location.fastFoodRestaurant),
  gasStation(2, 4, 'Last Gas for 400 Miles', Location.gasStation),
  countyFair(3, 7, 'Funnel Cake and Fury', Location.countyFair),
  showdown(4, 10, 'The Final Showdown', Location.fastFoodRestaurant),
  motel(5, 11, 'The Questionable Vacation', Location.motel),
  grocery(6, 14, 'Cleanup on Aisle Five', Location.grocery),
  area57(7, 17, 'Absolutely Nothing Suspicious', Location.area57),
  factory(8, 20, 'The Secret Sauce', Location.factory),
  corporate(9, 23, 'Corporate Wants a Word', Location.corporate),
  // Secret: hidden on the road map, in menus and in store copy until reached.
  mothership(10, 26, 'The Final Pickle', Location.mothership);

  const Chapter(this.number, this.startWave, this.title, this.location);

  /// 1-based, as shown to the player ("CHAPTER 5").
  final int number;
  final int startWave;
  final String title;
  final Location location;

  /// The last story wave: the Final Pickle.
  static const finaleWave = 30;

  /// Corporate's boss, and the twist that follows it.
  static const twistWave = 25;

  /// The original campaign's last wave (Justice Was Served).
  static const originalFinale = 10;

  int get endWave =>
      this == values.last ? finaleWave : values[index + 1].startWave - 1;

  /// The extended story (Chapters 5-10).
  bool get isExpansion => startWave > originalFinale;

  /// The chapter nobody is told about (it's the twist).
  bool get isSecret => this == mothership;

  /// How many waves it has (three, or five for the finale).
  int get length => endWave - startWave + 1;

  /// 0-based: how far into its chapter [wave] is.
  static int waveInChapter(int wave) => wave - forWave(wave).startWave;

  /// The chapter a story wave belongs to (clamped to the campaign).
  static Chapter forWave(int wave) {
    for (final c in values.reversed) {
      if (wave >= c.startWave) return c;
    }
    return values.first;
  }

  static Chapter? byNumber(int n) =>
      n >= 1 && n <= values.length ? values[n - 1] : null;

  /// The chapter a save had reached before chapters existed: the original
  /// campaign's furthest wave (Night Shift waves never count), plus the
  /// Motel for anyone who has already beaten Wave 10.
  static Chapter migrated({
    required int highestWave,
    required bool beatOriginal,
  }) {
    if (beatOriginal) return motel;
    return forWave(highestWave.clamp(1, originalFinale));
  }
}
