import 'package:flutter/material.dart';

class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  static AppStrings of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode.toLowerCase();
    const supported = {'es', 'en', 'fr', 'de', 'it', 'pt'};
    return AppStrings(supported.contains(code) ? code : 'en');
  }

  String _t(String es, String en, String fr, String de, String it, String pt) {
    switch (lang) {
      case 'es':
        return es;
      case 'fr':
        return fr;
      case 'de':
        return de;
      case 'it':
        return it;
      case 'pt':
        return pt;
      default:
        return en;
    }
  }

  String get tabMonth => _t('Mes', 'Month', 'Mois', 'Monat', 'Mese', 'Mês');
  String get tabYear => _t('Año', 'Year', 'Année', 'Jahr', 'Anno', 'Ano');
  String get tabSummary => _t('Resumen', 'Summary', 'Bilan', 'Statistik', 'Riepilogo', 'Resumo');
  String get tabSettings => _t('Ajustes', 'Settings', 'Réglages', 'Optionen', 'Opzioni', 'Ajustes');

  String get paintMode => _t('Pintar', 'Paint', 'Peindre', 'Malen', 'Dipingi', 'Pintar');
  String get done => _t('Listo', 'Done', 'OK', 'Fertig', 'Fatto', 'Pronto');
  String get patternBtn => _t('Patrón', 'Pattern', 'Cycle', 'Muster', 'Ciclo', 'Padrão');
  String get coupleBtn => _t('Pareja', 'Partner', 'Couple', 'Partner', 'Coppia', 'Par');
  String get erase => _t('Libre / Borrar', 'Off / Clear', 'Repos', 'Frei', 'Libero', 'Folga');
  String get freeDay => _t('Libre', 'Off', 'Repos', 'Frei', 'Libero', 'Folga');
  String get todayBtn => _t('Hoy', 'Today', 'Auj.', 'Heute', 'Oggi', 'Hoje');
  String get goToToday => _t('Ir a hoy', 'Go to today', "Aller à aujourd'hui", 'Zu heute', 'Vai a oggi', 'Ir para hoje');
  String get editLabel => _t('Editar', 'Edit', 'Éditer', 'Öffnen', 'Modifica', 'Editar');
  String get alarmLabel => _t('Alarma', 'Alarm', 'Alarme', 'Wecker', 'Sveglia', 'Alarme');
  String get shiftsLabel => _t('Turnos', 'Shifts', 'Postes', 'Schichten', 'Turni', 'Turnos');
  String get dragHint => _t(
        'Desliza el dedo sobre los días para pintar rápido',
        'Drag across days to paint fast',
        'Glissez sur les jours pour peindre vite',
        'Zum schnellen Malen über Tage ziehen',
        'Trascina sui giorni per dipingere velocemente',
        'Arraste pelos dias para pintar rápido',
      );
  String get tapMonthHint => _t(
        'Toca cualquier mes para abrirlo en detalle',
        'Tap any month to open it in detail',
        'Touchez un mois pour le voir en détail',
        'Tippe auf einen Monat für Details',
        'Tocca un mese per aprirlo in dettaglio',
        'Toque em qualquer mês para abrir',
      );

  String get quickShiftLabel => _t('Turno rápido', 'Quick shift', 'Poste rapide', 'Schnellschicht', 'Turno rapido', 'Turno rápido');
  String get payrollSwapsLabel => _t('Nómina y cambios', 'Payroll & swaps', 'Paie & échanges', 'Zuschläge & Tausch', 'Busta paga & cambi', 'Folha e trocas');
  String get holidayLabel => _t('Festivo', 'Holiday', 'Férié', 'Feiertag', 'Festivo', 'Feriado');
  String get extraHoursLabel => _t('Horas extra', 'Overtime', 'Heures sup.', 'Überstunden', 'Straordinari', 'Horas extra');
  String get swapLabel => _t('Cambio ⇄', 'Swap ⇄', 'Échange ⇄', 'Tausch ⇄', 'Cambio ⇄', 'Troca ⇄');
  String get noDayNotes => _t('Sin notas para este día.', 'No notes for this day.', 'Aucune note pour ce jour.', 'Keine Notizen für diesen Tag.', 'Nessuna nota per questo giorno.', 'Sem notas para este dia.');
  String get addNoteHint => _t('Añadir nota o recordatorio...', 'Add note or reminder...', 'Ajouter une note...', 'Notiz hinzufügen...', 'Aggiungi nota...', 'Adicionar nota...');
  String dayNotesLabel(int count) => _t(
        'Notas del día ($count)',
        'Day notes ($count)',
        'Notes du jour ($count)',
        'Tagesnotizen ($count)',
        'Note del giorno ($count)',
        'Notas do dia ($count)',
      );

  String get weeksLabel => _t('sem.', 'wks', 'sem.', 'Wo.', 'sett.', 'sem.');
  String get daysLabel => _t('días', 'days', 'jours', 'Tage', 'giorni', 'dias');
  String get hoursLabel => _t('h', 'h', 'h', 'Std.', 'h', 'h');
  String get annualTotalTitle => _t('Estadística anual', 'Annual statistics', 'Statistiques annuelles', 'Jahresstatistik', 'Statistica annuale', 'Estatística anual');
  String get statsTitle => _t('ESTADÍSTICAS', 'STATISTICS', 'STATISTIQUES', 'STATISTIKEN', 'STATISTICHE', 'ESTATÍSTICAS');
  String get scopeMonth => _t('Mes', 'Month', 'Mois', 'Monat', 'Mese', 'Mês');
  String get scopeYear => _t('Año', 'Year', 'Année', 'Jahr', 'Anno', 'Ano');
  String get scopeRange => _t('Rango', 'Range', 'Plage', 'Zeitraum', 'Intervallo', 'Período');
  String get fromLabel => _t('DESDE', 'FROM', 'DU', 'VON', 'DAL', 'DE');
  String get toLabel => _t('HASTA', 'TO', 'AU', 'BIS', 'AL', 'ATÉ');
  String get colShifts => _t('Turnos', 'Shifts', 'Postes', 'Schichten', 'Turni', 'Turnos');
  String get colCount => _t('Cant.', 'Count', 'Qté', 'Anz.', 'Qtà', 'Qtd.');
  String get colTime => _t('Tiempo', 'Time', 'Temps', 'Zeit', 'Ore', 'Tempo');
  String get colGlobal => _t('Global', 'Total', 'Total', 'Gesamt', 'Totale', 'Total');
  String get base5d => _t('Base 5d/sem', '5d/wk base', 'Base 5j/sem', 'Basis 5T/Wo', 'Base 5g/sett', 'Base 5d/sem');
  String get base7d => _t('Base 7d/sem', '7d/wk base', 'Base 7j/sem', 'Basis 7T/Wo', 'Base 7g/sett', 'Base 7d/sem');
  String get swapsTitle => _t('BALANCE DE CAMBIOS ⇄', 'SHIFT SWAPS BALANCE ⇄', 'BILAN DES ÉCHANGES ⇄', 'TAUSCHBILANZ ⇄', 'BILANCIO CAMBI ⇄', 'BALANÇO DE TROCAS ⇄');
  String get swapsEmptyHint => _t(
        'Sin cambios registrados. Toca cualquier día y pulsa «Cambio ⇄» para llevar el control de turnos debidos con compañeros.',
        'No swaps recorded. Tap any day and press "Swap ⇄" to track owed shifts with coworkers.',
        'Aucun échange enregistré. Touchez un jour puis « Échange ⇄ » pour suivre vos échanges.',
        'Kein Tausch eingetragen. Tippe auf einen Tag und „Tausch ⇄“, um Dienste im Blick zu behalten.',
        'Nessun cambio registrato. Tocca un giorno e premi «Cambio ⇄» per tenere traccia dei turni.',
        'Sem trocas registadas. Toque num dia e prima «Troca ⇄» para gerir trocas com colegas.',
      );
  String get recentSwaps => _t('Últimos cambios', 'Recent swaps', 'Derniers échanges', 'Letzte Tausche', 'Ultimi cambi', 'Últimas trocas');
  String get nearNotesTitle => _t('NOTAS CERCANAS (30 DÍAS)', 'UPCOMING & RECENT NOTES (30D)', 'NOTES PROCHES (30 JOURS)', 'NOTIZEN (30 TAGE)', 'NOTE VICINE (30 GIORNI)', 'NOTAS PRÓXIMAS (30 DIAS)');
  String get pastLabel => _t('Pasadas', 'Past', 'Passées', 'Vergangen', 'Passate', 'Passadas');
  String get upcomingLabel => _t('Próximas', 'Upcoming', 'À venir', 'Anstehend', 'Prossime', 'Próximas');
  String get noNearNotes => _t('No hay notas cercanas', 'No nearby notes', 'Aucune note proche', 'Keine Notizen im Zeitraum', 'Nessuna nota vicina', 'Sem notas próximas');
  String get searchNotesTitle => _t('BUSCAR EN NOTAS', 'SEARCH NOTES', 'RECHERCHER DANS LES NOTES', 'NOTIZEN DURCHSUCHEN', 'CERCA NELLE NOTE', 'PESQUISAR NAS NOTAS');
  String get searchNotesHint => _t('Palabra clave (ej. médico, ITV...)', 'Keyword (e.g. doctor, car...)', 'Mot-clé (ex. médecin...)', 'Suchbegriff (z. B. Arzt...)', 'Parola chiave (es. medico...)', 'Palavra-chave (ex. médico...)');
  String get searchBtn => _t('BUSCAR', 'SEARCH', 'CHERCHER', 'SUCHEN', 'CERCA', 'BUSCAR');
  String get searchEmptyPrompt => _t('Escribe un texto y pulsa BUSCAR para ver coincidencias', 'Type text and tap SEARCH to see matches', 'Saisissez un texte et touchez CHERCHER', 'Text eingeben und SUCHEN tippen', 'Scrivi un testo e tocca CERCA', 'Escreva algo e toque em BUSCAR');
  String get noDataLabel => _t('No hay datos para mostrar', 'No results found', 'Aucun résultat', 'Keine Treffer', 'Nessun dato da mostrare', 'Sem resultados');

  String remainingShort(int n) => _t('quedan $n', '$n left', 'reste $n', 'noch $n', 'restano $n', 'restam $n');
  String exceededShort(int n) => _t('+$n extra', '+$n over', '+$n dépassé', '+$n über', '+$n oltre', '+$n acima');
  String owesYou(int n) => _t('Te debe $n', 'Owes you $n', 'Te doit $n', 'Schuldet dir $n', 'Ti deve $n', 'Deve-te $n');
  String youOwe(int n) => _t('Le debes $n', 'You owe $n', 'Tu dois $n', 'Du schuldest $n', 'Gli devi $n', 'Deves $n');
  String get evenBalance => _t('En paz (0)', 'Even (0)', 'À jour (0)', 'Ausgeglichen (0)', 'Pari (0)', 'Quites (0)');

  String get appearance => _t('Estilos visuales (7 diseños)', 'Visual styles (7 designs)', 'Styles visuels (7)', 'Design-Stile (7)', 'Stili visivi (7)', 'Estilos visuais (7)');
  String get darkMode => _t('Modo oscuro', 'Dark mode', 'Mode sombre', 'Dunkelmodus', 'Modalità scura', 'Modo escuro');
  String get weekNumbersTitle => _t('Número de semana (S01–S53)', 'Week numbers (W01–W53)', 'Numéros de semaine (S01–S53)', 'Kalenderwochen (KW01–KW53)', 'Numero settimana (S01–S53)', 'Número da semana (S01–S53)');
  String get weekNumbersSub => _t('Muestra la columna de semana ISO en el mes', 'Show ISO week column in month view', 'Affiche la colonne semaine ISO', 'ISO-Wochenspalte im Monat anzeigen', 'Mostra la colonna settimana ISO', 'Mostra a coluna de semana ISO');
  String get proPreviewBanner => _t(
        'Vista previa · Disponible en Versión Pro',
        'Preview · Available in Pro Version',
        'Aperçu · Disponible en Version Pro',
        'Vorschau · In der Pro-Version verfügbar',
        'Anteprima · Disponibile in Versione Pro',
        'Prévia · Disponível na Versão Pro',
      );
  String get revertSwiss => _t('Salir', 'Exit', 'Quitter', 'Beenden', 'Esci', 'Sair');
  String get proActiveLabel => _t('Versión Pro activa', 'Pro Version active', 'Version Pro active', 'Pro-Version aktiv', 'Versione Pro attiva', 'Versão Pro ativa');
  String get freeActiveLabel => _t('Versión Gratuita (Editorial Suizo)', 'Free Version (Swiss Editorial)', 'Version Gratuite', 'Kostenlose Version', 'Versione Gratuita', 'Versão Gratuita');

  String get settingsShiftsTitle => _t('Mis turnos y alarmas', 'My shifts & alarms', 'Mes postes et alarmes', 'Schichten & Wecker', 'Miei turni e sveglie', 'Meus turnos e alarmes');
  String get settingsPatternsTitle => _t('Patrones largos / Ciclos', 'Long patterns / Cycles', 'Cycles et roulements', 'Schichtmuster / Zyklen', 'Cicli e turnazioni', 'Padrões longos / Ciclos');
  String get settingsPatternsSub => _t('Rellena meses enteros o limpia un rango en un toque', 'Fill full months or clear a date range in one tap', 'Remplissez des mois ou effacez une plage', 'Fülle Monate oder lösche einen Zeitraum', 'Compila interi mesi o pulisci un intervallo', 'Preencha meses ou limpe um período');
  String get settingsSharePngTitle => _t('Compartir imagen del mes (PNG)', 'Share month card (PNG)', 'Partager image du mois (PNG)', 'Monatskarte teilen (PNG)', 'Condividi immagine mese (PNG)', 'Partilhar imagem do mês (PNG)');
  String get settingsSharePngSub => _t('Genera una tarjeta limpia de tu cuadrante sin notas privadas', 'Generate a clean schedule image without private notes', 'Image propre sans vos notes privées', 'Sauberes Monatsbild ohne private Notizen', 'Immagine pulita senza note private', 'Imagem limpa sem as suas notas privadas');
  String get settingsExportIcsTitle => _t('Exportar calendario (.ics)', 'Export calendar (.ics)', 'Exporter le calendrier (.ics)', 'Kalender exportieren (.ics)', 'Esporta calendario (.ics)', 'Exportar calendário (.ics)');
  String get settingsExportIcsSub => _t('Vuelca tus turnos del año en un archivo .ics sin notas privadas', 'Export this year shifts to a standard .ics file (no private notes)', 'Exportez vos postes en fichier .ics standard', 'Exportiere deine Schichten als .ics-Datei', 'Esporta i turni in un file .ics standard', 'Exporte os turnos para um ficheiro .ics');
  String get settingsImportTitle => _t('Importar desde Google Calendar / Shifter', 'Import from Google Calendar / .ics', 'Importer Google Agenda / .ics', 'Aus Kalender / .ics importieren', 'Importa da Google Calendar / .ics', 'Importar do Google Calendar / .ics');
  String get settingsImportSub => _t('Trae tus turnos desde el calendario del móvil o archivo .ics · Incluye guía', 'Bring shifts from device calendar or .ics file · Includes guide', 'Importez depuis le téléphone ou un .ics · Guide inclus', 'Schichten vom Gerät oder .ics laden · Mit Anleitung', 'Importa dal telefono o da .ics · Guida inclusa', 'Importe do telemóvel ou .ics · Inclui guia');
  String get settingsPartnerTitle => _t('Modo Pareja (Archivo .shifto y QR)', 'Partner Mode (.shifto & QR)', 'Mode Couple (.shifto et QR)', 'Partnermodus (.shifto & QR)', 'Modalità Coppia (.shifto e QR)', 'Modo Casal (.shifto e QR)');
  String get settingsSharedFreeTitle => _t('¿Cuándo libramos juntos?', 'When are we off together?', 'Quand sommes-nous libres ensemble ?', 'Wann haben wir gemeinsam frei?', 'Quando siamo liberi insieme?', 'Quando folgamos juntos?');
  String get settingsBackupTitle => _t('Copia de seguridad local (.shiftobck)', 'Local backup (.shiftobck)', 'Sauvegarde locale (.shiftobck)', 'Lokales Backup (.shiftobck)', 'Backup locale (.shiftobck)', 'Cópia de segurança (.shiftobck)');
  String get settingsBackupSub => _t('Exporta o restaura tus turnos, festivos, cambios y notas', 'Export or restore shifts, holidays, swaps and notes', 'Exportez ou restaurez postes, fériés, échanges et notes', 'Schichten, Feiertage, Tausche & Notizen sichern', 'Esporta o ripristina turni, festivi, cambi e note', 'Exporte ou restaure turnos, feriados, trocas e notas');

  String get cancelBtn => _t('Cancelar', 'Cancel', 'Annuler', 'Abbrechen', 'Annulla', 'Cancelar');
  String get saveBtn => _t('Guardar', 'Save', 'Enregistrer', 'Speichern', 'Salva', 'Guardar');
  String get restoreBtn => _t('Restaurar', 'Restore', 'Restaurer', 'Wiederherstellen', 'Ripristina', 'Restaurar');
  String get undoLastPattern => _t('Deshacer último', 'Undo last', 'Annuler dernier', 'Rückgängig', 'Annulla ultimo', 'Desfazer último');
  String get clearRangeBtn => _t('Limpiar rango', 'Clear range', 'Effacer plage', 'Zeitraum leeren', 'Pulisci periodo', 'Limpar período');
  String get annualQuotaLabel => _t('Cupo anual (días, opcional)', 'Annual quota (days, optional)', 'Quota annuel (jours, optionnel)', 'Jahreskontingent (Tage, optional)', 'Quota annuale (giorni, opz.)', 'Limite anual (dias, opcional)');
  String get hideWatermarkLabel => _t('Quitar firma «Hecho con Shifto»', 'Remove "Made with Shifto" footer', 'Retirer la signature Shifto', 'Shifto-Fußzeile ausblenden', 'Rimuovi firma Shifto', 'Remover marca Shifto');
  String get proOnlyMsg => _t('Esta función está disponible en Versión Pro.', 'This feature is available in Pro Version.', 'Fonction réservée à la Version Pro.', 'Diese Funktion ist Teil der Pro-Version.', 'Funzione disponibile nella Versione Pro.', 'Funcionalidade disponível na Versão Pro.');
  String get confirmRestoreTitle => _t('¿Restaurar copia de seguridad?', 'Restore backup?', 'Restaurer la sauvegarde ?', 'Backup wiederherstellen?', 'Ripristinare il backup?', 'Restaurar cópia?');
  String get incomingPartnerTitle => _t('Cargar cuadrante de pareja', 'Load partner schedule', 'Charger le planning partenaire', 'Partnerplan laden', 'Carica turni partner', 'Carregar escala do par');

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
