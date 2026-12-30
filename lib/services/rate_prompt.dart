import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Avaliação nativa do Google (In-App Review) com estratégia multi-janela
/// (2 → 10 → 20 ações) + gatilho na 7ª abertura + overlay de aquecimento
/// antes do cartão nativo. Cada janela dispara apenas uma vez; o Google
/// controla a cota e, se indisponível, abre a ficha na Play como fallback.
class RatePrompt {
  RatePrompt._();

  static final InAppReview _review = InAppReview.instance;

  static const _kCount = 'rate_positive_actions';
  static const _kOpens = 'rate_app_opens';
  static const _doneKeys = [
    'rate_done_w1',
    'rate_done_w2',
    'rate_done_w3',
    'rate_done_opens',
  ];
  static const _windows = [2, 10, 20];

  /// Chame após uma ação positiva (compartilhar/adicionar figurinha/favoritar).
  /// [context] opcional — com ele, mostra o overlay de aquecimento antes do
  /// cartão nativo, aumentando a conversão.
  static Future<void> registerPositiveAction({BuildContext? context}) async {
    final prefs = await SharedPreferences.getInstance();
    final n = (prefs.getInt(_kCount) ?? 0) + 1;
    await prefs.setInt(_kCount, n);
    for (var i = 0; i < _windows.length; i++) {
      if (n >= _windows[i] && !(prefs.getBool(_doneKeys[i]) ?? false)) {
        await prefs.setBool(_doneKeys[i], true);
        if (context != null && context.mounted) {
          final ok = await _showWarmUp(context);
          if (ok == true) await _request();
        } else {
          await _request();
        }
        return;
      }
    }
  }

  /// Verificar ao abrir o app — dispara na 7ª sessão (captura usuários passivos).
  static Future<void> checkOnOpen({BuildContext? context}) async {
    final prefs = await SharedPreferences.getInstance();
    final opens = (prefs.getInt(_kOpens) ?? 0) + 1;
    await prefs.setInt(_kOpens, opens);
    if (opens == 7 && !(prefs.getBool('rate_done_opens') ?? false)) {
      await prefs.setBool('rate_done_opens', true);
      if (context != null && context.mounted) {
        final ok = await _showWarmUp(context);
        if (ok == true) await _request();
      } else {
        await _request();
      }
    }
  }

  /// Botão manual "Avaliar" (aba Mais).
  static Future<void> openReview() => _request();

  static Future<bool?> _showWarmUp(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => const _WarmUpSheet(),
    );
  }

  static Future<void> _request() async {
    try {
      if (await _review.isAvailable()) {
        await _review.requestReview();
        return;
      }
    } catch (_) {}
    try {
      await _review.openStoreListing();
    } catch (_) {}
  }
}

class _WarmUpSheet extends StatelessWidget {
  const _WarmUpSheet();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, -4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: scheme.onSurface.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Icon(Icons.star_rounded, size: 40, color: Color(0xFFFFB300)),
          const SizedBox(height: 14),
          const Text(
            'Você está gostando?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Sua avaliação ajuda outras pessoas a descobrir o app. Leva só 5 segundos!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurface.withValues(alpha: 0.65),
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Agora não'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.star_rounded, size: 16),
                  label: const Text('Avaliar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
