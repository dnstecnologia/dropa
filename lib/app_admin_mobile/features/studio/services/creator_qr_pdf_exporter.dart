import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:universal_html/html.dart' as html;

/// Exporta cartões imprimíveis com QR Codes de todos os enigmas de QR de um evento.
class CreatorQrPdfExporter {
  static Future<void> exportEventQrPdf(
    BuildContext context, {
    required ParseObject event,
    required List<ParseObject> enigmas,
  }) async {
    final qrEnigmas = enigmas.where((e) {
      final code = (e.get<String>('code') ?? '').trim();
      final type = (e.get<String>('type') ?? '').toLowerCase();
      return code.isNotEmpty && (type == 'qrcode' || !code.contains(','));
    }).toList();

    if (qrEnigmas.isEmpty) {
      if (context.mounted) {
        showStudioSnackBar(
          context,
          'Nenhum enigma com código/QR cadastrado para imprimir.',
          isError: true,
        );
      }
      return;
    }

    final eventTitle =
        event.get<String>('title') ?? event.get<String>('name') ?? 'Expedição Enigma';
    final eventLocation = event.get<String>('location') ?? '';

    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          header: (ctx) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 14),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'ENIGMA STUDIO • PLACAS DE CAMPO',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.Text(
                      eventTitle,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (eventLocation.isNotEmpty)
                  pw.Text(
                    eventLocation,
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
              ],
            ),
          ),
          build: (ctx) => [
            pw.Wrap(
              spacing: 14,
              runSpacing: 14,
              children: qrEnigmas.asMap().entries.map((entry) {
                final idx = entry.key;
                final enigma = entry.value;
                final order = enigma.get<num>('order')?.toInt() ?? (idx + 1);
                final title = (enigma.get<String>('title') ?? '').trim();
                final code = (enigma.get<String>('code') ?? '').trim();
                final displayTitle =
                    title.isNotEmpty ? title : 'Enigma #$order';

                return pw.Container(
                  width: 245,
                  padding: const pw.EdgeInsets.all(14),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey800, width: 1.5),
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  child: pw.Column(
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Text(
                        'ENIGMA #$order',
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        displayTitle,
                        textAlign: pw.TextAlign.center,
                        maxLines: 2,
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 10),
                      pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: code,
                        width: 140,
                        height: 140,
                      ),
                      pw.SizedBox(height: 8),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.grey200,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          code,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Escaneie com o App O Enigma',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey600,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );

      final bytes = await pdf.save();
      final safeName = eventTitle
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final filename = 'qr_${safeName.isEmpty ? 'evento' : safeName}.pdf';

      if (kIsWeb) {
        final blob = html.Blob([bytes], 'application/pdf');
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.AnchorElement(href: url)
          ..setAttribute('download', filename)
          ..click();
        html.Url.revokeObjectUrl(url);
        if (context.mounted) {
          showStudioSnackBar(context, 'PDF gerado e baixado ($filename)!');
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: 'Placas QR Code - $eventTitle',
          text: 'QR Codes imprimíveis do evento $eventTitle',
        ),
      );
    } catch (e) {
      if (context.mounted) {
        showStudioSnackBar(
          context,
          'Erro ao exportar PDF de QR Codes: $e',
          isError: true,
        );
      }
    }
  }
}
