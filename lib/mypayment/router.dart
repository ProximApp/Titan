import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/navigation/class/module.dart';
import 'package:titan/mypayment/providers/bank_account_holder_provider.dart';
import 'package:titan/mypayment/providers/is_payment_admin.dart';
import 'package:titan/mypayment/providers/structure_list_provider.dart';
import 'package:titan/mypayment/ui/pages/structure_admin_page/structure_admin_page.dart'
    deferred as structure_stores_page;
import 'package:titan/mypayment/ui/pages/fund_page/web_view_modal.dart'
    deferred as fund_page;
import 'package:titan/mypayment/ui/pages/invoices_admin_page/invoices_admin_page.dart'
    deferred as invoices_admin_page;
import 'package:titan/mypayment/ui/pages/invoices_structure_page/invoices_structure_page.dart'
    deferred as structure_invoices_page;
import 'package:titan/mypayment/ui/pages/store_pages/add_edit_store.dart'
    deferred as add_edit_page;
import 'package:titan/mypayment/ui/pages/store_admin_page/store_admin_page.dart'
    deferred as store_admin_page;
import 'package:titan/mypayment/ui/pages/devices_page/devices_page.dart'
    deferred as devices_page;
import 'package:titan/mypayment/ui/pages/main_page/main_page.dart'
    deferred as main_page;
import 'package:titan/mypayment/ui/pages/request_history_page/request_history_page.dart'
    deferred as request_history_page;
import 'package:titan/mypayment/ui/pages/stats_page/stats_page.dart'
    deferred as stats_page;
import 'package:titan/mypayment/ui/pages/store_stats_page/store_stats_page.dart'
    deferred as store_stats_page;
import 'package:titan/mypayment/ui/pages/transfer_structure_page/transfer_structure_page.dart'
    deferred as transfer_structure_page;
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/middlewares/admin_middleware.dart';
import 'package:titan/tools/middlewares/authenticated_middleware.dart';
import 'package:titan/tools/middlewares/deferred_middleware.dart';
import 'package:qlevar_router/qlevar_router.dart';

class PaymentRouter {
  final Ref ref;
  static const String root = '/mypayment';
  static const String stats = '/stats';
  static const String devices = '/devices';
  static const String structureStores = '/structureStores';
  static const String invoicesAdmin = '/invoicesAdmin';
  static const String invoicesStructure = '/invoicesStructure';
  static const String fund = '/fund';
  static const String addEditStore = '/addEditStore';
  static const String transferStructure = '/transferStructure';
  static const String storeAdmin = '/storeAdmin';
  static const String storeStats = '/storeStats';
  static const String requestHistory = '/requestHistory';
  static final Module module = Module(
    getName: (context) => getPaymentName(),
    getDescription: (context) =>
        AppLocalizations.of(context)!.modulePaymentDescription,
    root: PaymentRouter.root,
  );
  PaymentRouter(this.ref);

  QRoute route() => QRoute(
    name: "mypayment",
    path: PaymentRouter.root,
    builder: () => main_page.PaymentMainPage(),
    middleware: [
      AuthenticatedMiddleware(ref),
      DeferredLoadingMiddleware(main_page.loadLibrary),
    ],
    pageType: QCustomPage(
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
    children: [
      QRoute(
        path: PaymentRouter.stats,
        builder: () => stats_page.StatsPage(),
        middleware: [DeferredLoadingMiddleware(stats_page.loadLibrary)],
      ),
      QRoute(
        path: PaymentRouter.devices,
        builder: () => devices_page.DevicesPage(),
        middleware: [DeferredLoadingMiddleware(devices_page.loadLibrary)],
      ),
      QRoute(
        path: PaymentRouter.storeAdmin,
        builder: () => store_admin_page.StoreAdminPage(),
        middleware: [DeferredLoadingMiddleware(store_admin_page.loadLibrary)],
      ),
      QRoute(
        path: PaymentRouter.invoicesAdmin,
        builder: () => invoices_admin_page.InvoicesAdminPage(),
        middleware: [
          DeferredLoadingMiddleware(invoices_admin_page.loadLibrary),
          AdminMiddleware(
            ref,
            isBankAccountHolderProvider,
            // The gate reads the structures list AND the bank account
            // holder, neither of which a cold deep link has loaded yet.
            isLoading: [
              () => ref.read(structureListProvider).isLoading,
              () => ref.read(bankAccountHolderProvider).isLoading,
            ],
          ),
        ],
      ),
      QRoute(
        path: PaymentRouter.invoicesStructure,
        builder: () => structure_invoices_page.StructureInvoicesPage(),
        middleware: [
          DeferredLoadingMiddleware(structure_invoices_page.loadLibrary),
          AdminMiddleware(
            ref,
            isStructureAdminProvider,
            isLoading: [() => ref.read(structureListProvider).isLoading],
          ),
        ],
      ),
      QRoute(
        path: PaymentRouter.structureStores,
        builder: () => structure_stores_page.StructureStoresPage(),
        middleware: [
          DeferredLoadingMiddleware(structure_stores_page.loadLibrary),
          AdminMiddleware(
            ref,
            isStructureAdminProvider,
            isLoading: [() => ref.read(structureListProvider).isLoading],
          ),
        ],
        children: [
          QRoute(
            path: PaymentRouter.addEditStore,
            builder: () => add_edit_page.AddEditStorePage(),
            middleware: [DeferredLoadingMiddleware(add_edit_page.loadLibrary)],
          ),
        ],
      ),
      QRoute(
        path: PaymentRouter.storeStats,
        builder: () => store_stats_page.StoreStatsPage(),
        middleware: [DeferredLoadingMiddleware(store_stats_page.loadLibrary)],
      ),
      QRoute(
        path: PaymentRouter.requestHistory,
        builder: () => request_history_page.RequestHistoryPage(),
        middleware: [
          DeferredLoadingMiddleware(request_history_page.loadLibrary),
        ],
      ),
      QRoute(
        path: PaymentRouter.fund,
        // Web-only: this builder instantiates the WebView page, whose
        // controller needs a `WebViewPlatform` (see web_view_modal.dart);
        // `web_view_modal_widget_test.dart` walks this route with a fake.
        builder: () => fund_page.WebViewExample(),
        middleware: [DeferredLoadingMiddleware(fund_page.loadLibrary)],
      ),
      QRoute(
        path: PaymentRouter.transferStructure,
        builder: () => transfer_structure_page.TransferStructurePage(),
        middleware: [
          DeferredLoadingMiddleware(transfer_structure_page.loadLibrary),
        ],
      ),
    ],
  );
}
