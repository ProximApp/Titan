import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/mypayment/providers/stores_list_provider.dart';

extension StoreRefusalMessage on StoreRefusal {
  String message(AppLocalizations l10n) => switch (this) {
    StoreRefusal.nameTaken => l10n.paiementStoreNameTaken,
    StoreRefusal.associationTaken => l10n.paiementStoreAssociationTaken,
    StoreRefusal.hasHistory => l10n.paiementStoreHasHistory,
  };
}
