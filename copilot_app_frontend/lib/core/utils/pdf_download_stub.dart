import 'dart:typed_data';

/// Stub for non-web platforms (uses Printing package instead)
void downloadPdf(Uint8List pdfBytes, String filename) {
  // This won't be called on native platforms
  // Native platforms use Printing.layoutPdf instead
}
