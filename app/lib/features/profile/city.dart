import '../../l10n/app_localizations.dart';

/// Cities ProCap launches in (Jaipur first, then the rest of Rajasthan). The name is the code stored in profiles.city.
enum City {
  jaipur,
  jodhpur,
  udaipur,
  kota,
  ajmer,
  bhiwadi,
  other;

  String label(AppLocalizations l10n) => switch (this) {
        City.jaipur => l10n.cityJaipur,
        City.jodhpur => l10n.cityJodhpur,
        City.udaipur => l10n.cityUdaipur,
        City.kota => l10n.cityKota,
        City.ajmer => l10n.cityAjmer,
        City.bhiwadi => l10n.cityBhiwadi,
        City.other => l10n.cityOther,
      };
}
