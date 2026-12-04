import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

import 'spotify_config.dart';

/// Estado do player do Spotify na tela de execução do treino.
enum SpotifyEstado {
  /// Client ID ainda não configurado em [SpotifyConfig].
  naoConfigurado,

  /// Configurado, mas ainda sem conexão com o app do Spotify.
  desconectado,

  /// Tentando conectar.
  conectando,

  /// Conectado ao app do Spotify: dá para tocar, pausar e pular faixas.
  conectado,

  /// Spotify indisponível (app não instalado, sem Premium, erro de conexão).
  indisponivel,
}

/// Serviço do player do Spotify.
///
/// O som sai do próprio app do Spotify instalado no celular; o Meu Treino
/// funciona como controle remoto (tocar, pausar, pular, escolher playlist).
/// Nenhum erro aqui pode quebrar o treino: qualquer falha só deixa o
/// player no estado [SpotifyEstado.indisponivel].
class SpotifyService extends ChangeNotifier {
  SpotifyService() {
    estado = SpotifyConfig.configurado
        ? SpotifyEstado.desconectado
        : SpotifyEstado.naoConfigurado;
    _carregarSalva();
  }

  static const _chavePlaylist = 'spotify_playlist_uri';

  SpotifyEstado estado = SpotifyEstado.desconectado;
  String? musica;
  String? artista;
  bool tocando = false;

  /// URI da playlist de treino escolhida (ex.: `spotify:playlist:...`).
  String? playlistUri;

  StreamSubscription<PlayerState>? _inscricao;

  bool get configurado => SpotifyConfig.configurado;
  bool get conectado => estado == SpotifyEstado.conectado;

  Future<void> _carregarSalva() async {
    try {
      final p = await SharedPreferences.getInstance();
      playlistUri = p.getString(_chavePlaylist);
      notifyListeners();
    } catch (_) {
      // Sem acesso ao armazenamento: segue sem playlist salva.
    }
  }

  /// Conecta ao app do Spotify e, se houver playlist de treino salva,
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
      final ok = await SpotifySdk.connectToSpotifyRemote(
        clientId: SpotifyConfig.clientId,
        redirectUrl: SpotifyConfig.redirectUrl,
      );
      if (!ok) {
        estado = SpotifyEstado.indisponivel;
        notifyListeners();
        return false;
      }
      estado = SpotifyEstado.conectado;
      notifyListeners();
      await _assinarEstado();
      if (playlistUri != null && playlistUri!.isNotEmpty) {
        await SpotifySdk.play(spotifyUri: playlistUri!);
      }
      return true;
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      notifyListeners();
      return false;
    }
  }

  Future<void> _assinarEstado() async {
    await _inscricao?.cancel();
    try {
      _inscricao = SpotifySdk.subscribePlayerState().listen(
        (s) {
          musica = s.track?.name;
          artista = s.track?.artist?.name;
          tocando = !(s.isPaused ?? true);
          notifyListeners();
        },
        onError: (_) {
          estado = SpotifyEstado.indisponivel;
          notifyListeners();
        },
      );
    } catch (_) {
      // Sem inscrição: o player segue com os botões, sem faixa atual.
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
      if (tocando) {
        await SpotifySdk.pause();
      } else {
        await SpotifySdk.resume();
      }
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      notifyListeners();
    }
  }

  Future<void> proxima() async {
    if (!conectado) return;
    try {
      await SpotifySdk.skipNext();
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
      notifyListeners();
    }
  }

  Future<void> anterior() async {
    if (!conectado) return;
    try {
      await SpotifySdk.skipPrevious();
    } catch (_) {
      estado = SpotifyEstado.indisponivel;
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
      try {
        await SpotifySdk.play(spotifyUri: uri);
      } catch (_) {
        estado = SpotifyEstado.indisponivel;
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
    await _inscricao?.cancel();
    _inscricao = null;
    try {
      await SpotifySdk.disconnect();
    } catch (_) {
      // Já desconectado ou indisponível: nada a fazer.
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
    _inscricao?.cancel();
    super.dispose();
  }
}

/// Instância única do serviço, no mesmo padrão do `app` global.
final spotify = SpotifyService();
