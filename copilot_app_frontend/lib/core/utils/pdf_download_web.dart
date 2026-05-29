// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:typed_data';

/// Download PDF file on web platform
void downloadPdf(Uint8List pdfBytes, String filename) {
  // Create blob from PDF bytes
  final blob = html.Blob([pdfBytes], 'application/pdf');
  
  // Create download URL
  final url = html.Url.createObjectUrlFromBlob(blob);
  
  // Create anchor element and trigger download
  final anchor = html.AnchorElement()
    ..href = url
    ..download = filename
    ..style.display = 'none';
  
  html.document.body?.append(anchor);
  anchor.click();
  
  // Cleanup
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}
