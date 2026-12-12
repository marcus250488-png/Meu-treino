import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Banco local SQLite do Meu Treino.
///
/// Escolha: sqflite (e não Drift) porque não exige geração de código
/// (build_runner) no CI — menos uma peça para quebrar o build — e a
/// estrutura de dados do app já é um mapa chave -> valor por conta
/// (o mesmo formato que vai para a nuvem), que cabe numa tabela simples.
///
/// Tabela `dados`: uma linha por (conta, chave). `conta` é o uid do Google
/// ou '' para os dados sem login. `tipo` guarda o tipo original do
/// SharedPreferences (s=String, i=int, d=double, b=bool, l=lista de String)
/// para a volta ser idêntica ao que estava lá.
///
/// Segurança da migração:
/// - Na primeira abertura, tudo que é dado do usuário no SharedPreferences
///   é copiado para cá e conferido (contagem + leitura de volta).
/// - O SharedPreferences NÃO é apagado: continua como cópia de segurança
///   (e recebendo escrita dupla), então sempre há para onde voltar.
/// - Se o banco não abrir por qualquer motivo, [pronto] fica false e o app
///   segue usando só o SharedPreferences, como antes.

/// Chaves que são DADOS do usuário (migram para o banco).
/// Preferências simples (tema de tela, notificações, tokens do Spotify,
/// flags de permissão) ficam de propósito no SharedPreferences.
const Set<String> kChavesDados = {
  'plano',
  'custom',
  'feitos',
  'inicio_plano',
  'descanso',
  'meta_agua',
  'meta_peso',
  'sessoes',
  'sono',
  'prontidao',
  'avaliacoes',
  'agua',
  'obs',
  'cargas',
  'ex_over',
  'alim_over',
  'alim_custom',
  'perfil',
  'diario',
  'cardapio',
  'refeicoes_concluidas',
  'passos',
  'passos_meta',
  'xp',
  'ajustes',
  'semanas_plano',
  'nivel_treino',
  'run_salvo',
  'sync_imp',
  'sync_ts',
};

/// Um registro pronto para gravar no banco.
class RegistroBanco {
  final String conta;
  final String chave;
  final String tipo;
  final String? valor;
  const RegistroBanco(this.conta, this.chave, this.tipo, this.valor);

  @override
  bool operator ==(Object other) =>
      other is RegistroBanco &&
      conta == other.conta &&
      chave == other.chave &&
      tipo == other.tipo &&
      valor == other.valor;

  @override
  int get hashCode => Object.hash(conta, chave, tipo, valor);

  @override
  String toString() => 'RegistroBanco($conta, $chave, $tipo, $valor)';
}

/// Codifica um valor do SharedPreferences para (tipo, texto).
(String, String?) codificarValor(Object? v) {
  if (v is String) return ('s', v);
  if (v is int) return ('i', '$v');
  if (v is double) return ('d', '$v');
  if (v is bool) return ('b', v ? '1' : '0');
  if (v is List) return ('l', jsonEncode(v.map((e) => '$e').toList()));
  return ('s', v == null ? null : '$v');
}

/// Decodifica (tipo, texto) de volta ao valor original.
Object? decodificarValor(String tipo, String? valor) {
  if (valor == null) return null;
  switch (tipo) {
    case 'i':
      return int.tryParse(valor);
    case 'd':
      return double.tryParse(valor);
    case 'b':
      return valor == '1';
    case 'l':
      try {
        return (jsonDecode(valor) as List).map((e) => '$e').toList();
      } catch (_) {
        return <String>[];
      }
    default:
      return valor;
  }
}

/// Planeja a migração a partir do conteúdo bruto do SharedPreferences.
///
/// Chaves com prefixo `u_<uid>_<chave>` pertencem à conta <uid>; chaves de
/// dado sem prefixo pertencem à conta '' (sem login). Qualquer outra chave
/// (preferência, token, flag) é ignorada e fica onde está.
List<RegistroBanco> planejarMigracao(Map<String, Object?> prefs) {
  final regs = <RegistroBanco>[];
  for (final e in prefs.entries) {
    if (e.value == null) continue;
    var conta = '';
    var chave = e.key;
    if (chave.startsWith('u_')) {
      final resto = chave.substring(2);
      // O uid do Firebase não tem '_'; a chave de dado pode ter.
      final corte = resto.indexOf('_');
      if (corte <= 0) continue;
      conta = resto.substring(0, corte);
      chave = resto.substring(corte + 1);
    }
    if (!kChavesDados.contains(chave)) continue;
    final (tipo, valor) = codificarValor(e.value);
    regs.add(RegistroBanco(conta, chave, tipo, valor));
  }
  regs.sort((a, b) =>
      '${a.conta}/${a.chave}'.compareTo('${b.conta}/${b.chave}'));
  return regs;
}

class BancoLocal {
  Database? _db;

  /// Cache em memória: conta -> chave -> valor já decodificado.
  /// As leituras do app são síncronas (como eram no SharedPreferences).
  final Map<String, Map<String, Object?>> _cache = {};

  bool get pronto => _db != null;

  bool tem(String conta, String chave) =>
      _cache[conta]?.containsKey(chave) ?? false;

  Object? ler(String conta, String chave) => _cache[conta]?[chave];

  /// Abre o banco, migra o SharedPreferences se for a primeira vez e
  /// carrega tudo para o cache. Qualquer falha deixa [pronto] false e o
  /// app continua só no SharedPreferences (nada se perde).
  Future<void> abrirEMigrar(SharedPreferences prefs) async {
    try {
      final dir = await getDatabasesPath();
      _db = await openDatabase(
        '$dir/meu_treino.db',
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE dados(
              conta TEXT NOT NULL,
              chave TEXT NOT NULL,
              tipo TEXT NOT NULL,
              valor TEXT,
              atualizado_em TEXT,
              PRIMARY KEY(conta, chave)
            )''');
          await db.execute('''
            CREATE TABLE meta(
              chave TEXT PRIMARY KEY,
              valor TEXT
            )''');
        },
      );
      await _migrarSePreciso(prefs);
      await _carregarCache();
    } catch (_) {
      _db = null;
      _cache.clear();
    }
  }

  Future<void> _migrarSePreciso(SharedPreferences prefs) async {
    final db = _db!;
    final ja = await db.query('meta',
        where: 'chave = ?', whereArgs: ['migrado_v1'], limit: 1);
    if (ja.isNotEmpty) return;

    final bruto = <String, Object?>{
      for (final k in prefs.getKeys()) k: prefs.get(k),
    };
    final regs = planejarMigracao(bruto);

    await db.transaction((txn) async {
      final lote = txn.batch();
      for (final r in regs) {
        lote.insert(
          'dados',
          {
            'conta': r.conta,
            'chave': r.chave,
            'tipo': r.tipo,
            'valor': r.valor,
            'atualizado_em': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await lote.commit(noResult: true);
    });

    // Conferência: relê o banco e compara com o planejado. Se algo não
    // bater, não marca como migrado (tenta de novo na próxima abertura)
    // e o app segue lendo do SharedPreferences.
    final linhas = await db.query('dados');
    final gravados = <String, RegistroBanco>{
      for (final l in linhas)
        '${l['conta']}/${l['chave']}': RegistroBanco(
          l['conta'] as String,
          l['chave'] as String,
          l['tipo'] as String,
          l['valor'] as String?,
        ),
    };
    for (final r in regs) {
      if (gravados['${r.conta}/${r.chave}'] != r) {
        throw StateError('Migração não conferiu em ${r.conta}/${r.chave}');
      }
    }

    await db.insert(
      'meta',
      {'chave': 'migrado_v1', 'valor': DateTime.now().toIso8601String()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    // Marca também no SharedPreferences (sem apagar nada dele).
    await prefs.setBool('banco_migrado_v1', true);
  }

  Future<void> _carregarCache() async {
    final linhas = await _db!.query('dados');
    _cache.clear();
    for (final l in linhas) {
      final conta = l['conta'] as String;
      (_cache[conta] ??= {})[l['chave'] as String] =
          decodificarValor(l['tipo'] as String, l['valor'] as String?);
    }
  }

  /// Grava (ou apaga, se [valor] for null) uma chave da conta.
  /// Atualiza o cache na hora; a escrita no SQLite é aguardada por quem
  /// chama, mas uma falha aqui nunca derruba o app (o SharedPreferences
  /// continua recebendo a mesma escrita como cópia de segurança).
  Future<void> gravar(String conta, String chave, Object? valor) async {
    if (valor == null) {
      _cache[conta]?.remove(chave);
    } else {
      (_cache[conta] ??= {})[chave] = valor;
    }
    final db = _db;
    if (db == null) return;
    try {
      if (valor == null) {
        await db.delete('dados',
            where: 'conta = ? AND chave = ?', whereArgs: [conta, chave]);
      } else {
        final (tipo, texto) = codificarValor(valor);
        await db.insert(
          'dados',
          {
            'conta': conta,
            'chave': chave,
            'tipo': tipo,
            'valor': texto,
            'atualizado_em': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    } catch (_) {
      // Banco indisponível: o SharedPreferences segura os dados.
    }
  }

  /// Apaga todos os dados de uma conta (exclusão de conta).
  Future<void> apagarConta(String conta) async {
    _cache.remove(conta);
    final db = _db;
    if (db == null) return;
    try {
      await db.delete('dados', where: 'conta = ?', whereArgs: [conta]);
    } catch (_) {}
  }
}
