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

import 'banco_migracao.dart';
export 'banco_migracao.dart';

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
