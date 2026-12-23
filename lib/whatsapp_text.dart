import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

const _codeBackground = Color(0xFFEAE3CE);
const _linkColor = Color(0xFF1565C0);
const _monospace = TextStyle(
    fontFamily: 'monospace',
    fontFamilyFallback: ['Courier New', 'Courier'],
    backgroundColor: _codeBackground);

final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Endereços com http(s), com www ou só o domínio, como "viewgo.com.br/app".
final _url = RegExp(
    r'(?:https?://|www\.)[^\s<>"]+'
    r'|(?:[a-z0-9-]+\.)+(?:com|net|org|app|br|me)(?![a-z0-9@.-]*@)(?![a-z0-9-])'
    r'(?:[/?#][^\s<>"]*)?',
    caseSensitive: false);
/// Telefone brasileiro com DDD (com ou sem +55/parênteses/hífen/espaços).
final _phone = RegExp(
  r'(?:\+?55[\s.-]?)?(?:\([1-9][1-9]\)|[1-9][1-9])[\s.-]?(?:9[\s.-]?\d{4}|\d{4})[\s.-]?\d{4}',
);
final _bullet = RegExp(r'^\s*[*-] +(.+)$');
final _numbered = RegExp(r'^\s*(\d{1,3}\.) +(.+)$');
final _quote = RegExp(r'^> ?(.+)$');

/// Exibe um texto com a mesma formatação das mensagens do WhatsApp:
/// *negrito*, _itálico_, ~riscado~, `código`, ```bloco```, listas, citações
/// e links clicáveis.
class WhatsAppText extends StatefulWidget {
  const WhatsAppText(this.text,
      {required this.style, required this.onLink, super.key});
  final String text;
  final TextStyle style;
  final ValueChanged<Uri> onLink;

  @override
  State<WhatsAppText> createState() => _WhatsAppTextState();
}

class _WhatsAppTextState extends State<WhatsAppText> {
  // Precisam ser descartados, por isso ficam guardados aqui.
  final _recognizers = <Uri, TapGestureRecognizer>{};

  TextStyle get style => widget.style;

  GestureRecognizer _recognizer(Uri uri) => _recognizers[uri] ??=
      TapGestureRecognizer()..onTap = () => widget.onLink(uri);

  @override
  void dispose() {
    for (final recognizer in _recognizers.values) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Nas posições ímpares ficam os trechos entre crases triplas.
    final parts = widget.text.replaceAll('\r\n', '\n').trim().split('```');
    // Sem fechamento, as crases são texto comum.
    if (parts.length.isEven) {
      final last = parts.removeLast();
      parts.last = '${parts.last}```$last';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < parts.length; i++)
          if (i.isOdd)
            _codeBlock(parts[i])
          else if (parts[i].trim().isNotEmpty)
            ..._stripLineBreaks(parts[i],
                    start: i > 0, end: i < parts.length - 1)
                .split('\n')
                .map(_line),
      ],
    );
  }

  // A quebra de linha junto ao bloco de código já é dada pelo próprio bloco.
  String _stripLineBreaks(String value,
      {required bool start, required bool end}) {
    if (start && value.startsWith('\n')) value = value.substring(1);
    if (end && value.endsWith('\n')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  Widget _codeBlock(String code) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: _codeBackground, borderRadius: BorderRadius.circular(8)),
        child: Text(code.trim(), style: style.merge(_monospace)),
      );

  Widget _line(String line) {
    final quote = _quote.firstMatch(line);
    if (quote != null) {
      return Container(
        padding: const EdgeInsets.only(left: 10),
        decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: Colors.black26, width: 3))),
        child: _rich(quote[1]!),
      );
    }
    final bullet = _bullet.firstMatch(line);
    if (bullet != null) return _listItem('•', bullet[1]!);
    final numbered = _numbered.firstMatch(line);
    if (numbered != null) return _listItem(numbered[1]!, numbered[2]!);
    return _rich(line);
  }

  Widget _listItem(String marker, String content) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(marker, style: style),
          const SizedBox(width: 8),
          Expanded(child: _rich(content)),
        ]),
      );

  // O espaço mantém a altura das linhas em branco.
  Widget _rich(String line) => Text.rich(TextSpan(
      children: whatsAppSpans(line.trim().isEmpty ? ' ' : line, style,
          recognizer: _recognizer)));
}

/// Interpreta os marcadores dentro de uma linha, inclusive combinados.
List<TextSpan> whatsAppSpans(String text, TextStyle style,
    {GestureRecognizer Function(Uri uri)? recognizer}) {
  final spans = <TextSpan>[];
  var plainStart = 0;
  var i = 0;
  while (i < text.length) {
    // Antes dos marcadores, para não alterar endereços que contenham "_".
    final link = _linkAt(text, i);
    if (link != null) {
      if (i > plainStart) {
        spans.add(TextSpan(text: text.substring(plainStart, i), style: style));
      }
      spans.add(TextSpan(
        text: link.text,
        style: style.copyWith(
            color: _linkColor,
            decorationColor: _linkColor,
            decoration: TextDecoration.combine([
              TextDecoration.underline,
              if (style.decoration != null) style.decoration!,
            ])),
        recognizer: recognizer?.call(link.uri),
      ));
      i = plainStart = i + link.text.length;
      continue;
    }
    final marker = text[i];
    final end = '*_~`'.contains(marker) ? _closing(text, i) : -1;
    if (end < 0) {
      i++;
      continue;
    }
    if (i > plainStart) {
      spans.add(TextSpan(text: text.substring(plainStart, i), style: style));
    }
    final content = text.substring(i + 1, end);
    if (marker == '`') {
      spans.add(TextSpan(text: content, style: style.merge(_monospace)));
    } else {
      spans.addAll(whatsAppSpans(
          content,
          switch (marker) {
            '*' => style.copyWith(fontWeight: FontWeight.w700),
            '_' => style.copyWith(fontStyle: FontStyle.italic),
            _ => style.copyWith(decoration: TextDecoration.lineThrough),
          },
          recognizer: recognizer));
    }
    i = plainStart = end + 1;
  }
  if (plainStart < text.length) {
    spans.add(TextSpan(text: text.substring(plainStart), style: style));
  }
  return spans;
}

/// Posição do marcador que fecha o aberto em [open], ou -1 se for texto comum
/// (por exemplo "2 * 3" ou "nome_do_arquivo").
int _closing(String text, int open) {
  final marker = text[open];
  if (open > 0 && _wordChar.hasMatch(text[open - 1])) return -1;
  if (open + 1 >= text.length ||
      text[open + 1].trim().isEmpty ||
      text[open + 1] == marker) {
    return -1;
  }
  for (var i = open + 2; i < text.length; i++) {
    if (text[i] == marker &&
        text[i - 1].trim().isNotEmpty &&
        (i + 1 == text.length || !_wordChar.hasMatch(text[i + 1]))) {
      return i;
    }
  }
  return -1;
}

/// Link (URL ou telefone WhatsApp) que começa em [start], sem a pontuação
/// que apenas encerra a frase.
({String text, Uri uri})? _linkAt(String text, int start) {
  final phone = _phoneAt(text, start);
  if (start > 0) {
    final previous = text[start - 1];
    // Evita começar no meio de uma palavra ou de um e-mail.
    if ('@.-/'.contains(previous) || _wordChar.hasMatch(previous)) return null;
  }
  var url = _url.matchAsPrefix(text, start)?[0];
  if (url == null) return phone;
  while (url!.isNotEmpty) {
    final last = url[url.length - 1];
    final closesOutside = last == ')' && !url.contains('(');
    if (!closesOutside && !'.,;:!?*~_\'"'.contains(last)) break;
    url = url.substring(0, url.length - 1);
  }
  final hasScheme = url.toLowerCase().startsWith('http');
  final uri = Uri.tryParse(hasScheme ? url : 'https://$url');
  if (uri == null || !uri.host.contains('.')) return phone;
  return (text: url, uri: uri);
}

({String text, Uri uri})? _phoneAt(String text, int start) {
  if (start > 0) {
    final previous = text[start - 1];
    if ('+/,.-@'.contains(previous) || _wordChar.hasMatch(previous)) {
      return null;
    }
  }
  final match = _phone.matchAsPrefix(text, start);
  if (match == null) return null;
  final end = match.end;
  if (end < text.length && _wordChar.hasMatch(text[end])) return null;
  final matched = match[0]!;
  final digits = matched.replaceAll(RegExp(r'\D'), '');
  final String waDigits;
  if (digits.startsWith('55') &&
      (digits.length == 12 || digits.length == 13)) {
    waDigits = digits;
  } else if (digits.length == 10 || digits.length == 11) {
    waDigits = '55$digits';
  } else {
    return null;
  }
  return (text: matched, uri: Uri.parse('https://wa.me/$waDigits'));
}
