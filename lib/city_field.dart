import 'package:flutter/material.dart';

import 'municipios_mg.dart';

const _accents = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', "'": '', '’': '', '-': ' ',
};

String _normalize(String text) => text
    .toLowerCase()
    .split('')
    .map((char) => _accents[char] ?? char)
    .join()
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

final List<({String name, String key})> _cities = [
  for (final name in municipiosMg) (name: name, key: _normalize(name)),
];

/// Filtra ignorando acentos, maiúsculas, hífens e apóstrofos. Os municípios
/// que começam com o texto digitado aparecem primeiro.
List<String> searchCities(String query) {
  final key = _normalize(query);
  if (key.isEmpty) return municipiosMg;
  return [
    for (final city in _cities)
      if (city.key.startsWith(key)) city.name,
    for (final city in _cities)
      if (!city.key.startsWith(key) && city.key.contains(key)) city.name,
  ];
}

/// Campo de seleção de município de MG com pesquisa.
class CityField extends StatelessWidget {
  const CityField(
      {required this.value,
      required this.onChanged,
      this.enabled = true,
      super.key});
  final String? value;

  /// Recebe nulo quando a seleção é limpa.
  final ValueChanged<String?> onChanged;
  final bool enabled;

  Future<void> _open(BuildContext context) async {
    final city = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) => _CityPicker(selected: value),
    );
    if (city != null) onChanged(city);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          onTap: enabled ? () => _open(context) : null,
          borderRadius: BorderRadius.circular(18),
          child: InputDecorator(
            isEmpty: value == null,
            decoration: InputDecoration(
              labelText: 'Cidade (opcional)',
              enabled: enabled,
              suffixIcon: value == null
                  ? const Icon(Icons.arrow_drop_down)
                  : IconButton(
                      tooltip: 'Limpar cidade',
                      icon: const Icon(Icons.close),
                      onPressed: enabled ? () => onChanged(null) : null),
            ),
            child: value == null
                ? null
                : Text(value!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyLarge),
          ),
        ),
      );
}

class _CityPicker extends StatefulWidget {
  const _CityPicker({this.selected});
  final String? selected;

  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  List<String> _results = municipiosMg;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter(String query) {
    setState(() => _results = searchCities(query));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return FractionallySizedBox(
      heightFactor: .9,
      child: Padding(
        // Mantém a lista acima do teclado.
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: TextField(
              controller: _search,
              autofocus: true,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onChanged: _filter,
              // Enter escolhe o primeiro resultado da pesquisa.
              onSubmitted: (query) {
                if (query.trim().isNotEmpty && _results.isNotEmpty) {
                  Navigator.pop(context, _results.first);
                }
              },
              decoration: InputDecoration(
                hintText: 'Pesquisar município de MG',
                prefixIcon: Icon(Icons.search, color: primary),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpar pesquisa',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          _filter('');
                        }),
              ),
            ),
          ),
          Expanded(
            child: _results.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Nenhum município encontrado.'))
                : ListView.builder(
                    controller: _scroll,
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final city = _results[index];
                      final selected = city == widget.selected;
                      return ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 24),
                        title: Text(city),
                        selected: selected,
                        trailing: selected ? const Icon(Icons.check) : null,
                        onTap: () => Navigator.pop(context, city),
                      );
                    }),
          ),
        ]),
      ),
    );
  }
}
