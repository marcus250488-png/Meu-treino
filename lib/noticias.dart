import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'telas.dart' show titulo;

const _azulNoticias = Color(0xFF168BFF);
const _fundoNoticias = Color(0xFF080D17);

class Noticia {
  final String titulo, link, fonte, resumo, categoria;
  final DateTime? data;
  final bool internacional;
  const Noticia({required this.titulo, required this.link, required this.fonte,
    required this.resumo, required this.categoria, required this.data,
    required this.internacional});
}

class _Previa {
  final String? imagem, texto;
  const _Previa(this.imagem, this.texto);
}

class NoticiasTela extends StatefulWidget {
  const NoticiasTela({super.key});
  @override
  State<NoticiasTela> createState() => _NoticiasTelaState();
}

class _NoticiasTelaState extends State<NoticiasTela> {
  static const _categorias = ['Todas', 'Musculação', 'Nutrição', 'Ciência', 'Saúde', 'Mercado'];
  String _categoria = 'Todas';
  String _busca = '';
  final _buscaCtrl = TextEditingController();
  bool _carregando = true;
  String? _erro;
  List<Noticia> _noticias = [];
  final Set<String> _favoritas = {};
  Timer? _timerDestaque;
  Timer? _timerAtualizacao;
  int _indiceDestaque = 0;
  bool _atualizando = false;

  @override
  void initState() {
    super.initState();
    _buscar();
    // O destaque troca como um painel de notícias de TV.
    _timerDestaque = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _noticias.length < 2) return;
      setState(() => _indiceDestaque = (_indiceDestaque + 1) % _noticias.length);
    });
    // Atualiza os feeds automaticamente sem interromper a leitura.
    _timerAtualizacao = Timer.periodic(const Duration(minutes: 5), (_) {
      _buscar(silenciosa: true);
    });
  }

  @override
  void dispose() {
    _timerDestaque?.cancel();
    _timerAtualizacao?.cancel();
    _buscaCtrl.dispose();
    super.dispose();
  }

  /// Imagem de reserva por categoria: usada sempre que a capa da matéria
  /// não puder ser baixada, para o destaque e os cartões nunca ficarem vazios.
  String _capaReserva(String categoria) {
    switch (categoria) {
      case 'Nutrição':
        return 'assets/noticias/capa_nutricao.webp';
      case 'Ciência':
        return 'assets/noticias/capa_ciencia.webp';
      case 'Saúde':
        return 'assets/noticias/capa_saude.webp';
      case 'Musculação':
      default:
        return 'assets/noticias/capa_musculacao.webp';
    }
  }

  String _limpar(String s) {
    // O texto do RSS vem com o HTML escapado (&lt;a href=...&gt;): primeiro
    // desfaz o escape, depois tira as tags e desfaz de novo.
    var t = htmlUnescape(s);
    t = t.replaceAll(RegExp(r'<[^>]*>'), ' ');
    t = htmlUnescape(t);
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String htmlUnescape(String s) {
    const entidades = {'&amp;':'&','&quot;':'"','&#39;':"'",'&apos;':"'",'&lt;':'<','&gt;':'>','&#8217;':'’','&#8211;':'–','&#8220;':'“','&#8221;':'”','&nbsp;':' '};
    var out = s;
    entidades.forEach((k,v) => out = out.replaceAll(k,v));
    out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.tryParse(m[1]!) ?? 32));
    return out;
  }

  String _tag(String xml, String tag) {
    final m = RegExp('<$tag(?:\\s[^>]*)?>([\\s\\S]*?)</$tag>', caseSensitive: false).firstMatch(xml);
    if (m == null) return '';
    return _limpar(m[1]!.replaceAll('<![CDATA[', '').replaceAll(']]>', ''));
  }

  Future<List<Noticia>> _feed(String termo, String categoria, bool internacional) async {
    final q = Uri.encodeComponent('$termo when:2d');
    final uri = Uri.parse('https://news.google.com/rss/search?q=$q&hl=pt-BR&gl=BR&ceid=BR:pt-419');
    final r = await http.get(uri, headers: {'User-Agent':'MeuTreino/1.0'}).timeout(const Duration(seconds: 14));
    if (r.statusCode != 200) throw Exception('Não foi possível consultar as notícias agora.');
    final xml = utf8.decode(r.bodyBytes, allowMalformed: true);
    final items = <Noticia>[];
    for (final item in RegExp(r'<item>([\s\S]*?)</item>', caseSensitive: false).allMatches(xml)) {
      final body = item[1]!;
      final title = _tag(body, 'title');
      final link = _tag(body, 'link');
      if (title.isEmpty || link.isEmpty) continue;
      final source = _tag(body, 'source');
      var desc = _tag(body, 'description');
      final ini = title.length < 20 ? title : title.substring(0, 20);
      if (desc.toLowerCase().contains(ini.toLowerCase())) desc = ''; // só repete o título
      final date = DateTime.tryParse(_tag(body, 'pubDate')) ?? _parseData(_tag(body, 'pubDate'));
      items.add(Noticia(titulo: title, link: link, fonte: source.isEmpty ? 'Google Notícias' : source,
        resumo: desc, categoria: categoria, data: date, internacional: internacional));
    }
    return items;
  }

  DateTime? _parseData(String s) {
    try { return DateTime.parse(s); } catch (_) {}
    // Formato do RSS: "Wed, 02 Dec 2026 15:00:00 GMT"
    final m = RegExp(r'(\d{1,2})\s+(\w{3})\s+(\d{4})\s+(\d{2}):(\d{2}):(\d{2})').firstMatch(s);
    if (m == null) return null;
    const meses = ['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'];
    final mes = meses.indexOf(m[2]!.toLowerCase()) + 1;
    if (mes == 0) return null;
    return DateTime.utc(int.parse(m[3]!), mes, int.parse(m[1]!), int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6]!));
  }

  // ---------- Prévia da matéria (imagem e texto da página original) ----------
  static const _ua = 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';
  static final Map<String, Future<_Previa>> _cachePrevia = {};
  static int _ativos = 0;
  static final List<Completer<void>> _fila = [];

  Future<T> _limitado<T>(Future<T> Function() f) async {
    if (_ativos >= 3) {
      final c = Completer<void>();
      _fila.add(c);
      await c.future;
    }
    _ativos++;
    try {
      return await f();
    } finally {
      _ativos--;
      if (_fila.isNotEmpty) _fila.removeAt(0).complete();
    }
  }

  Future<_Previa> _previa(Noticia n) =>
      _cachePrevia.putIfAbsent(n.link, () => _limitado(() => _carregarPrevia(n.link)));

  /// Os links do Google Notícias são codificados; pede ao Google o endereço real.
  Future<String?> _resolverGoogle(String link) async {
    final id = RegExp(r'/articles/([^/?]+)').firstMatch(link)?[1];
    if (id == null) return null;
    final p = await http.get(
      Uri.parse('https://news.google.com/rss/articles/$id?hl=pt-BR&gl=BR&ceid=BR:pt-419'),
      headers: {'User-Agent': _ua},
    ).timeout(const Duration(seconds: 12));
    final sg = RegExp(r'data-n-a-sg="([^"]+)"').firstMatch(p.body)?[1];
    final ts = RegExp(r'data-n-a-ts="([^"]+)"').firstMatch(p.body)?[1];
    if (sg == null || ts == null) return null;
    final interno = '["garturlreq",[["X","X",["X","X"],null,null,1,1,"US:en",null,1,null,null,null,null,null,0,1],"X","X",1,[1,1,1],1,1,null,0,0,null,0],"$id",$ts,"$sg"]';
    final corpo = 'f.req=${Uri.encodeQueryComponent(jsonEncode([[['Fbv4je', interno]]]))}';
    final r = await http.post(
      Uri.parse('https://news.google.com/_/DotsSplashUi/data/batchexecute'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8', 'User-Agent': _ua},
      body: corpo,
    ).timeout(const Duration(seconds: 12));
    if (r.statusCode != 200) return null;
    final texto = utf8.decode(r.bodyBytes, allowMalformed: true);
    try {
      final lista = jsonDecode(texto.split('\n\n')[1]) as List;
      final dentro = jsonDecode((lista[0] as List)[2] as String) as List;
      final u = dentro[1] as String;
      if (u.startsWith('http')) return u;
    } catch (_) {}
    final m = RegExp(r'garturlres\\*"\s*,\s*\\*"(https?:[^"\\]+)').firstMatch(texto);
    if (m == null) return null;
    return m[1]!.replaceAll(r'\/', '/').replaceAll(r'\u003d', '=').replaceAll(r'\u0026', '&');
  }

  String? _meta(String html, List<String> nomes) {
    for (final nome in nomes) {
      final padroes = [
        RegExp(r'''<meta[^>]+(?:property|name)=["']''' + nome + r'''["'][^>]*content=["']([^"']*)["']''', caseSensitive: false),
        RegExp(r'''<meta[^>]+content=["']([^"']*)["'][^>]*(?:property|name)=["']''' + nome + r'''["']''', caseSensitive: false),
      ];
      for (final re in padroes) {
        final m = re.firstMatch(html);
        if (m != null && m[1]!.trim().isNotEmpty) return htmlUnescape(m[1]!).trim();
      }
    }
    return null;
  }

  /// Último recurso quando a página não traz og:image: a primeira imagem
  /// de conteúdo do artigo, ignorando logos, ícones, avatares e pixels.
  String? _primeiraImagem(String html, String base) {
    const ignorar = ['logo', 'icon', 'avatar', 'pixel', 'ads', 'sprite', '1x1', 'favicon'];
    for (final m in RegExp(r'''<img[^>]+src=["']([^"']+)["']''', caseSensitive: false).allMatches(html)) {
      var src = htmlUnescape(m[1]!).trim();
      if (src.isEmpty || src.startsWith('data:')) continue;
      if (ignorar.any((p) => src.toLowerCase().contains(p))) continue;
      try {
        final abs = Uri.parse(base).resolve(src).toString();
        if (abs.startsWith('http')) return abs;
      } catch (_) {}
    }
    return null;
  }

  Future<_Previa> _carregarPrevia(String link) async {
    const vazia = _Previa(null, null);
    try {
      var url = link;
      if (link.contains('news.google.com')) {
        final real = await _resolverGoogle(link);
        if (real == null) return vazia;
        url = real;
      }
      final r = await http.get(Uri.parse(url), headers: {
        'User-Agent': _ua,
        'Accept-Language': 'pt-BR,pt;q=0.9,en;q=0.7',
      }).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return vazia;
      final bytes = r.bodyBytes.length > 300000 ? r.bodyBytes.sublist(0, 300000) : r.bodyBytes;
      final html = utf8.decode(bytes, allowMalformed: true);
      var img = _meta(html, ['og:image', 'og:image:secure_url', 'twitter:image', 'twitter:image:src', 'og:image:url'])
          ?? _primeiraImagem(html, url);
      if (img != null) {
        try {
          img = Uri.parse(url).resolve(img).toString();
        } catch (_) {
          img = null;
        }
      }
      var txt = _meta(html, ['og:description', 'twitter:description', 'description']);
      if (txt != null) {
        txt = _limpar(txt);
        if (txt.length > 400) txt = '${txt.substring(0, 397)}...';
        if (txt.isEmpty) txt = null;
      }
      return _Previa(img, txt);
    } catch (_) {
      return vazia;
    }
  }

  Future<void> _buscar({bool silenciosa = false}) async {
    if (_atualizando) return;
    _atualizando = true;
    if (!silenciosa || _noticias.isEmpty) {
      if (mounted) setState(() { _carregando = true; _erro = null; });
    }
    try {
      final feeds = await Future.wait([
        _feed('fitness musculação academia treino hipertrofia', 'Musculação', false),
        _feed('nutrição esportiva creatina proteína alimentação', 'Nutrição', false),
        _feed('exercise science muscle hypertrophy sports nutrition health', 'Ciência', true),
        _feed('saúde atividade física sono recuperação', 'Saúde', false),
      ]);
      final todos = feeds.expand((e) => e).toList();
      final vistos = <String>{};
      todos.removeWhere((n) => !vistos.add(n.link));

      // Evita matérias antigas: mantém apenas notícias publicadas nas últimas 48 horas.
      final limite = DateTime.now().subtract(const Duration(hours: 48));
      todos.removeWhere((n) => n.data != null && n.data!.toLocal().isBefore(limite));
      todos.sort((a,b) => (b.data ?? DateTime(2000)).compareTo(a.data ?? DateTime(2000)));
      if (!mounted) return;
      setState(() {
        _noticias = todos;
        _indiceDestaque = 0;
        _carregando = false;
        _erro = todos.isEmpty ? 'Nenhuma notícia recente encontrada. Tente atualizar novamente.' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = _noticias.isEmpty
            ? 'Não foi possível carregar as notícias. Verifique sua conexão e tente novamente.'
            : null;
        _carregando = false;
      });
    } finally {
      _atualizando = false;
    }
  }

  List<Noticia> get _filtradas {
    var lista = _categoria == 'Todas' ? _noticias : _noticias.where((n) => n.categoria == _categoria).toList();
    final q = _busca.trim().toLowerCase();
    if (q.isNotEmpty) {
      lista = lista.where((n) =>
          n.titulo.toLowerCase().contains(q) || n.fonte.toLowerCase().contains(q)).toList();
    }
    return lista;
  }

  String _tempo(DateTime? d) {
    if (d == null) return 'Agora';
    final h = DateTime.now().difference(d.toLocal()).inHours;
    if (h < 1) return 'Há poucos minutos';
    if (h < 24) return 'Há $h h';
    return 'Há ${(h / 24).floor()} d';
  }

  Future<void> _abrir(Noticia n) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111A29),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              FutureBuilder<_Previa>(
                future: _previa(n),
                builder: (_, s) {
                  final img = s.data?.imagem;
                  final Widget capa = img == null
                      ? Image.asset(_capaReserva(n.categoria), fit: BoxFit.cover)
                      : Image.network(img, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Image.asset(_capaReserva(n.categoria), fit: BoxFit.cover));
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(aspectRatio: 16 / 9, child: capa),
                    ),
                  );
                },
              ),
              _tagPill(n.categoria),
              const SizedBox(height: 12),
              Text(n.titulo, style: const TextStyle(fontSize: 21, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white)),
              const SizedBox(height: 12),
              Text('${n.fonte}  •  ${_tempo(n.data)}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
              FutureBuilder<_Previa>(
                future: _previa(n),
                builder: (_, s) {
                  final texto = s.data?.texto ?? (n.resumo.isNotEmpty ? n.resumo : null);
                  if (texto == null) {
                    if (s.connectionState != ConnectionState.done) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 16),
                        child: LinearProgressIndicator(minHeight: 2, color: _azulNoticias, backgroundColor: Colors.white10),
                      );
                    }
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(texto, style: const TextStyle(color: Colors.white70, height: 1.45)),
                  );
                },
              ),
              const SizedBox(height: 20),
              const Text('Você será direcionado à publicação original para ler a matéria completa.', style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0A57E8),
                    foregroundColor: Colors.white,
                    iconColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: () async {
                    final u = Uri.tryParse(n.link);
                    if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.open_in_new, color: Colors.white),
                  label: const Text('Ler notícia na fonte', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tagPill(String s) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: _azulNoticias.withOpacity(.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: _azulNoticias.withOpacity(.45))), child: Text(s.toUpperCase(), style: const TextStyle(color: Color(0xFF69B5FF), fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w800)));

  /// Fundo do destaque: foto real da matéria quando existe; enquanto carrega
  /// ou se falhar, a capa de reserva da categoria, nunca o fundo vazio.
  Widget _fundoDestaque(Noticia n) => FutureBuilder<_Previa>(
        future: _previa(n),
        builder: (_, s) {
          final img = s.data?.imagem;
          final Widget foto = img == null
              ? Image.asset(_capaReserva(n.categoria), fit: BoxFit.cover)
              : Image.network(img, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Image.asset(_capaReserva(n.categoria), fit: BoxFit.cover));
          return Stack(fit: StackFit.expand, children: [
            foto,
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.2, 1.0], colors: [Color(0x33080D17), Color(0xF2080D17)]))),
          ]);
        },
      );

  Widget _destaque(Noticia n, {Key? key}) {
    final totalPontos = _noticias.length < 6 ? _noticias.length : 6;
    return GestureDetector(
      key: key,
      onTap: () => _abrir(n),
      child: Container(
        height: 250,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF182332), Color(0xFF101827), Color(0xFF080D17)]),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.18), blurRadius: 18)],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFF303846), width: 1.2),
        ),
        child: Stack(children: [
          Positioned.fill(child: _fundoDestaque(n)),
          Positioned(left: 18, right: 18, bottom: 16, child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _tagPill(n.categoria),
              const SizedBox(height: 10),
              Text(n.titulo, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.2, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('${n.internacional ? 'INTERNACIONAL' : n.fonte.toUpperCase()}  •  ${_tempo(n.data)}',
                style: const TextStyle(color: Colors.white60, fontSize: 10, letterSpacing: .7)),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(totalPontos, (i) => Container(
                  width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _indiceDestaque % totalPontos ? _azulNoticias : Colors.white38,
                  ),
                )),
              ),
            ],
          )),
        ]),
      ),
    );
  }

  /// Cartão da grade: foto em cima (real ou de reserva), título e fonte embaixo.
  Widget _cartaoGrade(Noticia n) {
    final favorita = _favoritas.contains(n.link);
    return InkWell(
      onTap: () => _abrir(n),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111927).withOpacity(.92),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withOpacity(.075)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: FutureBuilder<_Previa>(
                  future: _previa(n),
                  builder: (_, s) {
                    final img = s.data?.imagem;
                    if (img == null) return Image.asset(_capaReserva(n.categoria), fit: BoxFit.cover);
                    return Image.network(img, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Image.asset(_capaReserva(n.categoria), fit: BoxFit.cover));
                  },
                ),
              ),
            ),
            Positioned(
              top: 8, right: 8,
              child: GestureDetector(
                onTap: () => setState(() { if (!_favoritas.add(n.link)) _favoritas.remove(n.link); }),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.black.withOpacity(.45), shape: BoxShape.circle),
                  child: Icon(favorita ? Icons.bookmark : Icons.bookmark_border, color: favorita ? _azulNoticias : Colors.white, size: 17),
                ),
              ),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _tagPill(n.categoria),
              const SizedBox(height: 8),
              Text(n.titulo, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.25, fontSize: 13)),
              const SizedBox(height: 8),
              Text('${n.fonte}  •  ${_tempo(n.data)}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white54, fontSize: 10)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lista = _filtradas;
    final destaqueLink = _noticias.isEmpty ? null : _noticias[_indiceDestaque % _noticias.length].link;
    final grade = lista.where((n) => n.link != destaqueLink).take(30).toList();
    return Scaffold(backgroundColor: _fundoNoticias, body: SafeArea(child: RefreshIndicator(color: _azulNoticias, onRefresh: _buscar, child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
      SliverPadding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 120), sliver: SliverList(delegate: SliverChildListDelegate([
        Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Central Fitness', style: titulo(36)), const SizedBox(height: 4), Text('Notícias, ciência e novidades do mundo fitness', style: TextStyle(color: Colors.white.withOpacity(.56), fontSize: 11)),
          const SizedBox(height: 5),
          const Text('Destaque troca a cada 5 s  •  Atualização automática a cada 5 min',
            style: TextStyle(color: Colors.white38, fontSize: 9, letterSpacing: .2)),
        ])), const SizedBox(width: 62)]),
        const SizedBox(height: 14),
        // Busca
        Container(
          decoration: BoxDecoration(color: const Color(0xFF151D2B), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withOpacity(.08))),
          child: TextField(
            controller: _buscaCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Buscar notícias, treinos, nutrição...',
              hintStyle: TextStyle(color: Colors.white.withOpacity(.4), fontSize: 14),
              prefixIcon: const Icon(Icons.search, color: _azulNoticias),
              suffixIcon: _busca.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.close, color: Colors.white54, size: 20), onPressed: () { _buscaCtrl.clear(); setState(() => _busca = ''); }),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onChanged: (v) => setState(() => _busca = v),
          ),
        ),
        const SizedBox(height: 14),
        if (_carregando) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator(color: _azulNoticias)))
        else if (_erro != null) Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFF111927), borderRadius: BorderRadius.circular(18)), child: Column(children: [const Icon(Icons.wifi_off, color: Colors.white54, size: 30), const SizedBox(height: 8), Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)), TextButton.icon(onPressed: _buscar, icon: const Icon(Icons.refresh), label: const Text('Tentar novamente'))]))
        else if (_noticias.isNotEmpty) ...[
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 650),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            child: _destaque(
              _noticias[_indiceDestaque % _noticias.length],
              key: ValueKey(_noticias[_indiceDestaque % _noticias.length].link),
            ),
          ),
          const SizedBox(height: 22),
        ]
        else const Text('Nenhuma notícia encontrada no momento.', style: TextStyle(color: Colors.white70)),
        // Categorias: retângulos cinza pouco arredondados, como os cartões do Histórico.
        SizedBox(height: 38, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _categorias.length, separatorBuilder: (_,__) => const SizedBox(width: 8), itemBuilder: (_,i) { final c = _categorias[i]; final sel = c == _categoria; return ChoiceChip(label: Text(c), selected: sel, onSelected: (_) => setState(() => _categoria = c), selectedColor: const Color(0xFF1E3A5F), backgroundColor: const Color(0xFF151D2B), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: sel ? _azulNoticias : Colors.white12)), labelStyle: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)); })),
        const SizedBox(height: 24), Row(children: [const Expanded(child: Text('Últimas notícias', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800))), Text('${lista.length} matérias', style: const TextStyle(color: Colors.white38, fontSize: 11))]), const SizedBox(height: 14),
        if (!_carregando && _erro == null && grade.isNotEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.62),
            itemCount: grade.length,
            itemBuilder: (_, i) => _cartaoGrade(grade[i]),
          ),
        if (!_carregando && _erro == null && lista.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Não há matérias nesta categoria agora.', style: TextStyle(color: Colors.white54))),
        const SizedBox(height: 10), const Text('Notícias e links fornecidos por Google Notícias. As matérias completas permanecem nos sites das fontes originais.', style: TextStyle(color: Colors.white30, fontSize: 10, height: 1.4)),
      ])))
    ]))));
  }
}
