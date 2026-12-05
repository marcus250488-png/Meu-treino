import 'package:flutter/material.dart';

import 'spotify_service.dart';

const _verdeSpotify = Color(0xFF1DB954);
const _fundoPlayer = Color(0xFF151D2B);

/// Mini-player do Spotify para a parte inferior da tela de execução
/// do treino, como no mockup aprovado.
///
/// Estados:
/// - sem Client ID configurado: mostra "Conectar Spotify" e explica o
///   que falta ao tocar (não quebra o treino);
/// - configurado e desconectado: tocar conecta e começa a playlist salva;
/// - conectado: mostra a faixa atual com play/pausa, voltar, avançar e
///   escolha de playlist.
/// Sem Spotify disponível, o player fica em estado indisponível e o
/// treino continua normal.
class SpotifyMiniPlayer extends StatelessWidget {
  const SpotifyMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: ListenableBuilder(
          listenable: spotify,
          builder: (context, _) {
            final s = spotify;
            final semMusica =
                s.estado == SpotifyEstado.naoConfigurado ||
                s.estado == SpotifyEstado.desconectado ||
                s.estado == SpotifyEstado.indisponivel;
            return Container(
              decoration: BoxDecoration(
                color: _fundoPlayer,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(.1)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: _verdeSpotify,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.music_note,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _aoTocarFaixa(context),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.estado == SpotifyEstado.naoConfigurado
                                ? 'Conectar Spotify'
                                : s.estado == SpotifyEstado.conectando
                                    ? 'Conectando ao Spotify...'
                                    : s.estado == SpotifyEstado.indisponivel
                                        ? 'Spotify indisponível'
                                        : (s.musica ?? 'Spotify'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 14),
                          ),
                          Text(
                            s.estado == SpotifyEstado.naoConfigurado
                                ? 'Toque para ver o que falta'
                                : s.estado == SpotifyEstado.conectado
                                    ? (s.artista ?? 'Tocando no treino')
                                    : 'Música do treino',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white.withOpacity(.55),
                                fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!semMusica) ...[
                    IconButton(
                      tooltip: 'Anterior',
                      onPressed: s.anterior,
                      icon: const Icon(Icons.skip_previous,
                          color: Colors.white),
                    ),
                    Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF168BFF),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        tooltip: s.tocando ? 'Pausar' : 'Tocar',
                        onPressed: s.alternarPlayPause,
                        icon: Icon(
                            s.tocando ? Icons.pause : Icons.play_arrow,
                            color: Colors.white),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Próxima',
                      onPressed: s.proxima,
                      icon: const Icon(Icons.skip_next, color: Colors.white),
                    ),
                  ] else
                    IconButton(
                      tooltip: 'Conectar',
                      onPressed: () => _aoTocarFaixa(context),
                      icon: const Icon(Icons.play_arrow, color: Colors.white),
                    ),
                  IconButton(
                    tooltip: 'Playlist de treino',
                    onPressed: () => _escolherPlaylist(context),
                    icon: const Icon(Icons.queue_music,
                        color: Colors.white70),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _aoTocarFaixa(BuildContext context) async {
    if (spotify.estado == SpotifyEstado.naoConfigurado) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Conectar Spotify'),
          content: const Text(
              'Para o player funcionar, falta criar um app no painel de '
              'desenvolvedor do Spotify e preencher o Client ID em '
              'lib/spotify_config.dart. O Redirect URI já está pronto '
              '(treinoapp://spotify-callback): basta cadastrá-lo no '
              'painel do app. O controle de reprodução exige conta '
              'Spotify Premium.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Entendi'),
            ),
          ],
        ),
      );
      return;
    }
    await spotify.alternarPlayPause();
  }

  Future<void> _escolherPlaylist(BuildContext context) async {
    final ctrl = TextEditingController(text: spotify.playlistUri ?? '');
    final salva = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Playlist de treino'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Cole o link ou a URI da playlist do Spotify que toca '
                'durante o treino.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                hintText: 'spotify:playlist:... ou link do Spotify',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (salva == true) {
      final ok = await spotify.definirPlaylist(ctrl.text);
      if (context.mounted && !ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Não reconheci essa playlist. Cole o link ou a URI do Spotify.')),
        );
      }
    }
  }
}
