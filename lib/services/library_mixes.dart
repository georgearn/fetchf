/// The kinds of generated mix the suggestion outcomes are counted by.
enum LibraryMixKind {
  favorites,
  genre,
  artist,

  /// Songs released in one decade, in its main genres.
  decade,

  /// Songs added to the Library lately.
  fresh,

  /// Songs played often before the last 90 days and not since.
  rediscover,

  /// Songs never played, from the genres played most.
  discover,

  /// Songs released in one year: this one, or the last.
  year,

  /// Songs not played lately by the artists played most.
  deepCuts,

  /// Songs of an artist played most, by turns with songs of artists like
  /// them: a radio station.
  artistRadio,
}
