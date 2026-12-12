import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'state.dart';
import 'telas.dart';
import 'texto_placar.dart';
import 'dialogos.dart';
import 'nutri_modelo.dart';

// ============================================================
// Permissões: só no momento do uso, com explicação (Play Store)
// ============================================================
/// Pede, uma vez, para o app não ser fechado pelo Android com a tela apagada
/// (assim o treino em andamento continua de onde parou).
Future<void> pedirBateriaUmaVez(BuildContext context) async {
  final p = await SharedPreferences.getInstance();
  if (p.getBool('perm_bateria') ?? false) return;
  if (!context.mounted) return;
  final ok = await confirmarApp(
    context,
    nome: 'Manter o app ativo no treino',
    texto: 'A tela do app já fica ligada enquanto ele está aberto.\n\n'
        'Para o Android não fechar o app quando você bloqueia a tela no meio do '
        'treino, permita que ele rode sem restrição de bateria.',
    icone: Icons.battery_charging_full_rounded,
    rotuloCancelar: 'Agora não',
    rotuloOk: 'Permitir',
    fechavel: false,
  );
  await p.setBool('perm_bateria', true);
  if (ok != true) return;
  try {
    await Permission.ignoreBatteryOptimizations.request();
  } catch (_) {}
}

// ============================================================
// Card de passos (tela inicial)
// ============================================================
class PassosCard extends StatelessWidget {
  const PassosCard({super.key});

  Future<void> _editarMeta(BuildContext context) async {
    final c = TextEditingController(text: '${app.metaPassos}');
    final v = await mostrarPainelApp<int>(
      context,
      builder: (d) => StatefulBuilder(
        builder: (d, setS) => PainelApp(
          nome: 'Meta diária de passos',
          subtitulo: 'Quantos passos você quer dar por dia',
          icone: Icons.directions_walk_rounded,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: c,
                keyboardType: TextInputType.number,
                style: titulo(34),
                decoration: campoApp('Passos por dia'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in const [5000, 8000, 10000, 12000])
                    ChoiceChip(
                      label: Text('$n'),
                      selected: c.text.trim() == '$n',
                      onSelected: (_) => setS(() => c.text = '$n'),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              BotoesPainel(
                onCancelar: () => Navigator.pop(d),
                onOk: () {
                  final n = int.tryParse(c.text.trim());
                  Navigator.pop(d, (n != null && n >= 500) ? n : null);
                },
              ),
            ],
          ),
        ),
      ),
    );
    if (v != null) await app.setMetaPassos(v);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => ValueListenableBuilder<int>(
        valueListenable: app.passosHoje,
        builder: (context, _, __) {
          final passos = app.passos[chaveData(DateTime.now())] ?? 0;
          final meta = app.metaPassos;
          final prog = meta > 0 ? (passos / meta).clamp(0.0, 1.0).toDouble() : 0.0;
          final peso = app.pesoAtual ?? 70;
          final alt = app.alturaAtual;
          final passoM = alt != null ? alt * 0.415 / 100 : 0.75;
          final km = passos * passoM / 1000;
          final kcal = passos * 0.04 * (peso / 70);
          final min = passos / 100;
          return Vidro(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.directions_walk, color: kAzul),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Passos de hoje', style: titulo(26))),
                    if (!app.passosAtivo)
                      TextButton(
                        onPressed: () => app.iniciarPassos(pedir: true),
                        child: const Text('Ativar'),
                      ),
                  ],
                ),
                if (!app.passosAtivo)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 6),
                    child: Text(
                      app.erroPassos ??
                          'Ative a permissão de atividade física para contar os passos.',
                      style: const TextStyle(color: kMudo, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 6),
                Center(
                  child: RichText(
                    text: TextSpan(
                      style: titulo(54),
                      children: [
                        TextSpan(text: '$passos'),
                        TextSpan(
                          text: ' / $meta',
                          style: titulo(26).copyWith(color: kMudo),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: prog,
                    minHeight: 8,
                    backgroundColor: branco(.1),
                    color: kAzul,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _editarMeta(context),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Editar meta'),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(.45),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _mini(Icons.schedule, '${fmtD(min)} min', 'Tempo'),
                      _mini(Icons.local_fire_department_outlined,
                          fmtD(kcal), 'Kcal'),
                      _mini(Icons.place_outlined, fmtD(km, 2), 'km'),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _mini(IconData ic, String v, String r) => Column(
        children: [
          Icon(ic, color: const Color(0xFFFF4D7D), size: 22),
          const SizedBox(height: 4),
          Text(v, style: titulo(24)),
          Text(r, style: const TextStyle(color: kMudo, fontSize: 12)),
        ],
      );
}

// ============================================================
// Escolher a academia (GPS + OpenStreetMap)
// ============================================================
class _Academia {
  final String nome;
  final double lat, lon, dist;
  const _Academia(this.nome, this.lat, this.lon, this.dist);
}

class AcademiaTela extends StatefulWidget {
  const AcademiaTela({super.key});
  @override
  State<AcademiaTela> createState() => _AcademiaEstado();
}

class _AcademiaEstado extends State<AcademiaTela> {
  bool _carregando = true;
  String? _erro;
  bool _negadoParaSempre = false;
  List<_Academia> _lista = [];
  final _manual = TextEditingController();

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    setState(() {
      _carregando = true;
      _erro = null;
      _negadoParaSempre = false;
    });
    try {
      // Permissão de localização é pedida SÓ aqui, ao abrir "Minha
      // academia" (uso pontual para listar academias próximas).
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!mounted) return;
        setState(() {
          _carregando = false;
          _erro = 'Ative o GPS (localização) do celular e tente de novo.';
        });
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _carregando = false;
          _negadoParaSempre = perm == LocationPermission.deniedForever;
          _erro = 'Sem permissão de localização. Você pode digitar o nome da academia abaixo.';
        });
        return;
      }
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        // Sem fix rápido (ex.: dentro da academia): usa a última
        // posição conhecida em vez de ficar carregando para sempre.
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) {
        if (!mounted) return;
        setState(() {
          _carregando = false;
          _erro = 'Não consegui pegar sua localização agora. '
              'Confira o GPS e toque em buscar de novo, ou digite o nome abaixo.';
        });
        return;
      }
      final r = await _overpass(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _lista = r;
        _carregando = false;
        _erro = r.isEmpty
            ? 'Não encontrei academias num raio de 5 km. Digite o nome abaixo.'
            : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _carregando = false;
        _erro =
            'Não consegui buscar as academias agora (GPS ou internet). Você pode digitar o nome abaixo.';
      });
    }
  }

  Future<List<_Academia>> _overpass(double lat, double lon) async {
    final q = '[out:json][timeout:20];('
        'node(around:5000,$lat,$lon)["leisure"="fitness_centre"];'
        'way(around:5000,$lat,$lon)["leisure"="fitness_centre"];'
        'node(around:5000,$lat,$lon)["amenity"="gym"];'
        'way(around:5000,$lat,$lon)["amenity"="gym"];'
        ');out center 60;';
    http.Response? r;
    Object? ultimoErro;
    for (final host in const [
      'https://overpass-api.de/api/interpreter',
      'https://overpass.kumi.systems/api/interpreter',
    ]) {
      try {
        r = await http.post(
          Uri.parse(host),
          headers: {'User-Agent': 'MeuTreino/1.0 (app pessoal de treino)'},
          body: {'data': q},
        ).timeout(const Duration(seconds: 18));
        if (r.statusCode == 200) break;
        ultimoErro = Exception('Erro ${r.statusCode}');
        r = null;
      } catch (e) {
        ultimoErro = e;
        r = null;
      }
    }
    if (r == null) throw ultimoErro ?? Exception('Sem resposta do mapa');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final vistos = <String>{};
    final out = <_Academia>[];
    for (final e in (j['elements'] as List? ?? const [])) {
      final m = e as Map;
      final tags = m['tags'];
      if (tags is! Map) continue;
      final nome = ('${tags['name'] ?? ''}').trim();
      if (nome.isEmpty) continue;
      final centro = m['center'];
      final la = (m['lat'] ?? (centro is Map ? centro['lat'] : null)) as num?;
      final lo = (m['lon'] ?? (centro is Map ? centro['lon'] : null)) as num?;
      if (la == null || lo == null) continue;
      final chave = '${norm(nome)}_${la.toStringAsFixed(3)}_${lo.toStringAsFixed(3)}';
      if (!vistos.add(chave)) continue;
      final d = Geolocator.distanceBetween(
          lat, lon, la.toDouble(), lo.toDouble());
      out.add(_Academia(nome, la.toDouble(), lo.toDouble(), d));
    }
    out.sort((a, b) => a.dist.compareTo(b.dist));
    return out.take(25).toList();
  }

  String _dist(double m) =>
      m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

  @override
  Widget build(BuildContext context) {
    final atual = app.academia?['nome'] as String?;
    return Scaffold(
      appBar: AppBar(title: TextoPlacar('Minha academia', style: tituloPagina, umaLinha: true)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          if (atual != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Vidro(
                padding: const EdgeInsets.all(14),
                raio: 20,
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: kAzul),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Atual: $atual',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    TextButton(
                      onPressed: () async {
                        await app.salvarAcademia(null);
                        if (mounted) setState(() {});
                      },
                      child: const Text('Remover'),
                    ),
                  ],
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text('Academias perto de você',
                    style: titulo(26)),
              ),
              IconButton(
                tooltip: 'Buscar de novo',
                onPressed: _carregando ? null : _buscar,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_carregando)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Buscando academias perto de você…',
                      style: TextStyle(color: kMudo)),
                ],
              ),
            ),
          if (_erro != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_erro!, style: const TextStyle(color: kMudo)),
                  if (_negadoParaSempre)
                    TextButton(
                      onPressed: () => Geolocator.openAppSettings(),
                      child: const Text('Abrir configurações do app'),
                    )
                  else
                    TextButton.icon(
                      onPressed: _buscar,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Buscar de novo'),
                    ),
                ],
              ),
            ),
          for (final a in _lista)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: branco(.07),
                borderRadius: BorderRadius.circular(18),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  leading: const Icon(Icons.fitness_center, color: kAzul),
                  title: Text(a.nome),
                  subtitle: Text('a ${_dist(a.dist)}',
                      style: const TextStyle(color: kMudo, fontSize: 12)),
                  trailing: a.nome == atual
                      ? const Icon(Icons.check_circle, color: kAzul)
                      : null,
                  onTap: () async {
                    await app.salvarAcademia(
                        {'nome': a.nome, 'lat': a.lat, 'lon': a.lon});
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ),
            ),
          const SizedBox(height: 14),
          Text('Não achou? Digite', style: titulo(24)),
          const SizedBox(height: 8),
          TextField(
            controller: _manual,
            decoration: InputDecoration(
              hintText: 'Nome da sua academia',
              filled: true,
              fillColor: branco(.08),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            style: estiloPrimario,
            onPressed: () async {
              final n = _manual.text.trim();
              if (n.isEmpty) return;
              await app.salvarAcademia({'nome': n});
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Usar este nome'),
          ),
          const SizedBox(height: 10),
          const Text(
            'Dados de locais do OpenStreetMap. Nem toda academia está cadastrada lá.',
            style: TextStyle(color: kMudo, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
