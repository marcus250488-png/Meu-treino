import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:treino_app/sync_util.dart';

void main() {
  test('compressão ida e volta mantém os dados e reduz o tamanho', () {
    final m = <String, dynamic>{
      'sessoes': List.generate(500, (i) => 'treino de peito numero $i'),
      'meta_agua': 2500,
    };
    final z = comprimirJson(m);
    expect(descomprimirJson(z), equals(m));
    expect(z.length, lessThan(jsonEncode(m).length));
  });

  test('impressão ignora hora, passos e xp, mas detecta mudança real', () {
    final a = <String, dynamic>{
      'agua': '{}', 'passos': '1', 'xp': '1', 'atualizado_em': 'x'};
    final b = Map<String, dynamic>.from(a)
      ..['passos'] = '999'
      ..['xp'] = '50'
      ..['atualizado_em'] = 'y';
    expect(impressaoDados(a), impressaoDados(b));
    final c = Map<String, dynamic>.from(a)..['agua'] = '{"d":250}';
    expect(impressaoDados(a), isNot(impressaoDados(c)));
  });

  test('pacote realista da nuvem ida e volta sem perder nada', () {
    final m = <String, dynamic>{
      'atualizado_em': '2026-12-12T09:00:00.000',
      'plano': '[{"nome":"Segunda","weekday":1,"itens":[]}]',
      'sessoes': '[{"data":"2026-12-11","dia":"Quinta","seg":3600}]',
      'meta_peso': 98.0,
      'agua': '{"2026-12-12":1500}',
    };
    final volta = descomprimirJson(comprimirJson(m));
    expect(volta, equals(m));
    expect(volta['meta_peso'], isA<double>());
  });

  test('impressão muda quando o plano muda, não quando só o carimbo muda', () {
    final a = <String, dynamic>{'plano': '[]', 'atualizado_em': 't1'};
    final b = <String, dynamic>{'plano': '[]', 'atualizado_em': 't2'};
    final c = <String, dynamic>{'plano': '[1]', 'atualizado_em': 't1'};
    expect(impressaoDados(a), impressaoDados(b));
    expect(impressaoDados(a), isNot(impressaoDados(c)));
  });
}
