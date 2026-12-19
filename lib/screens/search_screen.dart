import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../components/ask_sheet.dart';
import '../components/thread/thread.dart';
import '../dtos/author_dto.dart';
import '../dtos/media_title_dto.dart';
import '../navigation/routes.dart';
import '../services/author_service.dart';
import '../services/composer_search_service.dart';
import '../services/scene_repository.dart';
import '../util/pagination_seed.dart';

/// Search across people, titles and lines.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  List<AuthorDto> _people = const [];
  List<MediaTitleDto> _titles = const [];
  List<ThreadMessage> _lines = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _run(value.trim()),
    );
  }

  Future<void> _run(String q) async {
    if (q == _query) return;
    setState(() {
      _query = q;
      _loading = q.isNotEmpty;
    });
    if (q.isEmpty) {
      setState(() {
        _people = const [];
        _titles = const [];
        _lines = const [];
      });
      return;
    }
    final results = await Future.wait([
      AuthorService()
          .getAllAuthors(
            search: q,
            pageNumber: 1,
            pageSize: 6,
            seed: PaginationSeed.current,
          )
          .then((r) => r.authors)
          .catchError((_) => <AuthorDto>[]),
      SceneRepository.instance
          .searchTitles(q)
          .catchError((_) => <MediaTitleDto>[]),
      // Typed search stays on the device; the Ask sheet asks the server.
      ComposerSearchService.ask(q, limit: 6, useServer: false),
    ]);
    if (!mounted || q != _query) return;
    setState(() {
      _people = results[0] as List<AuthorDto>;
      _titles = results[1] as List<MediaTitleDto>;
      _lines = results[2] as List<ThreadMessage>;
      _loading = false;
    });
  }

  /// What's in the field now; [_query] lags it by the debounce.
  String get _currentQuery {
    final typed = _controller.text.trim();
    return typed.isEmpty ? _query : typed;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.q;
    final empty = _people.isEmpty && _titles.isEmpty && _lines.isEmpty;
    return ThreadPage(
      section: JournalSection.search,
      title: 'Search',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            // Open from the search action, settling on the focused field.
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .87, end: 1),
              duration: context.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 245),
              curve: Curves.easeOutCubic,
              builder: (_, x, child) => Transform.scale(
                scaleX: x,
                alignment: Alignment.centerRight,
                child: child,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: t.surf,
                  border: Border.all(color: t.line),
                ),
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (v) => _run(v.trim()),
                  style: context.qt.chip.copyWith(fontSize: 15),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: 'People, titles, topics…',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: t.mute,
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 28),
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (_query.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Column(
                      children: [
                        Text(
                          'Try one of these',
                          style: context.qt.sectionTitle,
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final word in const [
                              'Mandela',
                              'One Piece',
                              'Courage',
                            ])
                              SuggestionChip(
                                label: word,
                                semanticLabel: 'Search for $word',
                                onTap: () {
                                  _controller.value = TextEditingValue(
                                    text: word,
                                    selection: TextSelection.collapsed(
                                      offset: word.length,
                                    ),
                                  );
                                  _onChanged(word);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const AskForALinePrompt(
                          text: 'Or ask for a line',
                          source: AskSource.search,
                        ),
                      ],
                    ),
                  )
                else if (!_loading && empty)
                  EmptyState(
                    pill: 'Nothing for “$_query”',
                    action: AskForALinePrompt(prefill: _currentQuery),
                  )
                else ...[
                  // Right under the field: carry the query into Ask.
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: AskForALinePrompt(
                      text: 'Ask for a line about “$_query”',
                      prefill: _currentQuery,
                      source: AskSource.search,
                    ),
                  ),
                  if (_loading) const ThreadSkeleton(count: 2),
                  if (!_loading && _people.isNotEmpty) ...[
                    const SectionOverline('People'),
                    GroupedList(
                      children: [
                        for (final a in _people)
                          GroupedRow(
                            title: a.name,
                            description: '${a.quoteCount} quotes',
                            chevron: true,
                            onTap: () => context.push(Routes.author(a.slug)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (!_loading && _titles.isNotEmpty) ...[
                    const SectionOverline('Titles'),
                    GroupedList(
                      children: [
                        for (final m in _titles)
                          GroupedRow(
                            title: m.name,
                            description: m.chipMeta,
                            chevron: true,
                            onTap: () => context.push(Routes.title(m.id)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (!_loading && _lines.isNotEmpty) ...[
                    const SectionOverline('Lines'),
                    for (final m in _lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: QCard(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                          child: MessageBubble(message: m),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
