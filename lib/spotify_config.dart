/// Configuração do Spotify para o player da tela de execução do treino.
///
/// Para ativar o player de verdade, é preciso criar um app no painel de
/// desenvolvedor do Spotify (https://developer.spotify.com/dashboard)
/// e copiar o Client ID para [clientId] abaixo.
///
/// O [redirectUrl] já está definido: cadastre exatamente
/// `treinoapp://spotify-callback` como Redirect URI no painel do app.
/// O login abre no navegador e volta para o Meu Treino por esse endereço
/// (o AndroidManifest já tem o intent-filter do esquema `treinoapp`).
///
/// Enquanto [clientId] estiver vazio, o player mostra "Conectar Spotify"
/// e o treino funciona normalmente, sem música. O controle de reprodução
/// por outro app exige conta Spotify Premium. Não há Client Secret: a
/// autenticação usa Authorization Code com PKCE.
class SpotifyConfig {
  static const String clientId = '814b2febd98f4b1ea59cf1bb7ecb13a6';
  static const String redirectUrl = 'treinoapp://spotify-callback';

  static bool get configurado => clientId.isNotEmpty && redirectUrl.isNotEmpty;
}
