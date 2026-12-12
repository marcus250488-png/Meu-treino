import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:treino_app/banco_migracao.dart';

void main() {
  group('codificar/decodificar mantém o valor idêntico', () {
    test('string, int, double, bool e lista', () {
      for (final v in <Object>[
        '{"a":1}',
        '',
        2500,
        0,
        98.5,
        true,
        false,
        ['2026-12-01', '2026-12-02'],
        <String>[],
      ]) {
        final (tipo, texto) = codificarValor(v);
        expect(decodificarValor(tipo, texto), equals(v), reason: '$v');
      }
    });

    test('double inteiro não vira int (meta_peso 98.0)', () {
      final (tipo, texto) = codificarValor(98.0);
      final volta = decodificarValor(tipo, texto);
      expect(volta, isA<double>());
      expect(volta, 98.0);
    });
  });

  group('planejarMigracao', () {
    test('dados da conta logada e sem login, ignorando preferências', () {
      final sessoes = jsonEncode([
        {'data': '2026-12-10', 'completo': true},
      ]);
      final prefs = <String, Object?>{
        // Conta logada (prefixo u_<uid>_)
        'u_abc123_plano': '[{"dia":"seg"}]',
        'u_abc123_sessoes': sessoes,
        'u_abc123_feitos': ['2026-12-10'],
        'u_abc123_meta_agua': 2500,
        'u_abc123_meta_peso': 98.0,
        'u_abc123_refeicoes_concluidas': '{"2026-12-10":["cafe"]}',
        // Sem login (sem prefixo)
        'plano': '[]',
        'avaliacoes': '[{"peso":102.5}]',
        // Preferências/tokens: NÃO migram
        'g_uid': 'abc123',
        'g_email': 'alguem@exemplo.com',
        'pulou_login': true,
        'u_abc123_manter_tela': true,
        'nt_agua': true,
        'spotify_access_token': 'segredo',
        'perm_pedidas': true,
        'cardio_ativo_v1': '{}',
        'legado_migrado': true,
      };

      final regs = planejarMigracao(prefs);
      final porChave = {for (final r in regs) '${r.conta}/${r.chave}': r};

      expect(regs.length, 8);
      expect(porChave['abc123/sessoes']!.valor, sessoes);
      expect(porChave['abc123/meta_agua']!.tipo, 'i');
      expect(porChave['abc123/meta_peso']!.tipo, 'd');
      expect(
        decodificarValor(
            porChave['abc123/feitos']!.tipo, porChave['abc123/feitos']!.valor),
        ['2026-12-10'],
      );
      expect(porChave['/plano']!.valor, '[]');
      expect(porChave['/avaliacoes'], isNotNull);
      // Nada de preferência/token no plano
      expect(porChave.keys.any((k) => k.contains('spotify')), isFalse);
      expect(porChave.keys.any((k) => k.contains('manter_tela')), isFalse);
      expect(porChave.keys.any((k) => k.contains('g_uid')), isFalse);
    });

    test('uid com chave de dado com sublinhados separa certo', () {
      final regs = planejarMigracao({
        'u_XyZ9_refeicoes_concluidas': '{}',
        'u_XyZ9_inicio_plano': '2026-12-01T00:00:00.000',
      });
      expect(regs.map((r) => r.conta).toSet(), {'XyZ9'});
      expect(regs.map((r) => r.chave).toSet(),
          {'refeicoes_concluidas', 'inicio_plano'});
    });

    test('prefs vazio ou só preferências gera plano vazio', () {
      expect(planejarMigracao({}), isEmpty);
      expect(planejarMigracao({'pulou_login': false}), isEmpty);
    });

    test('ida e volta completa: prefs -> registros -> valores iguais', () {
      final prefs = <String, Object?>{
        'u_u1_diario': '{"2026-12-10":{"cafe":[]}}',
        'u_u1_descanso': 75,
        'u_u1_feitos': ['a', 'b'],
        'agua': '{"2026-12-10":500}',
      };
      for (final r in planejarMigracao(prefs)) {
        final original = r.conta.isEmpty
            ? prefs[r.chave]
            : prefs['u_${r.conta}_${r.chave}'];
        expect(decodificarValor(r.tipo, r.valor), equals(original));
      }
    });
  });
}
