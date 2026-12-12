import 'package:flutter_test/flutter_test.dart';
import 'package:treino_app/exercicios_removidos.dart';

void main() {
  test('corte enxuto: 116 excluidos, nenhum alvo tambem excluido', () {
    expect(kExerciciosRemovidos.length, 116);
    for (final alvo in kExerciciosRemovidos.values) {
      expect(kExerciciosRemovidos.containsKey(alvo), isFalse,
          reason: 'alvo $alvo tambem foi excluido');
    }
  });

  test('remapeia cargas/obs sem sobrescrever o equivalente', () {
    final m = remapearIdsRemovidos({
      'sit-up': '20',
      'crunch-on-bench': '15',
      'crunch-floor-female': '12',
      'supino-reto-barra': '80',
    });
    expect(m['sit-ups'], '20');
    expect(m['crunch-floor-female'], '12');
    expect(m['supino-reto-barra'], '80');
    expect(m.containsKey('sit-up'), isFalse);
    expect(m.containsKey('crunch-on-bench'), isFalse);
  });
}
