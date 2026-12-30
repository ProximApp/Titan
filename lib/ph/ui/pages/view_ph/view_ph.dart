import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/ph/providers/ph_provider.dart';
import 'package:titan/ph/providers/ph_pdf_provider.dart';
import 'package:titan/ph/ui/pages/ph.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:pdfx/pdfx.dart';
import 'package:qlevar_router/qlevar_router.dart';

class ViewPhPage extends HookConsumerWidget {
  const ViewPhPage({super.key, this.paper});

  final PaperComplete? paper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PaperComplete resolvedPaper = paper ?? ref.watch(phProvider);
    final phPdf = ref.watch(phPdfProvider(resolvedPaper.id));

    return AsyncChild(
      value: phPdf,
      builder: (builder, value) => PhTemplate(
        child: PdfView(
          pageSnapping: !kIsWeb,
          scrollDirection: kIsWeb ? Axis.vertical : Axis.horizontal,
          controller: PdfController(document: openPhPdf(value)),
        ),
      ),
    );
  }
}

class ViewPhDeepLinkPage extends HookConsumerWidget {
  const ViewPhDeepLinkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phId = QR.params['phId']?.toString() ?? '';
    final paper = ref.watch(paperByIdProvider(phId));

    return AsyncChild<PaperComplete>(
      value: paper,
      builder: (context, value) => ViewPhPage(paper: value),
      errorBuilder: (error, stack) => PhTemplate(
        child: Center(
          child: Text(AppLocalizations.of(context)!.phNoJournalInDatabase),
        ),
      ),
    );
  }
}
