import 'dart:convert';

/// Parte pura da migração SharedPreferences -> SQLite (sem plugin),
/// separada para ser testável isolada. Ver banco_local.dart.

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

