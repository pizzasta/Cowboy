import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the native share sheet with a PNG. Never throws: sharing is a bonus.
Future<void> shareImage(
  BuildContext context,
  Uint8List png, {
  required String fileName,
  required String text,
  GlobalKey? anchor,
}) async {
  try {
    final box = anchor?.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size; // required on iPad
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: fileName)],
        text: text,
        sharePositionOrigin: origin,
      ),
    );
  } catch (_) {}
}

/// "SHARE KILL-CAM" button, shown when this run captured a boss kill.
class KillCamShareButton extends StatefulWidget {
  const KillCamShareButton({super.key, required this.png, this.width = 260});
  final Uint8List png;
  final double width;

  @override
  State<KillCamShareButton> createState() => _KillCamShareButtonState();
}

class _KillCamShareButtonState extends State<KillCamShareButton> {
  final _key = GlobalKey();
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: _key,
      child: _GoldButton(
        width: widget.width,
        onTap: () async {
          if (_busy) return;
          _busy = true;
          await shareImage(
            context,
            widget.png,
            fileName: 'yeehaw_patty_killcam.png',
            text: 'ORDER UP. 🤠🍔 #YeehawPatty',
            anchor: _key,
          );
          _busy = false;
        },
      ),
    );
  }
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.width, required this.onTap});
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFE08A), Color(0xFFC8901E)],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF5A3A08), width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x88FFCC4D), blurRadius: 14),
          ],
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.movie_filter, color: Color(0xFF3A2206), size: 20),
            SizedBox(width: 8),
            Text(
              'SHARE KILL-CAM',
              style: TextStyle(
                fontFamily: 'Rye',
                fontSize: 17,
                color: Color(0xFF3A2206),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
