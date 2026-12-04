/// Configuração do Spotify para o player da tela de execução do treino.
///
/// Para ativar o player de verdade, é preciso criar um app no painel de
/// desenvolvedor do Spotify (https://developer.spotify.com/dashboard):
///
/// 1. Crie um app e copie o Client ID para [clientId] abaixo.
/// 2. No mesmo painel, cadastre um Redirect URI (por exemplo
///    `treinoapp://spotify-callback`) e cole o mesmo endereço em
///    [redirectUrl] abaixo.
/// 3. No AndroidManifest do app, registre o esquema do Redirect URI
///    (intent-filter), como orienta a documentação do pacote spotify_sdk.
///
/// Enquanto [clientId] estiver vazio, o player mostra "Conectar Spotify"
/// e o treino funciona normalmente, sem música. O controle de reprodução
/// por outro app exige conta Spotify Premium.
class SpotifyConfig {
  static const String clientId = '';
  static const String redirectUrl = '';

  static bool get configurado => clientId.isNotEmpty && redirectUrl.isNotEmpty;
}
