import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Avaliacao nativa do Google (In-App Review) com estrategia multi-janela
/// (3, 10, 25 acoes). Cada janela dispara apenas uma vez. O Google controla
/// a cota; se indisponivel, abre a ficha na Play como fallback.
class RatePrompt {
  RatePrompt._();

  static final InAppReview _review = InAppReview.instance;

  static const String _kCount = 'rate_positive_actions';
  static const _doneKeys = ['rate_done_w1', 'rate_done_w2', 'rate_done_w3'];
  static const _windows = [3, 10, 25];

  /// Chame apos uma acao positiva (compartilhar/favoritar/salvar).
  static Future<void> registerPositiveAction() async {
    final prefs = await SharedPreferences.getInstance();
    final n = (prefs.getInt(_kCount) ?? 0) + 1;
    await prefs.setInt(_kCount, n);
    for (var i = 0; i < _windows.length; i++) {
      if (n >= _windows[i] && !(prefs.getBool(_doneKeys[i]) ?? false)) {
        await prefs.setBool(_doneKeys[i], true);
        await _request();
        return;
      }
    }
  }

  /// Botao manual "Avaliar" (aba Mais).
  static Future<void> openReview() => _request();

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