import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'state.dart';

/// Abertura do app com os arquivos HTML do Marcus INTEIROS, sem edicao,
/// em WebView local:
/// - deslogado: assets/abertura_login.html
///   (abertura_meu_treino_v5_2) — termina em "Bem-vindo de volta." com
///   Entrar com Google + Continuar sem conta;
/// - logado: assets/abertura_logado.html (abertura_logado) — mesma
///   abertura e ao fim revela a home.
///
/// Os botoes sao ligados ao fluxo real por uma ponte JS minima injetada
/// depois que a pagina carrega (o arquivo em si nao e alterado):
/// clique em #go -> canal "entrar" -> app.entrar();
/// clique em .sk -> canal "pular" -> app.pularLogin().
/// O estado "Entrando..." do proprio HTML continua valendo.
class Abertura extends StatefulWidget {
  final bool logado;
  final Widget? destino;
  final VoidCallback? aoTerminar;

  const Abertura(
      {super.key, required this.logado, this.destino, this.aoTerminar});

  @override
  State<Abertura> createState() => _AberturaEstado();
}

class _AberturaEstado extends State<Abertura> {
  late final WebViewController _web;
  Timer? _fim;
  bool _saindo = false;
  bool _carregando = false;
  bool _relogioLigado = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      // Fundo igual ao do HTML/app: sem flash branco ao abrir.
      ..setBackgroundColor(const Color(0xFF04060B))
      ..enableZoom(false)
      ..addJavaScriptChannel(
        'Abertura',
        onMessageReceived: (msg) {
          if (msg.message == 'entrar') _entrar();
          if (msg.message == 'pular') _pular();
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => _esconderExtras(),
          onPageFinished: (_) {
            _esconderExtras();
            _ligarBotoes();
            _ligarRelogio();
          },
          // Nada de navegar pra fora: a abertura e so local.
          onNavigationRequest: (req) => req.url.startsWith('file://') ||
                  req.url.startsWith('about:') ||
                  req.url.startsWith('data:')
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
        ),
      )
      ..loadFlutterAsset(widget.logado
          ? 'assets/abertura_logado.html'
          : 'assets/abertura_login.html');

  }

  /// O relogio da abertura so comeca quando a pagina carregou e a
  /// animacao do HTML esta rodando — nunca antes, senao a abertura
  /// "sai rapido" e a home aparece primeiro.
  void _ligarRelogio() {
    if (!widget.logado || _relogioLigado) return;
    _relogioLigado = true;
    // HTML logado roda render(t*1.35): o flash termina e a tela
    // inicial entra por volta de 5,6-6,2s reais. A WebView esmaece
    // sobre a home nesse trecho e sai de cena em seguida.
    _fim = Timer(const Duration(milliseconds: 5550), () {
      if (mounted) setState(() => _saindo = true);
    });
    Timer(const Duration(milliseconds: 6200), () {
      widget.aoTerminar?.call();
    });
  }

  @override
  void dispose() {
    _fim?.cancel();
    super.dispose();
  }

  /// Esconde, via injecao (arquivo intacto), o botao
  /// "Reproduzir de novo" (#re) nos dois HTML e, no logado, o
  /// placeholder "Aqui entra a tela inicial do app" (#lo .hero),
  /// pra nao piscar antes do esmaecimento pra home.
  Future<void> _esconderExtras() async {
    try {
      await _web.runJavaScript('''
        (function(){
          function limpa(){
            var st = document.getElementById('ponte-limpeza');
            if (!st && document.head) {
              st = document.createElement('style');
              st.id = 'ponte-limpeza';
              st.textContent = '#re{display:none !important} #lo .hero{display:none !important}';
              document.head.appendChild(st);
            }
            var re = document.getElementById('re');
            if (re) re.style.display = 'none';
            var hero = document.querySelector('#lo .hero');
            if (hero) hero.style.display = 'none';
          }
          limpa();
          if (!window.__ponteLimpeza) {
            window.__ponteLimpeza = setInterval(limpa, 50);
            setTimeout(function(){ clearInterval(window.__ponteLimpeza); }, 9000);
          }
        })();
      ''');
    } catch (_) {}
  }

  /// Ponte minima: so escuta os cliques dos botoes que ja existem no
  /// arquivo. Nao muda visual nem animacao.
  Future<void> _ligarBotoes() async {
    if (widget.logado) return;
    try {
      await _web.runJavaScript('''
        (function(){
          var go = document.getElementById('go');
          if (go && !go.dataset.ponte) {
            go.dataset.ponte = '1';
            go.addEventListener('click', function(){ Abertura.postMessage('entrar'); });
          }
          var sk = document.querySelector('.sk');
          if (sk && !sk.dataset.ponte) {
            sk.dataset.ponte = '1';
            sk.addEventListener('click', function(){ Abertura.postMessage('pular'); });
          }
        })();
      ''');
    } catch (_) {
      // Pagina ainda carregando: onPageFinished chama de novo se preciso.
    }
  }

  Future<void> _entrar() async {
    if (_carregando) return;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    final e = await app.entrar();
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _erro = e;
    });
    if (e != null) {
      // Devolve o botao ao estado normal do HTML.
      try {
        await _web.runJavaScript(
            "var b=document.getElementById('go'); if(b){b.classList.remove('ld'); b.lastChild.textContent='Entrar com Google';}");
      } catch (_) {}
    }
  }

  void _pular() {
    if (_carregando) return;
    app.pularLogin();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF04060B),
      child: Stack(
        children: [
          // A home so monta no esmaecimento final: antes disso a
          // abertura e a primeira e unica tela (WebView transparente
          // enquanto carrega nao pode deixar a home aparecer).
          if (widget.logado && widget.destino != null && _saindo)
            Positioned.fill(child: widget.destino!),
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: _saindo ? 0 : 1,
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOut,
              child: WebViewWidget(controller: _web),
            ),
          ),
          if (_erro != null)
            Positioned(
              left: 24,
              right: 24,
              bottom: 110,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xE61C1C1E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.redAccent.withOpacity(.5)),
                ),
                child: Text(
                  _erro!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.redAccent),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
