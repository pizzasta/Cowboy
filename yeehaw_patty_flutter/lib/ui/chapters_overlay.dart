import 'package:material_ui/material_ui.dart';

import '../game/chapters.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The road map: every story chapter as a stop on the trip. Any chapter
/// already reached can be started (or replayed) from its first wave; cleared
/// ones get a check mark. Locked stops show only their number.
class ChaptersOverlay extends StatelessWidget {
  const ChaptersOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    final reached = data.chapterReached;
    Widget section(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
      child: Text(label, style: YP.title(15, color: YP.gold)),
    );
    return OverlayScaffold(
      child: Container(
        width: 340,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
        decoration: BoxDecoration(
          color: YP.wood,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: YP.woodDark, width: 6),
          boxShadow: const [
            BoxShadow(
              color: Colors.black87,
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('THE ROAD MAP', style: YP.title(26, color: YP.gold)),
            const SizedBox(height: 2),
            Text(
              'Pick up where you left off. Your gold, weapons '
              'and outfits come with you.',
              textAlign: TextAlign.center,
              style: YP.body(13),
            ),
            section('THE ORIGINAL SHIFT'),
            for (final c in Chapter.values.where((c) => !c.isExpansion))
              _ChapterStop(
                chapter: c,
                unlocked: c.index <= reached.index,
                cleared: data.chaptersCleared.contains(c),
                onTap: () => _start(c),
              ),
            section(
              data.storyContinues
                  ? 'THE STORY CONTINUES'
                  : 'THE STORY CONTINUES (BEAT WAVE 10)',
            ),
            // The secret last stop isn't on the map until it's reached.
            for (final c in Chapter.values.where(
              (c) => c.isExpansion && (!c.isSecret || c.index <= reached.index),
            ))
              _ChapterStop(
                chapter: c,
                unlocked: c.index <= reached.index,
                cleared: data.chaptersCleared.contains(c),
                onTap: () => _start(c),
              ),
            const SizedBox(height: 14),
            WoodButton(
              'BACK',
              onTap: () => game.closeOverlay(YeehawGame.ovChapters),
            ),
          ],
        ),
      ),
    );
  }

  void _start(Chapter c) {
    game.closeOverlay(YeehawGame.ovChapters);
    // From the menu, through the painting; from a receipt, straight in.
    game.startChapterFromMenu(c);
  }
}

class _ChapterStop extends StatelessWidget {
  const _ChapterStop({
    required this.chapter,
    required this.unlocked,
    required this.cleared,
    required this.onTap,
  });
  final Chapter chapter;
  final bool unlocked;
  final bool cleared;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = chapter;
    final waves = c.startWave == c.endWave
        ? 'WAVE ${c.startWave}'
        : 'WAVES ${c.startWave}-${c.endWave}';
    return Semantics(
      button: unlocked,
      enabled: unlocked,
      label: unlocked
          ? 'Chapter ${c.number}, ${c.title}, $waves'
                '${cleared ? ', cleared' : ''}. Start here.'
          : 'Chapter ${c.number}, locked',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Material(
          color: unlocked ? YP.parchment : const Color(0xFF5A3A22),
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: unlocked ? onTap : null,
            child: SizedBox(
              height: 70,
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(6),
                    ),
                    child: SizedBox(
                      width: 60,
                      height: 70,
                      child: unlocked
                          ? ArtImage(
                              c.location.backdrop,
                              width: 60,
                              height: 70,
                              fit: BoxFit.cover,
                            )
                          : const ColoredBox(
                              color: Color(0xFF3F2210),
                              child: Icon(Icons.lock, color: Color(0xFFB08A60)),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CHAPTER ${c.number} · $waves',
                          style: YP.body(
                            11,
                            color: unlocked
                                ? const Color(0xFF7A4A22)
                                : const Color(0xFFB08A60),
                          ),
                        ),
                        Text(
                          unlocked ? c.title.toUpperCase() : '? ? ?',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: YP
                              .title(
                                15,
                                color: unlocked
                                    ? YP.ink
                                    : const Color(0xFFB08A60),
                              )
                              .copyWith(shadows: []),
                        ),
                        if (unlocked)
                          Text(
                            c.location.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: YP.body(11, color: const Color(0xFF7A4A22)),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      cleared
                          ? Icons.check_circle
                          : (unlocked ? Icons.play_arrow : Icons.lock_outline),
                      color: cleared
                          ? const Color(0xFF2E7D32)
                          : (unlocked ? YP.ink : const Color(0xFFB08A60)),
                      size: 26,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
