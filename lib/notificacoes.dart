import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'state.dart';
import 'telas.dart';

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

  static const _icone = 'ic_notificacao';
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
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings(_icone),
      ));
      await _carregar();
      _pronto = true;
    } catch (_) {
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
        icon: _icone,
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
      } catch (_) {}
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

  /// Notificação imediata para o usuário conferir se está funcionando.
  static Future<void> testar() async {
    await init();
    if (!_pronto) return;
    await _plugin.show(
      999,
      'Meu treino',
      'Pronto! As notificações estão funcionando.',
      _detalhes('treino', 'Treino', imp: Importance.high),
    );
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
    final tema = Theme.of(context);
    final r = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: atual ~/ 60, minute: atual % 60),
      helpText: 'Escolha o horário',
      builder: (context, child) => Theme(
        data: tema.copyWith(
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF0865FF),
            onPrimary: Colors.white,
            secondary: Color(0xFF0865FF),
            onSecondary: Colors.white,
            surface: Color(0xFF101827),
            onSurface: Colors.white,
          ),
          timePickerTheme: const TimePickerThemeData(
            backgroundColor: Color(0xFF101827),
            dialBackgroundColor: Color(0xFF1B2940),
            dialHandColor: Color(0xFF0865FF),
            hourMinuteColor: Color(0xFF172A49),
            hourMinuteTextColor: Colors.white,
            dayPeriodColor: Color(0xFF173B75),
            dayPeriodTextColor: Colors.white,
            entryModeIconColor: Color(0xFF7DB8FF),
            helpTextStyle: TextStyle(
              color: Color(0xFFB9C9E3),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (r != null) await _mudar(() => set(r.hour * 60 + r.minute));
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
              final ok = await Notificacoes.pedirPermissao();
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text(
                        'Libere as notificações do Meu Treino nas configurações do celular.')));
                return;
              }
              await Notificacoes.testar();
            },
          ),
        ],
      ),
    );
  }
}
