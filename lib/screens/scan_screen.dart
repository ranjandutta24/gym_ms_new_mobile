import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme.dart';

/// Full-screen QR scanner. Pops with the scanned text, or a typed code.
/// Used for the gym entrance code (members) and member cards (front desk).
class ScanScreen extends StatefulWidget {
  final String title;
  final String hint;
  final String manualLabel;
  const ScanScreen({super.key, required this.title, required this.hint, this.manualLabel = 'Type the code instead'});

  static Future<String?> open(BuildContext context, {required String title, required String hint, String manualLabel = 'Type the code instead'}) {
    return Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => ScanScreen(title: title, hint: hint, manualLabel: manualLabel)));
  }

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates, formats: const [BarcodeFormat.qrCode]);
  bool _done = false;

  void _finish(String? value) {
    if (_done || value == null || value.trim().isEmpty) return;
    _done = true;
    Navigator.pop(context, value.trim());
  }

  Future<void> _manual() async {
    final ctrl = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(widget.manualLabel),
        content: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Code'), onSubmitted: (s) => Navigator.pop(c, s)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Use code')),
        ],
      ),
    );
    _finish(v);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black, foregroundColor: Colors.white,
        title: Text(widget.title, style: const TextStyle(fontFamily: display, fontSize: 22, color: Colors.white)),
        actions: [
          IconButton(tooltip: 'Torch', onPressed: () => _controller.toggleTorch(), icon: const Icon(Icons.flashlight_on_outlined)),
          IconButton(tooltip: 'Switch camera', onPressed: () => _controller.switchCamera(), icon: const Icon(Icons.cameraswitch_outlined)),
        ],
      ),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            for (final b in capture.barcodes) {
              if (b.rawValue != null) return _finish(b.rawValue);
            }
          },
          errorBuilder: (c, error, [_]) => Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Camera not available (${error.errorCode.name}). Use "${widget.manualLabel}" below.',
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
          )),
        ),
        // viewfinder
        Center(child: Container(
          width: 250, height: 250,
          decoration: BoxDecoration(border: Border.all(color: Plate.yellow, width: 4), borderRadius: BorderRadius.circular(18)),
        )),
        Positioned(left: 24, right: 24, bottom: 40, child: Column(children: [
          Text(widget.hint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
            onPressed: _manual, icon: const Icon(Icons.keyboard_outlined), label: Text(widget.manualLabel),
          ),
        ])),
      ]),
    );
  }
}
