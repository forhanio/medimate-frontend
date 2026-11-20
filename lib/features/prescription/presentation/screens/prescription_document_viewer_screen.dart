import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

class PrescriptionDocumentViewerScreen extends StatelessWidget {
  PrescriptionDocumentViewerScreen({
    super.key,
    required this.bytes,
    required this.mimeType,
  }) : _bytes = Uint8List.fromList(bytes);

  /// Validated document bytes supplied by PrescriptionApiService.
  final Uint8List bytes;
  final String mimeType;

  // Own a separate buffer for the lifetime of this screen.
  final Uint8List _bytes;

  @override
  Widget build(BuildContext context) {
    Widget content;

    switch (mimeType) {
      case 'application/pdf':
        content = PdfViewer.data(
          _bytes,
          sourceName: 'prescription',
          key: const ValueKey('prescription-pdf-viewer'),
        );
        break;

      case 'image/jpeg':
      case 'image/png':
        content = InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Center(
            child: Image.memory(
              _bytes,
              key: const ValueKey('prescription-image-viewer'),
              fit: BoxFit.contain,
              gaplessPlayback: false,
              errorBuilder: (context, error, stackTrace) {
                return const Center(
                  child: Text('Unable to display document image.'),
                );
              },
            ),
          ),
        );
        break;

      default:
        content = const Center(
          child: Text('Unsupported prescription document type.'),
        );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Prescription Document')),
      body: SafeArea(child: content),
    );
  }
}
