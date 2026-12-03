/// What build this is, shown in Settings so a playtester can tell which
/// build they're running.
///
/// [version] tracks pubspec.yaml (a test keeps them in step). The commit
/// and build date come from `--dart-define=YP_COMMIT=...` /
/// `--dart-define=YP_BUILT=...`, which only the web playtest's Vercel
/// build passes (store builds take no defines; see release-builds.yml).
class BuildInfo {
  static const version = '1.0.0+1';
  static const commit = String.fromEnvironment('YP_COMMIT');
  static const built = String.fromEnvironment('YP_BUILT');

  /// e.g. "v1.0.0+1 · 6a393b9 · 2026-12-03 19:20 UTC", or just the version.
  static String get label {
    final parts = ['v$version'];
    if (commit.isNotEmpty) {
      parts.add(commit.length > 7 ? commit.substring(0, 7) : commit);
    }
    if (built.isNotEmpty) parts.add(built);
    return parts.join(' · ');
  }
}
