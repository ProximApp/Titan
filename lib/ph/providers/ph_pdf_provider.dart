import 'dart:typed_data';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pdfx/pdfx.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/ph/providers/ph_cover_provider.dart';
import 'package:titan/tools/pdfjs/pdf_js.dart';
import 'package:titan/tools/repository/repository.dart';

/// Opens the PH pdf bytes for a [PdfView], failing inside the returned future
/// on platforms pdfx does not support instead of throwing asynchronously.
///
/// The optional callbacks let tests cover the supported path on hosts where
/// pdfx itself cannot run.
Future<PdfDocument> openPhPdf(
  Uint8List bytes, {
  Future<void> Function()? prepare,
  Future<bool> Function()? supportsPdf,
  Future<PdfDocument> Function(Uint8List)? openDocument,
}) async {
  await (prepare ?? ensurePdfJs)();
  if (!await (supportsPdf ?? hasPdfSupport)()) {
    throw UnsupportedError('PDF viewing is not supported on this platform');
  }
  return (openDocument ?? PdfDocument.openData)(bytes);
}

class PhPdf extends AsyncNotifier<Uint8List> {
  PhPdf(this.phId);

  final String phId;

  Openapi get repository => ref.watch(repositoryProvider);

  @override
  Future<Uint8List> build() async {
    final response = await repository.phPaperIdPdfGet(paperId: phId);
    return response.bodyBytes;
  }

  Future<Uint8List> updatePhPdf(Uint8List bytes) async {
    await repository.phPaperIdPdfPost(paperId: phId, pdf: bytes);
    // Both are kept in memory and would still show the previous file.
    ref.invalidate(phCoverProvider(phId));
    ref.invalidateSelf();
    return bytes;
  }
}

final phPdfProvider = AsyncNotifierProvider.family<PhPdf, Uint8List, String>(
  PhPdf.new,
);
