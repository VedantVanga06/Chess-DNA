import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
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
          lightSquare: Color(0xFFECE7D8),
          darkSquare: Color(0xFF4E755B),
          background: SolidColorChessboardBackground(
            lightSquare: Color(0xFFECE7D8),
            darkSquare: Color(0xFF4E755B),
            coordinates: false,
          ),
          whiteCoordBackground: SolidColorChessboardBackground(
            lightSquare: Color(0xFFECE7D8),
            darkSquare: Color(0xFF4E755B),
            coordinates: true,
          ),
          blackCoordBackground: SolidColorChessboardBackground(
            lightSquare: Color(0xFFECE7D8),
            darkSquare: Color(0xFF4E755B),
            orientation: Side.black,
            coordinates: true,
          ),
          lastMove: HighlightDetails(solidColor: Color(0x7AE0B14C)),
          selected: HighlightDetails(solidColor: Color(0x88143D2C)),
          validMoves: Color(0x4D143D2C),
          validPremoves: Color(0x4D2D5A88),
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
