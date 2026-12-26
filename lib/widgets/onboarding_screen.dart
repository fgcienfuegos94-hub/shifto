import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../theme/shifto_theme.dart';

enum OnboardingAction { startBlank, openPattern, importCalendar }

class OnboardingScreen extends StatefulWidget {
  final ShiftoPalette palette;
  final void Function(OnboardingAction action) onComplete;

  const OnboardingScreen({
    super.key,
    required this.palette,
    required this.onComplete,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  String _t(String lang, String es, String en, String fr, String de, String it, String pt) {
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final lang = AppStrings.of(context).lang;

    final skipLabel = _t(lang, 'Saltar', 'Skip', 'Passer', 'Überspringen', 'Salta', 'Saltar');
    final nextLabel = _t(lang, 'Siguiente', 'Next', 'Suivant', 'Weiter', 'Avanti', 'Seguinte');

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => widget.onComplete(OnboardingAction.startBlank),
                child: Text(skipLabel, style: TextStyle(color: p.muted, fontWeight: FontWeight.w700)),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _buildSlide(
                    p: p,
                    badgeColors: const [Color(0xFFE5A93B), Color(0xFFD96B52), Color(0xFF4A6FA5)],
                    icon: Icons.calendar_month_outlined,
                    title: _t(
                      lang,
                      'Tu cuadrante de turnos,\nsin ruido',
                      'Your shift calendar,\nwithout clutter',
                      'Votre planning de postes,\nsans surcharge',
                      'Dein Schichtplan,\nklar und aufgeräumt',
                      'Il tuo calendario turni,\nsenza distrazioni',
                      'A tua escala de turnos,\nsem ruído',
                    ),
                    body: _t(
                      lang,
                      '100 % offline, sin cuentas, sin servidores y sin anuncios. Tus turnos y notas privadas se quedan únicamente en tu teléfono.',
                      '100% offline, no accounts, no servers and no ads. Your shifts and private notes stay strictly on your phone.',
                      '100 % hors ligne, sans compte ni publicité. Vos postes et notes privées restent uniquement sur votre téléphone.',
                      '100 % offline, ohne Konto, ohne Server und ohne Werbung. Deine Schichten und Notizen bleiben nur auf deinem Gerät.',
                      '100% offline, senza account, server o pubblicità. Turni e note private restano solo sul tuo telefono.',
                      '100% offline, sem contas, sem servidores e sem anúncios. Turnos e notas privadas ficam apenas no telemóvel.',
                    ),
                  ),
                  _buildSlide(
                    p: p,
                    badgeColors: const [Color(0xFF5C8D73), Color(0xFFE5A93B), Color(0xFF4A6FA5)],
                    icon: Icons.touch_app_outlined,
                    title: _t(
                      lang,
                      'Pinta meses enteros\nen segundos',
                      'Fill whole months\nin seconds',
                      'Remplissez des mois\nen quelques secondes',
                      'Ganze Monate\nin Sekunden planen',
                      'Compila interi mesi\nin pochi secondi',
                      'Preenche meses inteiros\nem segundos',
                    ),
                    body: _t(
                      lang,
                      'Desliza el dedo para pintar, aplica ciclos repetitivos, programa alarmas nativas y controla horas extra, cupo de vacaciones y cambios ⇄.',
                      'Swipe to paint shifts, apply repeating cycles, set native phone alarms, and track overtime, annual leave quotas and shift swaps ⇄.',
                      'Glissez pour peindre, appliquez vos cycles, créez des alarmes natives et suivez heures sup. et échanges ⇄.',
                      'Wische zum Malen, nutze Schichtzyklen, stelle echte Wecker und behalte Überstunden, Urlaub und Tausche ⇄ im Blick.',
                      'Trascina per dipingere, applica cicli lunghi, imposta sveglie native e gestisci straordinari, ferie e cambi ⇄.',
                      'Arrasta para pintar, aplica ciclos longos, cria alarmes nativos e controla horas extra, férias e trocas ⇄.',
                    ),
                  ),
                  _buildActionSlide(p, lang),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Row(
                children: [
                  Row(
                    children: List.generate(3, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active ? p.navIndicator : p.gridLine,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  if (_page < 2)
                    FilledButton(
                      onPressed: () => _controller.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.ink,
                        foregroundColor: p.surface,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                      ),
                      child: Text(nextLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlide({
    required ShiftoPalette p,
    required List<Color> badgeColors,
    required IconData icon,
    required String title,
    required String body,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.gridLine, width: 1.2),
            ),
            child: Icon(icon, size: 34, color: p.ink),
          ),
          const SizedBox(height: 18),
          Row(
            children: badgeColors
                .map((c) => Container(
                      width: 24,
                      height: 6,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
                    ))
                .toList(),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.15, color: p.ink),
          ),
          const SizedBox(height: 14),
          Text(
            body,
            style: TextStyle(fontSize: 15, height: 1.5, color: p.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildActionSlide(ShiftoPalette p, String lang) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t(
              lang,
              '¿Cómo quieres\nempezar hoy?',
              'How would you like\nto start today?',
              'Comment voulez-vous\ncommencer ?',
              'Wie möchtest du\nstarten?',
              'Come vuoi\niniziare oggi?',
              'Como queres\ncomeçar hoje?',
            ),
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.15, color: p.ink),
          ),
          const SizedBox(height: 22),
          _actionTile(
            p: p,
            icon: Icons.download_outlined,
            accent: const Color(0xFF4A6FA5),
            title: _t(lang, 'Importar de Google Calendar / .ics', 'Import from Google Calendar / .ics', 'Importer Google Agenda / .ics', 'Aus Kalender / .ics importieren', 'Importa da Google Calendar / .ics', 'Importar do Google Calendar / .ics'),
            sub: _t(lang, 'Trae tus turnos actuales en modo solo lectura', 'Bring your current shifts in read-only mode', 'Importez vos postes en lecture seule', 'Aktuelle Schichten sicher importieren', 'Porta i tuoi turni in sola lettura', 'Traz os teus turnos em modo só leitura'),
            onTap: () => widget.onComplete(OnboardingAction.importCalendar),
          ),
          const SizedBox(height: 10),
          _actionTile(
            p: p,
            icon: Icons.repeat,
            accent: const Color(0xFFE5A93B),
            title: _t(lang, 'Aplicar mi ciclo o patrón', 'Apply my shift pattern', 'Appliquer mon roulement', 'Mein Schichtmuster anwenden', 'Applica il mio ciclo', 'Aplicar o meu ciclo'),
            sub: _t(lang, 'Rellena 1, 3, 6 o 12 meses automáticamente', 'Fill 1, 3, 6 or 12 months automatically', 'Remplissez 1 à 12 mois automatiquement', '1 bis 12 Monate automatisch füllen', 'Compila da 1 a 12 mesi in automatico', 'Preenche de 1 a 12 meses num toque'),
            onTap: () => widget.onComplete(OnboardingAction.openPattern),
          ),
          const SizedBox(height: 10),
          _actionTile(
            p: p,
            icon: Icons.brush_outlined,
            accent: const Color(0xFFD96B52),
            title: _t(lang, 'Empezar a pintar mi mes', 'Start painting my month', 'Commencer à peindre', 'Direkt loslegen', 'Inizia a dipingere il mese', 'Começar a pintar o mês'),
            sub: _t(lang, 'Abre el calendario limpio ahora mismo', 'Open the clean calendar right away', 'Ouvrir le calendrier immédiatement', 'Direkt zum Kalender wechseln', 'Apri subito il calendario', 'Abrir o calendário agora mesmo'),
            onTap: () => widget.onComplete(OnboardingAction.startBlank),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required ShiftoPalette p,
    required IconData icon,
    required Color accent,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.gridLine),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: accent.withAlpha(36),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.ink)),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(fontSize: 12, color: p.muted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: p.muted),
          ],
        ),
      ),
    );
  }
}
