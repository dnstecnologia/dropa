import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Baixa bytes diretamente no navegador usando APIs modernas compatíveis com WebAssembly (`package:web`).
void downloadBytesOnWeb(Uint8List bytes, String filename, String mimeType) {
  final jsBytes = bytes.toJS;
  final blob = web.Blob(
    <JSAny>[jsBytes].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  anchor.click();
  web.URL.revokeObjectURL(url);
}
