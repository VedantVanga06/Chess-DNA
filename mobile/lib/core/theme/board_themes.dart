import 'package:chessground/chessground.dart';
import 'package:material_ui/material_ui.dart';

/// Curated chessboard themes tuned to Chess DNA's editorial palette.
enum AppBoardTheme {
  forest('Forest', 'Signature green & ivory'),
  walnut('Walnut', 'Warm classic wood tones'),
  slate('Slate', 'Cool charcoal & stone'),
  olive('Olive', 'Tournament muted olive');

  const AppBoardTheme(this.label, this.description);
  final String label;
  final String description;

  ChessboardColorScheme get colorScheme {
    switch (this) {
      case AppBoardTheme.forest:
        return const ChessboardColorScheme(
          lightSquare: Color(0xFFEDE7D5),
          darkSquare: Color(0xFF4F755C),
          background: SolidColorChessboardBackground(
            lightSquare: Color(0xFFEDE7D5),
            darkSquare: Color(0xFF4F755C),
            coordinates: true,
          ),
          whiteCoordBackground: SolidColorChessboardBackground(
            lightSquare: Color(0xFFEDE7D5),
            darkSquare: Color(0xFF4F755C),
            coordinates: true,
          ),
          blackCoordBackground: SolidColorChessboardBackground(
            lightSquare: Color(0xFFEDE7D5),
            darkSquare: Color(0xFF4F755C),
            coordinates: true,
          ),
          lastMove: HighlightDetails(solidColor: Color(0x66D4A44C)),
          selected: HighlightDetails(solidColor: Color(0x801B4332)),
          validMoves: Color(0x451B4332),
          validPremoves: Color(0x452D5A88),
        );
      case AppBoardTheme.walnut:
        return ChessboardColorScheme.brown;
      case AppBoardTheme.slate:
        return ChessboardColorScheme.blue;
      case AppBoardTheme.olive:
        return ChessboardColorScheme.green;
    }
  }

  static AppBoardTheme fromName(String? value) => AppBoardTheme.values
      .firstWhere((e) => e.name == value, orElse: () => AppBoardTheme.forest);
}

/// Curated subset of high-legibility Lichess piece sets bundled in chessground.
const List<PieceSet> appPieceSets = [
  PieceSet.staunty,
  PieceSet.cburnett,
  PieceSet.merida,
  PieceSet.california,
  PieceSet.cardinal,
  PieceSet.maestro,
];

PieceSet pieceSetFromName(String? name) => appPieceSets.firstWhere(
  (p) => p.name == name,
  orElse: () => PieceSet.staunty,
);
