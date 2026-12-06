import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'spotify_config.dart';

/// Estado do player do Spotify na tela de execução do treino.
enum SpotifyEstado {
  /// Client ID ainda não configurado em [SpotifyConfig].
  naoConfigurado,

  /// Configurado, mas ainda sem conexão com o app do Spotify.
  desconectado,

  /// Tentando conectar.
  conectando,

  /// Conectado ao Spotify: dá para tocar, pausar e pular faixas.
  conectado,

  /// Spotify indisponível (sem login, sem Premium, sem dispositivo ativo,
  /// erro de conexão).
  indisponivel,
}

/// Serviço do player do Spotify, pela Web API oficial
/// (https://api.spotify.com/v1).
///
/// A reprodução acontece no aparelho do Spotify do usuário: ao conectar,
/// o serviço procura o celular na lista de aparelhos (GET
/// /v1/me/player/devices) e manda o play direto para ele, para a música
/// começar sem precisar dar play no app do Spotify antes. Sem aparelho
/// disponível, o player fica indisponível. O Meu Treino funciona como
/// controle remoto (tocar, pausar, pular, escolher playlist). A
/// autenticação usa Authorization Code com PKCE: o login abre no
/// navegador uma única vez e o refresh token fica guardado para as
/// próximas sessões. Nenhum Client Secret é usado nem guardado.
///
/// Não há dependência nativa: o pacote spotify_sdk foi removido porque
/// exigia o módulo `:spotify-app-remote` (.aar baixado à parte), que
/// quebrava o build no CI. Nenhum erro aqui pode quebrar o treino:
/// qualquer falha só deixa o player no estado
/// [SpotifyEstado.indisponivel].
class SpotifyService extends ChangeNotifier {
  SpotifyService() {
    estado = SpotifyConfig.configurado
        ? SpotifyEstado.desconectado
        : SpotifyEstado.naoConfigurado;
    _carregarSalvo();
  }

  static const _chavePlaylist = 'spotify_playlist_uri';
  static const _chaveAccessToken = 'spotify_access_token';
  static const _chaveRefreshToken = 'spotify_refresh_token';
  static const _chaveExpiracao = 'spotify_token_expiracao_ms';

  static const _escopos =
      'user-read-playback-state user-modify-playback-state '
      'user-read-currently-playing';

  SpotifyEstado estado = SpotifyEstado.desconectado;
  String? musica;
  String? artista;
  bool tocando = false;

  /// URI da playlist de treino escolhida (ex.: `spotify:playlist:...`).
  String? playlistUri;

  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiraEm;
  Timer? _poll;
  bool _autenticando = false;

  /// Id do aparelho do Spotify escolhido para tocar (o celular do
  /// usuário). Resolvido ao conectar; limpo quando um play falha, para
  /// a próxima tentativa buscar a lista de novo.
  String? _deviceId;

  bool get configurado => SpotifyConfig.configurado;
  bool get conectado => estado == SpotifyEstado.conectado;

  Future<void> _carregarSalvo() async {
    try {
      final p = await SharedPreferences.getInstance();
      playlistUri = p.getString(_chavePlaylist);
      _accessToken = p.getString(_chaveAccessToken);
      _refreshToken = p.getString(_chaveRefreshToken);
      final exp = p.getInt(_chaveExpiracao);
      if (exp != null) {
        _expiraEm = DateTime.fromMillisecondsSinceEpoch(exp);
      }
      notifyListeners();
    } catch (_) {
      // Sem acesso ao armazenamento: segue sem playlist nem tokens salvos.
    }
  }

  Future<void> _salvarTokens() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (_accessToken != null) {
        await p.setString(_chaveAccessToken, _accessToken!);
      }
      if (_refreshToken != null) {
        await p.setString(_chaveRefreshToken, _refreshToken!);
      }
      if (_expiraEm != null) {
        await p.setInt(_chaveExpiracao, _expiraEm!.millisecondsSinceEpoch);
      }
    } catch (_) {
      // Sem acesso ao armazenamento: os tokens valem só nesta sessão.
    }
  }

  static String _gerarVerifier() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final r = Random.secure();
    return List.generate(64, (_) => chars[r.nextInt(chars.length)]).join();
  }

  static String _challenge(String verifier) {
    final hash = sha256.convert(utf8.encode(verifier)).bytes;
    return base64Url.encode(hash).replaceAll('=', '');
  }

  /// Troca um código de autorização (ou um refresh token) por tokens.
  /// Retorna true em caso de sucesso e guarda os tokens recebidos.
  Future<bool> _trocarToken(Map<String, String> corpo) async {
    try {
      final r = await http
          .post(
            Uri.https('accounts.spotify.com', '/api/token'),
            headers: {'Content-Type': 'application/x-www-form-urlencoded'},
            body: corpo,
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return false;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final access = j['access_token'] as String?;
      if (access == null || access.isEmpty) return false;
      _accessToken = access;
      final refresh = j['refresh_token'] as String?;
      if (refresh != null && refresh.isNotEmpty) _refreshToken = refresh;
      final expiraEmSeg = j['expires_in'] as num?;
      _expiraEm = expiraEmSeg == null
          ? DateTime.now().add(const Duration(minutes: 55))
          : DateTime.now().add(Duration(seconds: expiraEmSeg.toInt()));
      await _salvarTokens();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Abre o login do Spotify no navegador e troca o código recebido por
  /// tokens (Authorization Code com PKCE; não usa Client Secret).
  Future<bool> _autenticar() async {
    if (_autenticando) return false;
    _autenticando = true;
    try {
      final verifier = _gerarVerifier();
      final url = Uri.https('accounts.spotify.com', '/authorize', {
        'client_id': SpotifyConfig.clientId,
        'response_type': 'code',
        'redirect_uri': SpotifyConfig.redirectUrl,
        'scope': _escopos,
        'code_challenge_method': 'S256',
        'code_challenge': _challenge(verifier),
      });
      final resultado = await FlutterWebAuth2.authenticate(
        url: url.toString(),
        callbackUrlScheme: 'treinoapp',
      );
      final uri = Uri.parse(resultado);
      if (uri.queryParameters['error'] != null) return false;
      final code = uri.queryParameters['code'];
      if (code == null || code.isEmpty) return false;
      return _trocarToken({
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': SpotifyConfig.redirectUrl,
        'client_id': SpotifyConfig.clientId,
        'code_verifier': verifier,
      });
    } catch (_) {
      return false;
    } finally {
      _autenticando = false;
    }
  }

  /// Devolve um access token válido, renovando com o refresh token quando
  /// precisar. Retorna null quando não há como autenticar sem login.
  Future<String?> _tokenValido() async {
    if (_accessToken != null &&
        _expiraEm != null &&
        DateTime.now().isBefore(
            _expiraEm!.subtract(const Duration(seconds: 60)))) {
      return _accessToken;
    }
    if (_refreshToken != null && _refreshToken!.isNotEmpty) {
      final ok = await _trocarToken({
        'grant_type': 'refresh_token',
        'refresh_token': _refreshToken!,
        'client_id': SpotifyConfig.clientId,
      });
      if (ok) return _accessToken;
    }
    return null;
  }

  /// Chama um endpoint do player da Web API. Renova o token uma vez
  /// quando recebe 401. Retorna a resposta ou null em erro de rede.
  Future<http.Response?> _chamarPlayer({
    required String metodo,
    required String caminho,
    Map<String, String>? query,
    Map<String, dynamic>? corpo,
  }) async {
    var token = await _tokenValido();
    if (token == null) return null;
    http.Response r;
    try {
      r = await _enviar(metodo, caminho, token, query, corpo);
    } catch (_) {
      return null;
    }
    if (r.statusCode == 401) {
      final renovou = await _trocarToken({
        'grant_type': 'refresh_token',
        'refresh_token': _refreshToken ?? '',
        'client_id': SpotifyConfig.clientId,
      });
      if (!renovou) return r;
      token = _accessToken;
      if (token == null) return r;
      try {
        r = await _enviar(metodo, caminho, token, query, corpo);
      } catch (_) {
        return null;
      }
    }
    return r;
  }

  Future<http.Response> _enviar(String metodo, String caminho, String token,
      Map<String, String>? query, Map<String, dynamic>? corpo) {
    final uri = Uri.https('api.spotify.com', '/v1$caminho', query);
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    final body = corpo == null ? null : jsonEncode(corpo);
    switch (metodo) {
      case 'PUT':
        return http.put(uri, headers: headers, body: body);
      case 'POST':
        return http.post(uri, headers: headers, body: body);
      case 'GET':
      default:
        return http.get(uri, headers: headers);
    }
  }

  void _iniciarPoll() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      _atualizarEstadoPlayer();
    });
  }

  void _pararPoll() {
    _poll?.cancel();
    _poll = null;
  }

  /// Lê o estado atual da reprodução (faixa, artista, tocando).
  /// 204 significa que não há nada tocando no momento.
  Future<void> _atualizarEstadoPlayer() async {
    if (!conectado) return;
    final r = await _chamarPlayer(metodo: 'GET', caminho: '/me/player');
    if (r == null) return;
    if (r.statusCode == 204) {
      if (musica != null || artista != null || tocando) {
        musica = null;
        artista = null;
        tocando = false;
        notifyListeners();
      }
      return;
    }
    if (r.statusCode != 200) return;
    try {
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final item = j['item'] as Map<String, dynamic>?;
      final nome = item?['name'] as String?;
      String? nomeArtista;
      final artistas = item?['artists'] as List?;
      if (artistas != null && artistas.isNotEmpty) {
        nomeArtista =
            (artistas.first as Map<String, dynamic>)['name'] as String?;
      }
      final estaTocando = j['is_playing'] as bool? ?? false;
      if (nome != musica || nomeArtista != artista || estaTocando != tocando) {
        musica = nome;
        artista = nomeArtista;
        tocando = estaTocando;
        notifyListeners();
      }
    } catch (_) {
      // Resposta inesperada: mantém o último estado conhecido.
    }
  }

  /// Busca os aparelhos disponíveis do Spotify (GET /v1/me/player/devices)
  /// e guarda o melhor id em [_deviceId]: prefere o ativo, senão um
  /// Smartphone, senão o primeiro da lista. Retorna o id ou null quando
  /// não há nenhum aparelho ou a chamada falha.
  Future<String?> _buscarDispositivo() async {
    try {
      final r =
          await _chamarPlayer(metodo: 'GET', caminho: '/me/player/devices');
      if (r == null || r.statusCode != 200) return null;
      final j = jsonDecode(r.body) as Map<String, dynamic>;
      final lista = j['devices'] as List?;
      if (lista == null || lista.isEmpty) return null;
      final aparelhos =
          lista.map((d) => d as Map<String, dynamic>).toList();
      Map<String, dynamic>? escolhido;
      for (final a in aparelhos) {
        if (a['is_active'] == true) {
          escolhido = a;
          break;
        }
      }
      escolhido ??= aparelhos.firstWhere(
        (a) => a['type'] == 'Smartphone',
        orElse: () => aparelhos.first,
      );
      final id = escolhido['id'] as String?;
      _deviceId = (id == null || id.isEmpty) ? null : id;
      return _deviceId;
    } catch (_) {
      return null;
    }
  }

  /// Começa a tocar uma playlist/URI no aparelho escolhido do Spotify.
  /// Retorna false quando não há dispositivo ativo ou a chamada falha.
  Future<bool> _tocarContexto(String uri) async {
    _deviceId ??= await _buscarDispositivo();
    final r = await _chamarPlayer(
      metodo: 'PUT',
      caminho: '/me/player/play',
      query: _deviceId == null ? null : {'device_id': _deviceId!},
      corpo: {'context_uri': uri},
    );
    if (r == null || r.statusCode < 200 || r.statusCode >= 300) {
      _deviceId = null;
      return false;
    }
    return true;
  }

  /// Conecta ao Spotify e, se houver playlist de treino salva,
  /// começa a tocá-la. Retorna true quando a conexão funcionou.
  Future<bool> conectar() async {
    if (!configurado) {
      estado = SpotifyEstado.naoConfigurado;
      notifyListeners();
      return false;
    }
    if (estado == SpotifyEstado.conectado) return true;
    estado = SpotifyEstado.conectando;
    notifyListeners();
    try {
      var token = await _tokenValido();
      if (token == null) {
        final ok = await _autenticar();
        if (ok) token = _accessToken;
      }
      if (token == null) {
        estado = SpotifyEstado.indisponivel;
        notifyListeners();
        return false;
      }
      estado = SpotifyEstado.conectado;
      notifyListeners();
      _iniciarPoll();
      _deviceId = await _buscarDispositivo();
      await _atualizarEstadoPlayer();
      if (playlistUri != null && playlistUri!.isNotEmpty) {
        await _tocarContexto(playlistUri!);
      }
      return true;
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      notifyListeners();
      return false;
    }
  }

  /// Toca ou pausa a faixa atual. Se ainda não estiver conectado,
  /// tenta conectar primeiro.
  Future<void> alternarPlayPause() async {
    if (!conectado) {
      final ok = await conectar();
      if (!ok) return;
    }
    try {
      if (!tocando && _deviceId == null) {
        _deviceId = await _buscarDispositivo();
      }
      final r = await _chamarPlayer(
        metodo: 'PUT',
        caminho: tocando ? '/me/player/pause' : '/me/player/play',
        query: tocando || _deviceId == null
            ? null
            : {'device_id': _deviceId!},
      );
      if (r == null || r.statusCode < 200 || r.statusCode >= 300) {
        if (!tocando) _deviceId = null;
        estado = SpotifyEstado.indisponivel;
        _pararPoll();
        notifyListeners();
        return;
      }
      tocando = !tocando;
      notifyListeners();
      await _atualizarEstadoPlayer();
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      _pararPoll();
      notifyListeners();
    }
  }

  Future<void> proxima() async {
    if (!conectado) return;
    try {
      final r = await _chamarPlayer(metodo: 'POST', caminho: '/me/player/next');
      if (r == null || r.statusCode < 200 || r.statusCode >= 300) {
        estado = SpotifyEstado.indisponivel;
        _pararPoll();
        notifyListeners();
        return;
      }
      await _atualizarEstadoPlayer();
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      _pararPoll();
      notifyListeners();
    }
  }

  Future<void> anterior() async {
    if (!conectado) return;
    try {
      final r =
          await _chamarPlayer(metodo: 'POST', caminho: '/me/player/previous');
      if (r == null || r.statusCode < 200 || r.statusCode >= 300) {
        estado = SpotifyEstado.indisponivel;
        _pararPoll();
        notifyListeners();
        return;
      }
      await _atualizarEstadoPlayer();
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      _pararPoll();
      notifyListeners();
    }
  }

  /// Guarda a playlist de treino e, se já estiver conectado, começa a tocá-la.
  /// Aceita URI (`spotify:playlist:...`) ou link
  /// (`https://open.spotify.com/playlist/...`).
  /// Retorna false quando não reconhece a playlist informada.
  Future<bool> definirPlaylist(String entrada) async {
    final uri = _normalizarPlaylist(entrada.trim());
    if (uri == null) return false;
    playlistUri = uri;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_chavePlaylist, uri);
    } catch (_) {
      // Sem acesso ao armazenamento: a playlist vale só nesta sessão.
    }
    if (conectado) {
      final ok = await _tocarContexto(uri);
      if (!ok) {
        estado = SpotifyEstado.indisponivel;
        _pararPoll();
        notifyListeners();
      }
    }
    return true;
  }

  /// Converte link do Spotify em URI; devolve null se não reconhecer.
  static String? _normalizarPlaylist(String entrada) {
    if (entrada.isEmpty) return null;
    if (entrada.startsWith('spotify:')) return entrada;
    final m = RegExp(r'open\.spotify\.com/playlist/([A-Za-z0-9]+)')
        .firstMatch(entrada);
    if (m != null) return 'spotify:playlist:${m[1]}';
    return null;
  }

  Future<void> desconectar() async {
    _pararPoll();
    _accessToken = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_chaveAccessToken);
    } catch (_) {
      // Sem acesso ao armazenamento: o token só sai da memória.
    }
    estado = configurado
        ? SpotifyEstado.desconectado
        : SpotifyEstado.naoConfigurado;
    musica = null;
    artista = null;
    tocando = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _pararPoll();
    super.dispose();
  }
}

/// Instância única do serviço, no mesmo padrão do `app` global.
final spotify = SpotifyService();
