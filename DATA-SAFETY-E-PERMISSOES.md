# Data safety + justificativas de permissões — Meu Treino (2026-12-12)

Baseado no que o app realmente faz no código. Revisar antes de enviar no Console.

## Formulário Data safety (respostas preparadas)

**O app coleta ou compartilha dados do usuário?** Sim, coleta. Compartilha apenas
com os serviços necessários ao funcionamento (abaixo), sem venda de dados e sem anúncios.

### Dados coletados
| Tipo | O quê | Por quê | Obrigatório? |
|---|---|---|---|
| Informações pessoais | Nome e e-mail da conta Google (login) | Conta e sincronização | Opcional (dá pra usar sem conta) |
| Saúde e fitness | Treinos, cargas, medidas/avaliações, peso, passos, diário alimentar, água | Funcionamento do app e sincronização na nuvem (Firebase/Firestore) | Opcional (conta) |
| Localização aproximada/precisa | GPS ao buscar academia próxima | Mostrar academias num raio de 5 km (consulta ao OpenStreetMap/Overpass) | Opcional, só no uso; não é guardada no servidor do app |
| Fotos | Foto do prato / foto de alimento (se o usuário tirar) | Registro no diário; análise no aparelho | Opcional, só no uso |
| IDs do dispositivo/conta | UID do Firebase Auth | Identificar a conta na sincronização | Opcional (conta) |

### Compartilhamento com terceiros (processadores)
- **Google Firebase** (Auth + Firestore): conta e dados sincronizados.
- **Spotify** (se o usuário conectar): autenticação e reprodução; o app não recebe a senha.
- **Open Food Facts**: o código de barras lido é consultado na base pública para preencher o alimento.
- **OpenStreetMap/Overpass**: coordenadas da busca de academia.
- **YouTube**: alguns exercícios abrem vídeo incorporado.

### Segurança
- Dados em trânsito criptografados (HTTPS/TLS): **Sim**
- O usuário pode pedir exclusão dos dados: **Sim** — no app (Mais → Privacidade e dados → Excluir minha conta e meus dados) apaga nuvem + conta + dados locais.
- Coleta opcional: login é opcional; sem conta, os dados ficam só no aparelho.

## Justificativas das permissões sensíveis (texto pronto p/ Console)

- **ACCESS_FINE_LOCATION / ACCESS_COARSE_LOCATION**: usada apenas quando o usuário
  toca em buscar a academia próxima pelo GPS, para listar academias num raio de 5 km.
  Pedida no momento do uso; a localização não é rastreada em segundo plano nem vendida.
- **ACTIVITY_RECOGNITION**: contagem de passos do dia pelo sensor do aparelho,
  exibida na tela inicial e usada nas metas/XP. Pedida ao ativar o contador de passos.
- **POST_NOTIFICATIONS**: lembretes de treino, água, resumo semanal e aviso de fim
  do descanso, configuráveis pelo usuário. Pedida na tela de Notificações.
- **SCHEDULE_EXACT_ALARM**: disparar os lembretes e o aviso de fim do descanso no
  horário exato escolhido pelo usuário. Liberação pedida na tela de Notificações;
  sem ela, os avisos usam horário aproximado. (USE_EXACT_ALARM removida em
  2026-12-12: a Play restringe essa permissão a apps de alarme/calendário.)
- **REQUEST_IGNORE_BATTERY_OPTIMIZATIONS**: evitar que o Android feche o app com a
  tela apagada no meio do treino, perdendo o cronômetro de descanso. Pedida uma vez,
  ao iniciar o primeiro treino, com explicação; o usuário pode recusar.
- **CAMERA**: leitura de código de barras de alimentos e foto do prato, apenas
  quando o usuário abre essas telas.
- **RECEIVE_BOOT_COMPLETED**: reagendar os lembretes após reiniciar o aparelho.

Todas as permissões são pedidas no momento do uso (desde v1.14.73), nenhuma na abertura.

## AAB e chave de assinatura
- Hoje o workflow gera só APK (`flutter build apk --release`). A Play exige **AAB**.
- Passo preparado no workflow local (`.github/workflows/build-apk.yml`): build do
  appbundle assinado + upload do artefato `meu-treino-release-aab`. **Precisa ser
  aplicado pelo navegador** (o GitHub App não edita workflow — 403 confirmado).
- A chave atual (`meutreino.jks`, alias `meutreino`, nos GitHub Secrets) serve como
  **upload key** do Play App Signing: no primeiro envio, o Google guarda a chave de
  assinatura final e esta vira a chave de upload. Manter backup da chave e da senha:
  perder a upload key exige reset pelo suporte do Google.
- Antes do primeiro envio: registrar no Firebase o SHA-1 da chave de assinatura da
  Play (aparece no Console após o primeiro upload) para o login Google seguir funcionando.
