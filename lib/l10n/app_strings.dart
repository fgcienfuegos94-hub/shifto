import 'package:flutter/material.dart';

class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode.toLowerCase();
    const supported = {'es', 'en', 'fr', 'de', 'it', 'pt'};
    return AppStrings(supported.contains(code) ? code : 'en');
  }

  String _t(Map<String, String> map) => map[lang] ?? map['en']!;

  String get tabMonth => _t({'es': 'Mes', 'en': 'Month', 'fr': 'Mois', 'de': 'Monat', 'it': 'Mese', 'pt': 'Mês'});
  String get tabYear => _t({'es': 'Año', 'en': 'Year', 'fr': 'Année', 'de': 'Jahr', 'it': 'Anno', 'pt': 'Ano'});
  String get tabSummary => _t({'es': 'Resumen', 'en': 'Summary', 'fr': 'Bilan', 'de': 'Statistik', 'it': 'Riepilogo', 'pt': 'Resumo'});
  String get tabSettings => _t({'es': 'Ajustes', 'en': 'Settings', 'fr': 'Réglages', 'de': 'Optionen', 'it': 'Opzioni', 'pt': 'Ajustes'});

  String get paintMode => _t({'es': 'Pintar', 'en': 'Paint', 'fr': 'Peindre', 'de': 'Malen', 'it': 'Dipingi', 'pt': 'Pintar'});
  String get done => _t({'es': 'Listo', 'en': 'Done', 'fr': 'OK', 'de': 'Fertig', 'it': 'Fatto', 'pt': 'Pronto'});
  String get patternBtn => _t({'es': 'Patrón', 'en': 'Pattern', 'fr': 'Cycle', 'de': 'Muster', 'it': 'Ciclo', 'pt': 'Padrão'});
  String get coupleBtn => _t({'es': 'Pareja', 'en': 'Partner', 'fr': 'Couple', 'de': 'Partner', 'it': 'Coppia', 'pt': 'Par'});
  String get erase => _t({'es': 'Libre / Borrar', 'en': 'Off / Clear', 'fr': 'Repos', 'de': 'Frei', 'it': 'Libero', 'pt': 'Folga'});
  String get freeDay => _t({'es': 'Libre', 'en': 'Off', 'fr': 'Repos', 'de': 'Frei', 'it': 'Libero', 'pt': 'Folga'});
  String get dragHint => _t({
        'es': 'Desliza el dedo sobre los días para pintar rápido',
        'en': 'Drag across days to paint fast',
        'fr': 'Glissez sur les jours pour peindre vite',
        'de': 'Zum schnellen Malen über Tage ziehen',
        'it': 'Trascina sui giorni per dipingere velocemente',
        'pt': 'Arraste pelos dias para pintar rápido',
      });

  String get weeksLabel => _t({'es': 'sem.', 'en': 'wks', 'fr': 'sem.', 'de': 'Wo.', 'it': 'sett.', 'pt': 'sem.'});
  String get daysLabel => _t({'es': 'días', 'en': 'days', 'fr': 'jours', 'de': 'Tage', 'it': 'giorni', 'pt': 'dias'});
  String get hoursLabel => _t({'es': 'h', 'en': 'h', 'fr': 'h', 'de': 'Std.', 'it': 'h', 'pt': 'h'});
  String get annualTotalTitle => _t({
        'es': 'Estadística anual',
        'en': 'Annual statistics',
        'fr': 'Statistiques annuelles',
        'de': 'Jahresstatistik',
        'it': 'Statistica annuale',
        'pt': 'Estatística anual',
      });

  String get appearance => _t({'es': 'Estilos visuales (6 diseños)', 'en': 'Visual styles (6 designs)', 'fr': 'Styles visuels (6)', 'de': 'Design-Stile (6)', 'it': 'Stili visivi (6)', 'pt': 'Estilos visuais (6)'});
  String get darkMode => _t({'es': 'Modo oscuro', 'en': 'Dark mode', 'fr': 'Mode sombre', 'de': 'Dunkelmodus', 'it': 'Modalità scura', 'pt': 'Modo escuro'});
  String get proPreviewBanner => _t({
        'es': 'Vista previa · Disponible en Versión Pro',
        'en': 'Preview · Available in Pro Version',
        'fr': 'Aperçu · Disponible en Version Pro',
        'de': 'Vorschau · In der Pro-Version verfügbar',
        'it': 'Anteprima · Disponibile in Versione Pro',
        'pt': 'Prévia · Disponível na Versão Pro',
      });
  String get revertSwiss => _t({'es': 'Salir', 'en': 'Exit', 'fr': 'Quitter', 'de': 'Beenden', 'it': 'Esci', 'pt': 'Sair'});
  String get proActiveLabel => _t({
        'es': 'Versión Pro activa',
        'en': 'Pro Version active',
        'fr': 'Version Pro active',
        'de': 'Pro-Version aktiv',
        'it': 'Versione Pro attiva',
        'pt': 'Versão Pro ativa',
      });
  String get freeActiveLabel => _t({
        'es': 'Versión Gratuita (Editorial Suizo)',
        'en': 'Free Version (Swiss Editorial)',
        'fr': 'Version Gratuite',
        'de': 'Kostenlose Version',
        'it': 'Versione Gratuita',
        'pt': 'Versão Gratuita',
      });

  List<String> get weekdaysShort {
    const map = {
      'es': ['L', 'M', 'X', 'J', 'V', 'S', 'D'],
      'en': ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
      'fr': ['L', 'M', 'M', 'J', 'V', 'S', 'D'],
      'de': ['M', 'D', 'M', 'D', 'F', 'S', 'S'],
      'it': ['L', 'M', 'M', 'G', 'V', 'S', 'D'],
      'pt': ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'],
    };
    return map[lang] ?? map['en']!;
  }
}
