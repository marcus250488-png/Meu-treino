import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'state.dart';
import 'telas.dart';
import 'dialogos.dart';

/// Preferências de notificação (guardadas neste aparelho).
class NotifConfig {
  bool sono = true;
  int sonoMin = 20 * 60 + 15; // 20:15: lembrete para ir dormir
  bool treino = true;
  int treinoMin = 17 * 60 + 30; // 17:30: lembrete nos dias com treino
  bool agua = true;
  int aguaIni = 8, aguaFim = 20, aguaPasso = 2; // de 2 em 2 horas, das 8h às 20h
  bool resumo = true; // domingo, 19h
  bool descanso = true; // fim do descanso com o app em segundo plano
}

/// Serviço de notificações. O ícone pequeno é a logo do app (res/drawable-*/ic_notificacao.png).
class Notificacoes {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static final NotifConfig config = NotifConfig();
  static bool _pronto = false;

  static String _icone = 'ic_notificacao';
  static bool _iconeProprio = true;
  static String erroInit = '';
  static String erroAgenda = '';
  static const _cor = Color(0xFF0A57E8);

  // Identificadores
  static const _idSono = 100;
  static const _idTreinoBase = 110; // + dia da semana (1..7)
  static const _idAguaBase = 200; // + índice
  static const _idResumo = 300;
  static const _idDescanso = 900;

  static Future<void> init() async {
    if (_pronto) return;
    try {
      tzdata.initializeTimeZones();
      try {
        await _plugin.initialize(InitializationSettings(
          android: AndroidInitializationSettings(_icone),
        ));
      } catch (_) {
        // Ícone próprio não encontrado: usa o ícone do app para não ficar mudo.
        _iconeProprio = false;
        _icone = '@mipmap/ic_launcher';
        await _plugin.initialize(InitializationSettings(
          android: AndroidInitializationSettings(_icone),
        ));
      }
      await _carregar();
      _pronto = true;
    } catch (e) {
      erroInit = '$e';
      _pronto = false;
    }
  }

  static Future<void> _carregar() async {
    final p = await SharedPreferences.getInstance();
    final c = config;
    c.sono = p.getBool('nt_sono') ?? c.sono;
    c.sonoMin = p.getInt('nt_sono_min') ?? c.sonoMin;
    c.treino = p.getBool('nt_treino') ?? c.treino;
    c.treinoMin = p.getInt('nt_treino_min') ?? c.treinoMin;
    c.agua = p.getBool('nt_agua') ?? c.agua;
    c.aguaIni = p.getInt('nt_agua_ini') ?? c.aguaIni;
    c.aguaFim = p.getInt('nt_agua_fim') ?? c.aguaFim;
    c.aguaPasso = p.getInt('nt_agua_passo') ?? c.aguaPasso;
    c.resumo = p.getBool('nt_resumo') ?? c.resumo;
    c.descanso = p.getBool('nt_descanso') ?? c.descanso;
  }

  static Future<void> salvar() async {
    final p = await SharedPreferences.getInstance();
    final c = config;
    await p.setBool('nt_sono', c.sono);
    await p.setInt('nt_sono_min', c.sonoMin);
    await p.setBool('nt_treino', c.treino);
    await p.setInt('nt_treino_min', c.treinoMin);
    await p.setBool('nt_agua', c.agua);
    await p.setInt('nt_agua_ini', c.aguaIni);
    await p.setInt('nt_agua_fim', c.aguaFim);
    await p.setInt('nt_agua_passo', c.aguaPasso);
    await p.setBool('nt_resumo', c.resumo);
    await p.setBool('nt_descanso', c.descanso);
    await reagendar();
  }

  /// Ao abrir o app: pede a permissão uma vez e agenda os lembretes.
  static Future<void> iniciar() async {
    await init();
    if (!_pronto) return;
    final p = await SharedPreferences.getInstance();
    if (!(p.getBool('nt_pediu') ?? false)) {
      await p.setBool('nt_pediu', true);
      await pedirPermissao();
    }
    await reagendar();
  }

  /// Pede a permissão de notificações (Android 13+). Retorna se está liberada.
  static Future<bool> pedirPermissao() async {
    await init();
    final a = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ok = await a?.requestNotificationsPermission();
    return ok ?? true;
  }

  static NotificationDetails _detalhes(String canal, String nomeCanal,
      {Importance imp = Importance.defaultImportance}) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        canal,
        nomeCanal,
        importance: imp,
        priority: imp == Importance.high ? Priority.high : Priority.defaultPriority,
        icon: _iconeProprio ? _icone : null,
        color: _cor,
      ),
    );
  }

  /// Próxima ocorrência de [hora]:[minuto] (e do [diaSemana], se informado), no horário local.
  static tz.TZDateTime _proxima(int hora, int minuto, {int? diaSemana}) {
    final agora = DateTime.now();
    var d = DateTime(agora.year, agora.month, agora.day, hora, minuto);
    while (d.isBefore(agora) || (diaSemana != null && d.weekday != diaSemana)) {
      d = d.add(const Duration(days: 1));
      d = DateTime(d.year, d.month, d.day, hora, minuto);
    }
    // Hora absoluta (UTC): o aparelho dispara no instante certo.
    return tz.TZDateTime.from(d.toUtc(), tz.UTC);
  }

  static Future<void> _agendar(
    int id,
    String titulo,
    String corpo,
    tz.TZDateTime quando,
    NotificationDetails det, {
    DateTimeComponents? repetir,
  }) async {
    Future<void> tentar(AndroidScheduleMode modo) => _plugin.zonedSchedule(
          id,
          titulo,
          corpo,
          quando,
          det,
          androidScheduleMode: modo,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: repetir,
        );
    try {
      await tentar(AndroidScheduleMode.exactAllowWhileIdle);
    } catch (_) {
      try {
        await tentar(AndroidScheduleMode.inexactAllowWhileIdle);
      } catch (e) {
        erroAgenda = '$e';
      }
    }
  }

  /// Refaz todos os agendamentos conforme as preferências e o plano atual.
  /// Chamado ao abrir o app, ao sair dele e ao mudar as preferências.
  static Future<void> reagendar() async {
    await init();
    if (!_pronto) return;
    try {
      // Cancela só os lembretes planejados (não o aviso de descanso em andamento).
      for (final id in [
        _idSono,
        _idResumo,
        for (var d = 1; d <= 7; d++) _idTreinoBase + d,
        for (var i = 0; i < 24; i++) _idAguaBase + i,
      ]) {
        await _plugin.cancel(id);
      }
      final c = config;

      if (c.sono) {
        await _agendar(
          _idSono,
          'Hora de se preparar para dormir',
          'Seu horário de sono está chegando. Deixe o celular de lado e relaxe.',
          _proxima(c.sonoMin ~/ 60, c.sonoMin % 60),
          _detalhes('sono', 'Sono'),
          repetir: DateTimeComponents.time,
        );
      }

      if (c.treino) {
        for (final dia in app.plano) {
          if (dia.itens.isEmpty) continue;
          final foco = dia.foco.trim().isEmpty ? dia.nome : dia.foco.trim();
          await _agendar(
            _idTreinoBase + dia.weekday,
            'Hora do treino',
            'Hoje: $foco • ${dia.itens.length} exercícios',
            _proxima(c.treinoMin ~/ 60, c.treinoMin % 60, diaSemana: dia.weekday),
            _detalhes('treino', 'Treino', imp: Importance.high),
            repetir: DateTimeComponents.dayOfWeekAndTime,
          );
        }
      }

      if (c.agua) {
        var i = 0;
        for (var h = c.aguaIni; h <= c.aguaFim; h += c.aguaPasso.clamp(1, 12)) {
          await _agendar(
            _idAguaBase + i,
            'Hora de beber água',
            'Um copo agora ajuda a bater a meta do dia.',
            _proxima(h, 0),
            _detalhes('agua', 'Água'),
            repetir: DateTimeComponents.time,
          );
          i++;
        }
      }

      if (c.resumo) {
        await _agendar(
          _idResumo,
          'Seu resumo da semana está pronto',
          'Veja treinos, volume, recordes e sequência.',
          _proxima(19, 0, diaSemana: DateTime.sunday),
          _detalhes('resumo', 'Resumo semanal'),
          repetir: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    } catch (_) {
      // Notificação é um extra: se algo falhar, o app segue normal.
    }
  }

  /// Avisa o fim do descanso quando o app está em segundo plano / tela apagada.
  static Future<void> agendarDescanso(int segundos) async {
    await init();
    if (!_pronto || !config.descanso || segundos <= 0) return;
    final quando = tz.TZDateTime.from(
        DateTime.now().add(Duration(seconds: segundos)).toUtc(), tz.UTC);
    await _agendar(
      _idDescanso,
      'Descanso terminou',
      'Hora da próxima série!',
      quando,
      _detalhes('descanso', 'Fim do descanso', imp: Importance.high),
    );
  }

  static Future<void> cancelarDescanso() async {
    if (!_pronto) return;
    try {
      await _plugin.cancel(_idDescanso);
    } catch (_) {}
  }

  /// Notificação imediata para conferir. Devolve um diagnóstico em texto
  /// e [liberada] indica se o Android está bloqueando as notificações do app.
  static Future<({String msg, bool bloqueada})> testar() async {
    await init();
    if (!_pronto) {
      return (
        msg: 'Não foi possível iniciar as notificações.\n$erroInit',
        bloqueada: false
      );
    }
    final a = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    try {
      var on = await a?.areNotificationsEnabled() ?? true;
      if (!on) {
        await a?.requestNotificationsPermission();
        on = await a?.areNotificationsEnabled() ?? true;
      }
      if (!on) {
        return (
          msg:
              'O Android está bloqueando as notificações do Meu Treino. Abra as configurações do app e ligue "Notificações".',
          bloqueada: true
        );
      }
      await reagendar();
      await _plugin.show(
        999,
        'Meu treino',
        'Pronto! As notificações estão funcionando.',
        _detalhes('treino', 'Treino', imp: Importance.high),
      );
      final pend = await _plugin.pendingNotificationRequests();
      final extra = erroAgenda.isEmpty ? '' : '\nAviso: $erroAgenda';
      return (
        msg:
            'Enviada. Se você viu a notificação, está tudo certo.\nLembretes agendados: ${pend.length}.$extra',
        bloqueada: false
      );
    } catch (e) {
      return (msg: 'Falhou ao enviar: $e', bloqueada: false);
    }
  }
}

String _fmtMin(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

class NotificacoesTela extends StatefulWidget {
  const NotificacoesTela({super.key});
  @override
  State<NotificacoesTela> createState() => _NotificacoesEstado();
}

class _NotificacoesEstado extends State<NotificacoesTela> {
  NotifConfig get c => Notificacoes.config;

  @override
  void initState() {
    super.initState();
    Notificacoes.pedirPermissao();
  }

  Future<void> _mudar(VoidCallback f) async {
    setState(f);
    await Notificacoes.salvar();
  }

  Future<void> _hora(int atual, void Function(int) set) async {
    final r = await escolherHorario(context, atual);
    if (r != null) await _mudar(() => set(r));
  }

  Widget _linha({
    required IconData icone,
    required String tit,
    required String sub,
    required bool valor,
    required ValueChanged<bool> aoMudar,
    String? horario,
    VoidCallback? aoTocarHorario,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Vidro(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          children: [
            Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: kAzul.withOpacity(.16),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icone, color: kAzul, size: 23),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tit, style: titulo(21)),
                    const SizedBox(height: 2),
                    Text(sub,
                        style: const TextStyle(
                            color: kMudo, fontSize: 12, height: 1.25)),
                  ],
                ),
              ),
              Switch(value: valor, onChanged: aoMudar),
            ]),
            if (valor && horario != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: aoTocarHorario,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(horario),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Notificações', style: titulo(28))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 14),
            child: Text(
              'Os lembretes chegam mesmo com o app fechado e usam a logo do Meu Treino no ícone.',
              style: TextStyle(color: kMudo, fontSize: 13),
            ),
          ),
          _linha(
            icone: Icons.bedtime_outlined,
            tit: 'Sono',
            sub: 'Lembrete para se preparar para dormir',
            valor: c.sono,
            aoMudar: (v) => _mudar(() => c.sono = v),
            horario: 'Todo dia às ${_fmtMin(c.sonoMin)}',
            aoTocarHorario: () => _hora(c.sonoMin, (m) => c.sonoMin = m),
          ),
          _linha(
            icone: Icons.fitness_center_rounded,
            tit: 'Treino do dia',
            sub: 'Avisa nos dias em que o seu plano tem treino',
            valor: c.treino,
            aoMudar: (v) => _mudar(() => c.treino = v),
            horario: 'Às ${_fmtMin(c.treinoMin)}',
            aoTocarHorario: () => _hora(c.treinoMin, (m) => c.treinoMin = m),
          ),
          _linha(
            icone: Icons.water_drop_outlined,
            tit: 'Água',
            sub:
                'De ${c.aguaPasso} em ${c.aguaPasso} horas, das ${c.aguaIni}h às ${c.aguaFim}h',
            valor: c.agua,
            aoMudar: (v) => _mudar(() => c.agua = v),
            horario: 'Trocar o intervalo',
            aoTocarHorario: () => _mudar(() {
              c.aguaPasso = c.aguaPasso >= 4 ? 1 : c.aguaPasso + 1;
            }),
          ),
          _linha(
            icone: Icons.insights_rounded,
            tit: 'Resumo da semana',
            sub: 'Domingo às 19h',
            valor: c.resumo,
            aoMudar: (v) => _mudar(() => c.resumo = v),
          ),
          _linha(
            icone: Icons.timer_outlined,
            tit: 'Fim do descanso',
            sub: 'Avisa quando o descanso acaba e o app está em segundo plano',
            valor: c.descanso,
            aoMudar: (v) => _mudar(() => c.descanso = v),
          ),
          const SizedBox(height: 4),
          ItemAcao(
            icone: Icons.notifications_active_outlined,
            tit: 'Testar notificação',
            subtitulo: 'Envia uma agora para conferir o ícone e o som',
            onTap: () async {
              final r = await Notificacoes.testar();
              if (!context.mounted) return;
              await mostrarPainelApp<void>(
                context,
                builder: (c) => PainelApp(
                  nome: 'Teste de notificação',
                  icone: Icons.notifications_active_outlined,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.msg,
                          style:
                              const TextStyle(color: kMudo, fontSize: 15)),
                      const SizedBox(height: 22),
                      if (r.bloqueada)
                        Row(children: [
                          Expanded(
                            child: OutlinedButton(
                              style: estiloContornoFino.copyWith(
                                minimumSize: const WidgetStatePropertyAll(
                                    Size.fromHeight(50)),
                              ),
                              onPressed: () {
                                openAppSettings();
                                Navigator.pop(c);
                              },
                              child: const Text('Abrir configurações'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: estiloPrimario.copyWith(
                                minimumSize: const WidgetStatePropertyAll(
                                    Size.fromHeight(50)),
                                textStyle: const WidgetStatePropertyAll(
                                    TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700)),
                              ),
                              onPressed: () => Navigator.pop(c),
                              child: const Text('OK'),
                            ),
                          ),
                        ])
                      else
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: estiloPrimario.copyWith(
                              minimumSize: const WidgetStatePropertyAll(
                                  Size.fromHeight(50)),
                              textStyle: const WidgetStatePropertyAll(
                                  TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                            ),
                            onPressed: () => Navigator.pop(c),
                            child: const Text('OK'),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Seletor de horário limpo: duas rodas grandes (hora e minuto), sem o
/// mostrador analógico que ficava apertado e com números sobrepostos.
Future<int?> escolherHorario(BuildContext context, int minutos) {
  return mostrarPainelApp<int>(
    context,
    builder: (_) => _HorarioDialogo(minutos),
  );
}

class _HorarioDialogo extends StatefulWidget {
  final int inicial;
  const _HorarioDialogo(this.inicial);
  @override
  State<_HorarioDialogo> createState() => _HorarioEstado();
}

class _HorarioEstado extends State<_HorarioDialogo> {
  late int h = (widget.inicial ~/ 60) % 24;
  late int m = widget.inicial % 60;
  late final FixedExtentScrollController _ch =
      FixedExtentScrollController(initialItem: h);
  late final FixedExtentScrollController _cm =
      FixedExtentScrollController(initialItem: m);

  @override
  void dispose() {
    _ch.dispose();
    _cm.dispose();
    super.dispose();
  }

  Widget _roda(FixedExtentScrollController c, int n, int atual,
      ValueChanged<int> aoMudar) {
    return SizedBox(
      width: 84,
      height: 210,
      child: ListWheelScrollView.useDelegate(
        controller: c,
        itemExtent: 56,
        diameterRatio: 1.8,
        perspective: .004,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) => aoMudar(i % n),
        childDelegate: ListWheelChildLoopingListDelegate(
          children: [
            for (var i = 0; i < n; i++)
              Center(
                child: Text(
                  i.toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: i == atual ? 40 : 28,
                    fontWeight: i == atual ? FontWeight.w700 : FontWeight.w400,
                    color: i == atual ? Colors.white : kMudo,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PainelApp(
      nome: 'Escolha o horário',
      icone: Icons.schedule_rounded,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 60,
                decoration: BoxDecoration(
                  color: kAzul.withOpacity(.22),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _roda(_ch, 24, h, (v) => setState(() => h = v)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text(':',
                        style: TextStyle(
                            fontSize: 40, fontWeight: FontWeight.w700)),
                  ),
                  _roda(_cm, 60, m, (v) => setState(() => m = v)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22),
          BotoesPainel(
            rotuloOk: 'OK',
            onCancelar: () => Navigator.pop(context),
            onOk: () => Navigator.pop(context, h * 60 + m),
          ),
        ],
      ),
    );
  }
}
