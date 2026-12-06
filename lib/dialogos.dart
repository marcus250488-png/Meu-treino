import 'package:flutter/material.dart';
import 'telas.dart';

/// Abre um painel no estilo do app (vidro escuro, borda fina e brilho),
/// com animação de zoom + subida suave na abertura.
Future<T?> mostrarPainelApp<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool fechavel = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: fechavel,
    barrierLabel: 'Fechar',
    barrierColor: Colors.black.withOpacity(.66),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (c, _, __) => SafeArea(
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              22, 22, 22, 22 + MediaQuery.of(c).viewInsets.bottom * 0),
          child: Material(color: Colors.transparent, child: builder(c)),
        ),
      ),
    ),
    transitionBuilder: (c, anim, _, child) {
      final entra = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, .05), end: Offset.zero)
              .animate(entra),
          child: ScaleTransition(
            scale: Tween<double>(begin: .88, end: 1).animate(entra),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Moldura padrão dos painéis do app.
class PainelApp extends StatelessWidget {
  final String nome;
  final String? subtitulo;
  final IconData? icone;
  final Color cor;
  final Widget child;
  const PainelApp({
    super.key,
    required this.nome,
    required this.child,
    this.subtitulo,
    this.icone,
    this.cor = kAzul,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: branco(.16)),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A2442), Color(0xFF111318), Color(0xFF0B0B0D)],
            stops: [0, .55, 1],
          ),
          boxShadow: [
            BoxShadow(
                color: cor.withOpacity(.30), blurRadius: 42, spreadRadius: -8),
            const BoxShadow(
                color: Colors.black87, blurRadius: 30, offset: Offset(0, 14)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icone != null) ...[
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: cor.withOpacity(.16),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: cor.withOpacity(.55)),
                    ),
                    child: Icon(icone, color: cor, size: 25),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nome, style: titulo(30)),
                      if (subtitulo != null)
                        Text(subtitulo!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(color: kMudo, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }
}

/// Campo de texto no visual do app.
InputDecoration campoApp(String rotulo,
    {String? dica,
    String? sufixo,
    IconData? icone,
    Widget? sufixoIcone}) =>
    InputDecoration(
      labelText: rotulo,
      hintText: dica,
      suffixText: sufixo,
      suffixIcon: sufixoIcone,
      prefixIcon: icone == null ? null : Icon(icone, size: 20),
      filled: true,
      fillColor: branco(.06),
      labelStyle: const TextStyle(color: kMudo),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: branco(.14)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: kAzul, width: 1.6),
      ),
    );

/// Linha de botões "Cancelar" + ação principal.
class BotoesPainel extends StatelessWidget {
  final String rotuloOk;
  final String rotuloCancelar;
  final bool perigo;
  final VoidCallback onOk;
  final VoidCallback onCancelar;
  const BotoesPainel(
      {super.key,
      required this.onOk,
      required this.onCancelar,
      this.rotuloOk = 'Salvar',
      this.rotuloCancelar = 'Cancelar',
      this.perigo = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            style: estiloContornoFino.copyWith(
              minimumSize: const WidgetStatePropertyAll(Size.fromHeight(50)),
            ),
            onPressed: onCancelar,
            child: Text(rotuloCancelar),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(
            style: estiloPrimario.copyWith(
              minimumSize: const WidgetStatePropertyAll(Size.fromHeight(50)),
              backgroundColor: perigo
                  ? const WidgetStatePropertyAll(Color(0xFFFF453A))
                  : null,
              textStyle: const WidgetStatePropertyAll(
                  TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            onPressed: onOk,
            child: Text(rotuloOk),
          ),
        ),
      ],
    );
  }
}

/// Confirmação no padrão dos painéis do app: título, texto e os botões
/// Cancelar + ação. Devolve true só quando a ação é confirmada.
Future<bool> confirmarApp(
  BuildContext context, {
  required String nome,
  required String texto,
  IconData? icone,
  Color cor = kAzul,
  String rotuloOk = 'Confirmar',
  String rotuloCancelar = 'Cancelar',
  bool perigo = false,
  bool fechavel = true,
}) async {
  final ok = await mostrarPainelApp<bool>(
    context,
    fechavel: fechavel,
    builder: (c) => PainelApp(
      nome: nome,
      icone: icone ?? Icons.help_outline_rounded,
      cor: perigo ? Colors.redAccent : cor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(texto, style: const TextStyle(color: kMudo, fontSize: 15)),
          const SizedBox(height: 22),
          BotoesPainel(
            rotuloOk: rotuloOk,
            rotuloCancelar: rotuloCancelar,
            perigo: perigo,
            onCancelar: () => Navigator.pop(c),
            onOk: () => Navigator.pop(c, true),
          ),
        ],
      ),
    ),
  );
  return ok == true;
}

/// Aviso simples no padrão dos painéis do app: título, texto e um botão.
Future<void> avisoApp(
  BuildContext context, {
  required String nome,
  String? subtitulo,
  required String texto,
  IconData? icone,
  Color cor = kAzul,
  String rotuloOk = 'Entendi',
}) async {
  await mostrarPainelApp<void>(
    context,
    builder: (c) => PainelApp(
      nome: nome,
      subtitulo: subtitulo,
      icone: icone,
      cor: cor,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: SingleChildScrollView(
              child: Text(texto,
                  style: const TextStyle(color: kMudo, fontSize: 15)),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: estiloPrimario.copyWith(
                minimumSize:
                    const WidgetStatePropertyAll(Size.fromHeight(50)),
                textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              onPressed: () => Navigator.pop(c),
              child: Text(rotuloOk),
            ),
          ),
        ],
      ),
    ),
  );
}

class OpcaoMenu<T> {
  final T valor;
  final IconData icone;
  final String texto;
  final String? subtitulo;
  final Color? cor;
  const OpcaoMenu(
      {required this.valor,
      required this.icone,
      required String rotulo,
      this.subtitulo,
      this.cor})
      : texto = rotulo;
}

/// Menu de opções no estilo do app (substitui o menu cinza padrão).
Future<T?> mostrarMenuApp<T>(
  BuildContext context, {
  required String nome,
  String? subtitulo,
  required List<OpcaoMenu<T>> opcoes,
}) {
  return mostrarPainelApp<T>(
    context,
    builder: (c) => PainelApp(
      nome: nome,
      subtitulo: subtitulo,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final o in opcoes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.pop(c, o.valor),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: (o.cor ?? kAzul).withOpacity(.10),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: (o.cor ?? kAzul).withOpacity(.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(o.icone, color: o.cor ?? kAzul, size: 24),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.texto,
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: o.cor ?? Colors.white)),
                            if (o.subtitulo != null) ...[
                              const SizedBox(height: 2),
                              Text(o.subtitulo!,
                                  style: const TextStyle(
                                      color: kMudo, fontSize: 12)),
                            ],
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          color: branco(.35), size: 22),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
