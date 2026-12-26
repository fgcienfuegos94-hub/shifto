import 'package:flutter/material.dart';
import '../data/billing_service.dart';
import '../l10n/app_strings.dart';
import '../theme/shifto_theme.dart';

class ProPaywallSheet extends StatelessWidget {
  final ShiftoPalette palette;

  const ProPaywallSheet({super.key, required this.palette});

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
  Widget build(BuildContext context) {
    final p = palette;
    final lang = AppStrings.of(context).lang;

    return ListenableBuilder(
      listenable: BillingService.instance,
      builder: (context, _) {
        final billing = BillingService.instance;
        if (billing.isPurchased) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (Navigator.canPop(context)) Navigator.pop(context, true);
          });
        }

        return Container(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.of(context).padding.bottom + 20),
          decoration: BoxDecoration(
            color: p.bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: p.gridLine)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(color: p.gridLine, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5A93B).withAlpha(40),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE5A93B)),
                      ),
                      child: const Text(
                        'SHIFTO PRO',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.0, color: Color(0xFFE5A93B)),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close, color: p.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _t(
                    lang,
                    'Pago único. Tuyo para siempre.',
                    'One-time purchase. Yours forever.',
                    'Paiement unique. À vie.',
                    'Einmalzahlung. Für immer deins.',
                    'Acquisto unico. Tuo per sempre.',
                    'Pagamento único. Teu para sempre.',
                  ),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  _t(
                    lang,
                    'Sin suscripciones, sin anuncios y 100 % privado.',
                    'No subscriptions, no ads, and 100% private.',
                    'Sans abonnement, sans pub et 100 % privé.',
                    'Kein Abo, keine Werbung und 100 % privat.',
                    'Nessun abbonamento, niente pubblicità, 100% privato.',
                    'Sem subscrições, sem anúncios e 100% privado.',
                  ),
                  style: TextStyle(fontSize: 13, color: p.muted),
                ),
                const SizedBox(height: 16),
                _benefit(p, Icons.people_outline, _t(lang, 'Modo Pareja + «¿Cuándo libramos juntos?»', 'Partner Mode + "When are we off together?"', 'Mode Couple + Jours libres en commun', 'Partnermodus + Gemeinsame freie Tage', 'Modalità Coppia + Liberi insieme', 'Modo Casal + Folgas em comum')),
                _benefit(p, Icons.palette_outlined, _t(lang, '6 estilos visuales extra (incluido Neón con brillo)', '6 extra visual styles (including glowing Neon)', '6 styles visuels extra (dont Néon)', '6 extra Design-Stile (inkl. Neon)', '6 stili visivi extra (incluso Neon)', '6 estilos visuais extra (incl. Néon)')),
                _benefit(p, Icons.widgets_outlined, _t(lang, 'Widget mensual 4×4 en pantalla de inicio', 'Monthly 4×4 home screen widget', 'Widget mensuel 4×4 sur l’écran d’accueil', 'Monats-Widget 4×4 für den Startbildschirm', 'Widget mensile 4×4 sulla home', 'Widget mensal 4×4 no ecrã inicial')),
                _benefit(p, Icons.upload_file_outlined, _t(lang, 'Exportar calendario .ics y tarjeta PNG sin firma', 'Export .ics calendar & watermark-free PNG card', 'Export .ics et carte PNG sans signature', '.ics-Export & PNG-Karte ohne Fußzeile', 'Esportazione .ics e PNG senza firma', 'Exportar .ics e imagem PNG sem marca')),
                if (billing.statusMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD96B52).withAlpha(28),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFD96B52)),
                    ),
                    child: Text(billing.statusMessage!, style: TextStyle(fontSize: 12, color: p.ink)),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: billing.busy ? null : () => BillingService.instance.buyPro(),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.ink,
                      foregroundColor: p.surface,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    child: billing.busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: p.surface),
                          )
                        : Text(
                            '${_t(lang, 'Desbloquear Shifto Pro', 'Unlock Shifto Pro', 'Débloquer Shifto Pro', 'Shifto Pro freischalten', 'Sblocca Shifto Pro', 'Desbloquear Shifto Pro')} · ${billing.priceLabel}',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: billing.busy ? null : () => BillingService.instance.restorePurchases(),
                    child: Text(
                      _t(lang, 'Restaurar compra anterior', 'Restore previous purchase', 'Restaurer un achat', 'Kauf wiederherstellen', 'Ripristina acquisto', 'Restaurar compra anterior'),
                      style: TextStyle(color: p.muted, fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _benefit(ShiftoPalette p, IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 19, color: const Color(0xFFE5A93B)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.ink)),
          ),
        ],
      ),
    );
  }
}
