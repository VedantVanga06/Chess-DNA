import 'package:material_ui/material_ui.dart';

import '../../../core/theme/chess_dna_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.docType});
  final String docType;

  @override
  Widget build(BuildContext context) {
    final isPrivacy = docType == 'privacy';
    return Scaffold(
      appBar: AppBar(
        title: Text(isPrivacy ? 'Privacy Policy' : 'Third-Party Notices'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DnaSurface(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: isPrivacy
                  ? _privacyWidgets(context)
                  : _licenseWidgets(context),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _privacyWidgets(BuildContext context) => [
    Text('Local-First Privacy Policy', style: context.textStyles.headlineSmall),
    const SizedBox(height: 8),
    Text('Effective: December 2026', style: context.textStyles.bodySmall),
    const SizedBox(height: 14),
    _section(
      context,
      'No personal account required',
      'Chess DNA does not ask for your email, password, Chess.com credentials, Lichess OAuth tokens, payment details, or advertising identifiers.',
    ),
    _section(
      context,
      'Local-only storage',
      'Imported games, Stockfish evaluations, puzzle attempts, lesson progress, preferences, and coaching plans stay strictly in SQLite and SharedPreferences on your device.',
    ),
    _section(
      context,
      'Direct public API calls',
      'When you explicitly import games or refresh the daily puzzle, your device connects directly to api.chess.com or lichess.org over HTTPS. No Chess DNA backend relays or logs your requests.',
    ),
    _section(
      context,
      'Data control',
      'You can export your analytics summary JSON or permanently delete connected profiles and all local user data at any time from Settings.',
    ),
  ];

  List<Widget> _licenseWidgets(BuildContext context) => [
    Text(
      'Open-Source Licenses & Attribution',
      style: context.textStyles.headlineSmall,
    ),
    const SizedBox(height: 8),
    Text(
      'Chess DNA is distributed under the GNU General Public License v3.0 or later (GPL-3.0-or-later). Source code is available at github.com/VedantVanga06/Chess-DNA.',
      style: context.textStyles.bodyMedium,
    ),
    const SizedBox(height: 14),
    _section(
      context,
      'Stockfish 18 (package: stockfish) — GPL-3.0',
      'Local chess analysis engine compiled for Android via Dart FFI. Copyright © Stockfish developers. Modified/distributed under GPL-3.0. Optional lightweight builds download official NNUE weights from tests.stockfishchess.org with SHA-256 verification.',
    ),
    _section(
      context,
      'dartchess & chessground — GPL-3.0',
      'Chess rules engine, PGN/SAN/FEN parser, interactive chessboard UI, and bundled piece sets developed by lichess.org and contributors.',
    ),
    _section(
      context,
      'Lichess Puzzle Database — CC0 Public Domain',
      'The bundled offline pack (3,600 curated & dartchess-validated tactical puzzles) is derived from database.lichess.org/lichess_db_puzzle.csv.zst, released under Creative Commons CC0.',
    ),
    _section(
      context,
      'Lichess Chess Openings (a–e.tsv) — CC0 Public Domain',
      '3,870 ECO opening names and lines from github.com/lichess-org/chess-openings under CC0 Public Domain.',
    ),
    _section(
      context,
      'Fonts — SIL Open Font License 1.1',
      'Newsreader, Plus Jakarta Sans, and JetBrains Mono are bundled locally under SIL OFL 1.1. License texts accompany the app assets.',
    ),
    _section(
      context,
      'Accuracy Metric Attribution',
      'Win-probability and move-accuracy curves use formulas published openly by Lichess.org. They are distinct from Chess.com’s proprietary CAPS accuracy metric.',
    ),
    _section(
      context,
      'Other Permissive Packages',
      'crypto, flutter_riverpod, go_router, sqflite, http, fl_chart, file_picker, share_plus, shared_preferences, intl, collection, url_launcher, uuid (BSD/MIT/Apache-2.0).',
    ),
  ];

  Widget _section(BuildContext context, String heading, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(heading, style: context.textStyles.titleMedium),
        const SizedBox(height: 4),
        Text(body, style: context.textStyles.bodyMedium),
      ],
    ),
  );
}
