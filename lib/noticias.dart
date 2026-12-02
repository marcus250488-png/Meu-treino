import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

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

class NoticiasTela extends StatefulWidget {
  const NoticiasTela({super.key});
  @override
  State<NoticiasTela> createState() => _NoticiasTelaState();
}

class _NoticiasTelaState extends State<NoticiasTela> {
  static const _categorias = ['Todas', 'Musculação', 'Nutrição', 'Ciência', 'Saúde', 'Mercado'];
  String _categoria = 'Todas';
  bool _carregando = true;
  String? _erro;
  List<Noticia> _noticias = [];
  final Set<String> _favoritas = {};

  @override
  void initState() { super.initState(); _buscar(); }

  String _limpar(String s) => htmlUnescape(s.replaceAll(RegExp(r'<[^>]*>'), ' '))
      .replaceAll(RegExp(r'\s+'), ' ').trim();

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
    final q = Uri.encodeComponent(termo);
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
      final desc = _tag(body, 'description');
      final date = DateTime.tryParse(_tag(body, 'pubDate')) ?? _parseData(_tag(body, 'pubDate'));
      items.add(Noticia(titulo: title, link: link, fonte: source.isEmpty ? 'Google Notícias' : source,
        resumo: desc, categoria: categoria, data: date, internacional: internacional));
    }
    return items;
  }

  DateTime? _parseData(String s) {
    try { return DateTime.parse(s); } catch (_) { return null; }
  }

  Future<void> _buscar() async {
    setState(() { _carregando = true; _erro = null; });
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
      todos.sort((a,b) => (b.data ?? DateTime(2000)).compareTo(a.data ?? DateTime(2000)));
      if (!mounted) return;
      setState(() { _noticias = todos; _carregando = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _erro = 'Não foi possível carregar as notícias. Verifique sua conexão e tente novamente.'; _carregando = false; });
    }
  }

  List<Noticia> get _filtradas => _categoria == 'Todas' ? _noticias : _noticias.where((n) => n.categoria == _categoria).toList();
  String _tempo(DateTime? d) {
    if (d == null) return 'Agora';
    final h = DateTime.now().difference(d.toLocal()).inHours;
    if (h < 1) return 'Há poucos minutos';
    if (h < 24) return 'Há $h h';
    return 'Há ${(h / 24).floor()} d';
  }

  Future<void> _abrir(Noticia n) async {
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: const Color(0xFF111A29),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(22, 16, 22, 24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),),
        const SizedBox(height: 22), _tagPill(n.categoria), const SizedBox(height: 12),
        Text(n.titulo, style: const TextStyle(fontSize: 21, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white)),
        const SizedBox(height: 12), Text('${n.fonte}  •  ${_tempo(n.data)}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
        if (n.resumo.isNotEmpty) ...[const SizedBox(height: 16), Text(n.resumo, style: const TextStyle(color: Colors.white70, height: 1.45))],
        const SizedBox(height: 20), const Text('Você será direcionado à publicação original para ler a matéria completa.', style: TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 16), SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () async { final u = Uri.tryParse(n.link); if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication); }, icon: const Icon(Icons.open_in_new), label: const Text('Ler notícia na fonte'))),
      ]))));
  }

  Widget _tagPill(String s) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: _azulNoticias.withOpacity(.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: _azulNoticias.withOpacity(.45))), child: Text(s.toUpperCase(), style: const TextStyle(color: Color(0xFF69B5FF), fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w800)));

  Widget _destaque(Noticia n) => GestureDetector(onTap: () => _abrir(n), child: Container(height: 220, decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF123B68), Color(0xFF101827), Color(0xFF080D17)]), border: Border.all(color: _azulNoticias.withOpacity(.42)), boxShadow: [BoxShadow(color: _azulNoticias.withOpacity(.12), blurRadius: 22)]), child: Stack(children: [Positioned(right: -12, top: 2, child: Icon(Icons.fitness_center, size: 170, color: Colors.white.withOpacity(.055))), Positioned(left: 18, right: 18, bottom: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_tagPill(n.categoria), const SizedBox(height: 12), Text(n.titulo, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.2, fontWeight: FontWeight.w800)), const SizedBox(height: 10), Text('${n.internacional ? 'INTERNACIONAL' : n.fonte.toUpperCase()}  •  ${_tempo(n.data)}', style: const TextStyle(color: Colors.white60, fontSize: 10, letterSpacing: .7))]))])));

  Widget _cartao(Noticia n) => InkWell(onTap: () => _abrir(n), borderRadius: BorderRadius.circular(18), child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF111927).withOpacity(.92), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withOpacity(.075))), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 76, height: 82, decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF174B7D), Color(0xFF101827)])), child: Icon(n.categoria == 'Nutrição' ? Icons.restaurant : n.categoria == 'Saúde' ? Icons.favorite : Icons.fitness_center, color: Colors.white70, size: 30)), const SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_tagPill(n.categoria), const SizedBox(height: 8), Text(n.titulo, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, height: 1.25, fontSize: 14)), const SizedBox(height: 8), Text('${n.fonte}  •  ${_tempo(n.data)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 10))])), IconButton(onPressed: () => setState(() { if (!_favoritas.add(n.link)) _favoritas.remove(n.link); }), icon: Icon(_favoritas.contains(n.link) ? Icons.bookmark : Icons.bookmark_border, color: _favoritas.contains(n.link) ? _azulNoticias : Colors.white54, size: 20))])));

  @override
  Widget build(BuildContext context) {
    final lista = _filtradas;
    return Scaffold(backgroundColor: _fundoNoticias, body: SafeArea(child: RefreshIndicator(color: _azulNoticias, onRefresh: _buscar, child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
      SliverPadding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 120), sliver: SliverList(delegate: SliverChildListDelegate([
        Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('CENTRAL FITNESS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 23, letterSpacing: .4)), const SizedBox(height: 4), Text('Notícias, ciência e novidades do mundo fitness', style: TextStyle(color: Colors.white.withOpacity(.56), fontSize: 11))])), const SizedBox(width: 62)]),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _buscar, icon: const Icon(Icons.refresh, size: 16), label: const Text('Atualizar'), style: TextButton.styleFrom(foregroundColor: const Color(0xFF69B5FF)))),
        const SizedBox(height: 22), if (_carregando) const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator(color: _azulNoticias)))
        else if (_erro != null) Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: const Color(0xFF111927), borderRadius: BorderRadius.circular(18)), child: Column(children: [const Icon(Icons.wifi_off, color: Colors.white54, size: 30), const SizedBox(height: 8), Text(_erro!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)), TextButton.icon(onPressed: _buscar, icon: const Icon(Icons.refresh), label: const Text('Tentar novamente'))]))
        else if (_noticias.isNotEmpty) ...[_destaque(_noticias.first), const SizedBox(height: 22)]
        else const Text('Nenhuma notícia encontrada no momento.', style: TextStyle(color: Colors.white70)),
        SizedBox(height: 36, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: _categorias.length, separatorBuilder: (_,__) => const SizedBox(width: 8), itemBuilder: (_,i) { final c = _categorias[i]; final sel = c == _categoria; return ChoiceChip(label: Text(c), selected: sel, onSelected: (_) => setState(() => _categoria = c), selectedColor: _azulNoticias.withOpacity(.28), backgroundColor: const Color(0xFF151D2B), side: BorderSide(color: sel ? _azulNoticias : Colors.white12), labelStyle: TextStyle(color: sel ? Colors.white : Colors.white70, fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)); })),
        const SizedBox(height: 24), Row(children: [const Expanded(child: Text('Últimas notícias', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800))), Text('${lista.length} matérias', style: const TextStyle(color: Colors.white38, fontSize: 11))]), const SizedBox(height: 14),
        if (!_carregando && _erro == null) ...lista.skip(_categoria == 'Todas' ? 1 : 0).take(30).map(_cartao),
        if (!_carregando && _erro == null && lista.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Não há matérias nesta categoria agora.', style: TextStyle(color: Colors.white54))),
        const SizedBox(height: 10), const Text('Notícias e links fornecidos por Google Notícias. As matérias completas permanecem nos sites das fontes originais.', style: TextStyle(color: Colors.white30, fontSize: 10, height: 1.4)),
      ])))
    ]))));
  }
}
