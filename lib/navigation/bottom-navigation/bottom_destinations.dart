import 'package:material_ui/material_ui.dart';
import '../../components/thread/alpine.dart';

/// The five tabs, in branch order.
class TabDestination {
  final String label;
  final String tooltip;

  /// Shown beside or above the label according to available width.
  final IconData icon;

  final JournalSection section;
  const TabDestination(this.label, this.tooltip, this.icon, this.section);
}

const kTabDestinations = <TabDestination>[
  TabDestination(
    'Today',
    'Today\u2019s picks',
    Icons.home_outlined,
    JournalSection.today,
  ),
  TabDestination(
    'Scenes',
    'Lines from screen',
    Icons.movie_outlined,
    JournalSection.scenes,
  ),
  TabDestination(
    'Saved',
    'Saved things',
    Icons.bookmark_border_rounded,
    JournalSection.saved,
  ),
  TabDestination(
    'People',
    'Authors and characters',
    Icons.people_outline_rounded,
    JournalSection.people,
  ),
  TabDestination(
    'Facts',
    'True or false',
    Icons.lightbulb_outline_rounded,
    JournalSection.facts,
  ),
];
