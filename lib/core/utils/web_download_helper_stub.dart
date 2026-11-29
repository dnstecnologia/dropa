import 'dart:typed_data';

void downloadBytesOnWeb(Uint8List bytes, String filename, String mimeType) {
  // No-op fora da plataforma Web; downloads móveis usam SharePlus com XFile.fromData.
}
