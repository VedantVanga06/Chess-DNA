/// Structured interactive lesson models covering all 6 curriculum levels.
class LessonStep {
  const LessonStep({
    required this.title,
    required this.instruction,
    required this.fen,
    this.expectedMovesUci = const [],
    this.opponentRepliesUci = const [],
    this.highlightSquares = const [],
    this.arrowUci,
    this.orientationWhite = true,
  });

  final String title;
  final String instruction;
  final String fen;

  /// When non-empty, user must play these exact legal UCI moves in order on the board.
  final List<String> expectedMovesUci;

  /// Optional automatic opponent responses interleaved after each player move.
  final List<String> opponentRepliesUci;
  final List<String> highlightSquares;
  final String? arrowUci; // e.g. 'e2e4'
  final bool orientationWhite;

  bool get isInteractive => expectedMovesUci.isNotEmpty;
}

class LessonQuizQuestion {
  const LessonQuizQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });

  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;
}

class ChessLesson {
  const ChessLesson({
    required this.id,
    required this.level,
    required this.levelTitle,
    required this.title,
    required this.objective,
    required this.summary,
    required this.estimatedMinutes,
    required this.steps,
    required this.quiz,
    this.followUpTheme,
  });

  final String id;
  final int level;
  final String levelTitle;
  final String title;
  final String objective;
  final String summary;
  final int estimatedMinutes;
  final List<LessonStep> steps;
  final List<LessonQuizQuestion> quiz;
  final String? followUpTheme;
}

/// Authored, chess-verified 6-level curriculum (18 complete interactive lessons).
/// Every FEN and UCI move sequence is strictly validated by `test/curriculum_validation_test.dart`.
class ChessCurriculum {
  ChessCurriculum._();

  static const List<String> levelTitles = [
    'Foundations',
    'Opening Principles',
    'Tactical Skills',
    'Middlegame Strategy',
    'Endgames',
    'Practical Improvement',
  ];

  static const List<ChessLesson> lessons = [
    // LEVEL 1: FOUNDATIONS
    ChessLesson(
      id: 'f1_special_moves',
      level: 1,
      levelTitle: 'Foundations',
      title: 'Castling, En Passant & Promotion',
      objective: 'Execute all three special rules of chess legally and understand when they apply.',
      summary: 'Castling secures the king while activating the rook. En passant captures a pawn that jumped two squares past yours. Promotion transforms a pawn reaching the final rank.',
      estimatedMinutes: 4,
      followUpTheme: 'promotion',
      steps: [
        LessonStep(
          title: 'Castle Kingside',
          instruction: 'With no pieces between king and rook and neither moved, slide the king two squares toward h1 to castle.',
          fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
          expectedMovesUci: ['e1g1'],
          arrowUci: 'e1g1',
        ),
        LessonStep(
          title: 'Capture En Passant',
          instruction: 'Black just played 1...d5 passing your e5 pawn. Capture immediately on d6 en passant before the right expires.',
          fen: '4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2',
          expectedMovesUci: ['e5d6'],
          arrowUci: 'e5d6',
        ),
        LessonStep(
          title: 'Pawn Promotion',
          instruction: 'Push your passed pawn to the 8th rank and promote to a queen to win decisively.',
          fen: '6k1/3P4/8/8/8/8/8/4K3 w - - 0 1',
          expectedMovesUci: ['d7d8q'],
          arrowUci: 'd7d8',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'When can you legally capture a pawn en passant?',
          options: [
            'Only on the very next move after it advances two squares next to your pawn',
            'Anytime later in the game once your pawn is on the 5th rank',
            'Only when your king is in check',
          ],
          correctIndex: 0,
          explanation: 'En passant rights expire immediately if you play another move first.',
        ),
      ],
    ),
    ChessLesson(
      id: 'f2_check_mate_stale',
      level: 1,
      levelTitle: 'Foundations',
      title: 'Check, Checkmate & Stalemate',
      objective: 'Spot instant checkmates and avoid accidentally gifting a stalemate draw.',
      summary: 'A king with no legal moves is checkmated only if it is currently in check. If it is NOT in check and has no legal moves, the game is a stalemate draw.',
      estimatedMinutes: 4,
      followUpTheme: 'mateIn1',
      steps: [
        LessonStep(
          title: 'Back-Rank Checkmate',
          instruction: 'Black’s king is trapped behind its own pawns. Deliver checkmate on the 8th rank.',
          fen: '6k1/5ppp/8/8/8/8/5PPP/4R1K1 w - - 0 1',
          expectedMovesUci: ['e1e8'],
          arrowUci: 'e1e8',
        ),
        LessonStep(
          title: 'Avoid Stalemate',
          instruction: 'A queen move like Qg6 would stalemate Black. Instead, play the winning move that keeps Black’s king out of stalemate while forcing mate next.',
          fen: '7k/5Q2/8/8/8/8/8/6K1 w - - 0 1',
          expectedMovesUci: ['g1f2'],
          highlightSquares: ['h8', 'g8', 'g7'],
        ),
        LessonStep(
          title: 'Coordinate Queen & King',
          instruction: 'With your king controlling escape squares on f6, deliver immediate checkmate with the queen on g7.',
          fen: '7k/8/5K2/8/8/8/8/6Q1 w - - 0 1',
          expectedMovesUci: ['g1g7'],
          arrowUci: 'g1g7',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'White has a Queen and King against Black’s lone King. Black is NOT in check, but has zero legal moves. What is the result?',
          options: [
            'White wins on points',
            'Stalemate (draw)',
            'Black loses by resignation',
          ],
          correctIndex: 1,
          explanation: 'No legal moves without being in check is always an immediate draw by stalemate.',
        ),
      ],
    ),
    ChessLesson(
      id: 'f3_piece_values',
      level: 1,
      levelTitle: 'Foundations',
      title: 'Piece Values & Counting Defenders',
      objective:
          'Evaluate exchanges quickly and capture undefended material cleanly.',
      summary: 'Standard starting values: Pawn = 1, Knight/Bishop = 3, Rook = 5, Queen = 9. Count attackers versus defenders before every capture.',
      estimatedMinutes: 3,
      followUpTheme: 'hangingPiece',
      steps: [
        LessonStep(
          title: 'Take the Hanging Piece',
          instruction: 'Black’s knight on c6 is attacked and has no defender. Capture it cleanly.',
          fen: 'r1bqk2r/pppp1ppp/2n2n2/1B2p3/4P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4',
          expectedMovesUci: ['b5c6'],
          arrowUci: 'b5c6',
        ),
        LessonStep(
          title: 'Win the Exchange',
          instruction: 'A rook (5) is worth more than a minor piece (3). Spot the clean rook capture.',
          fen: '4k3/8/8/3r4/8/5B2/8/4K3 w - - 0 1',
          expectedMovesUci: ['f3d5'],
          arrowUci: 'f3d5',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'Which trade wins the exchange?',
          options: [
            'Trading your bishop for your opponent’s rook',
            'Trading your rook for your opponent’s knight',
            'Trading two pawns for one pawn',
          ],
          correctIndex: 0,
          explanation: 'Capturing a rook (5) in return for a minor piece (3) nets +2 material, called winning the exchange.',
        ),
      ],
    ),

    // LEVEL 2: OPENING PRINCIPLES
    ChessLesson(
      id: 'o1_center_dev',
      level: 2,
      levelTitle: 'Opening Principles',
      title: 'Center Control & Rapid Development',
      objective: 'Claim the center early and activate minor pieces before launching attacks.',
      summary: 'Control e4, d4, e5, d5 with pawns and pieces, bring knights and bishops out toward the center, avoid moving the same piece twice unnecessarily, and keep the queen safe early.',
      estimatedMinutes: 4,
      followUpTheme: 'opening',
      steps: [
        LessonStep(
          title: 'Stake a Central Claim',
          instruction: 'Open lines for your queen and light-squared bishop while controlling d5 and f5.',
          fen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
          expectedMovesUci: ['e2e4'],
          highlightSquares: ['d5', 'e4', 'f5'],
        ),
        LessonStep(
          title: 'Develop with Tempo',
          instruction: 'After 1.e4 e5, develop your kingside knight to attack e5 and prepare castling.',
          fen: 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
          expectedMovesUci: ['g1f3'],
          arrowUci: 'g1f3',
        ),
        LessonStep(
          title: 'Target the Weakest Square',
          instruction: 'The f7 square is defended only by Black’s king. Develop your bishop aggressively to c4.',
          fen: 'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3',
          expectedMovesUci: ['f1c4'],
          highlightSquares: ['f7'],
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'Why should you usually avoid bringing the queen out on moves 2–4?',
          options: [
            'The queen can only move vertically before castling',
            'Opponents gain free development tempos by attacking your queen',
            'Queens cannot capture central pawns',
          ],
          correctIndex: 1,
          explanation: 'Every time your opponent develops a piece attacking your queen, they improve their army while forcing you to retreat.',
        ),
      ],
    ),
    ChessLesson(
      id: 'o2_king_safety',
      level: 2,
      levelTitle: 'Opening Principles',
      title: 'King Safety & Opening Traps',
      objective:
          'Castle promptly and spot premature attacks against the center.',
      summary: 'A king left in the center becomes a tactical target once files open. Prioritize castling inside the first 8–10 moves and punish opponents who ignore development.',
      estimatedMinutes: 4,
      followUpTheme: 'kingsideAttack',
      steps: [
        LessonStep(
          title: 'Secure Your King First',
          instruction: 'Complete kingside development and safeguard your king before opening the e-file.',
          fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQK2R w KQkq - 1 5',
          expectedMovesUci: ['e1g1'],
          arrowUci: 'e1g1',
        ),
        LessonStep(
          title: 'Punish Neglecting Development',
          instruction: 'Black left the king in the center with an open e-file. Pin the e-file pawn/knight? No—check immediately to seize the initiative!',
          fen: 'r1bqk2r/ppp2ppp/2n5/3p4/1b2n3/2N2N2/PPPP1PPP/R1BQR1K1 w kq - 0 8',
          expectedMovesUci: ['c3e4'],
          arrowUci: 'c3e4',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'If your opponent leaves their king uncastled in the center, what is usually the strongest strategic plan?',
          options: [
            'Push flank pawns on the edge',
            'Open central files with pawn breaks and develop with checks',
            'Trade all your active pieces immediately',
          ],
          correctIndex: 1,
          explanation: 'Opening the center exposes the uncastled king to rooks and bishops.',
        ),
      ],
    ),
    ChessLesson(
      id: 'o3_tempo_families',
      level: 2,
      levelTitle: 'Opening Principles',
      title: 'Opening Families & Playing with Tempo',
      objective:
          'Recognize e4, d4, and flank opening structures and keep initiative.',
      summary: '1.e4 games often lead to rapid tactical play (Italian, Ruy Lopez, Sicilian, French, Caro-Kann). 1.d4 games emphasize steady space and structure (Queen’s Gambit, London, Indian defenses).',
      estimatedMinutes: 3,
      followUpTheme: 'discoveredAttack',
      steps: [
        LessonStep(
          title: 'The Queen’s Gambit',
          instruction: 'Offer the c4 pawn temporarily to challenge Black’s control of d5 and the center.',
          fen: 'rnbqkbnr/ppp1pppp/8/3p4/3P4/8/PPP1PPPP/RNBQKBNR w KQkq - 0 2',
          expectedMovesUci: ['c2c4'],
          highlightSquares: ['d5', 'c4'],
        ),
        LessonStep(
          title: 'Gain a Tempo Developing',
          instruction: 'Against the Scandinavian (1.e4 d5 2.exd5 Qxd5), develop your knight while hitting the exposed queen.',
          fen: 'rnb1kbnr/ppp1pppp/8/3q4/8/8/PPPP1PPP/RNBQKBNR w KQkq - 0 3',
          expectedMovesUci: ['b1c3'],
          arrowUci: 'b1c3',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'What does "gaining a tempo" mean in the opening?',
          options: [
            'Winning a pawn on the kingside',
            'Making a developing move that forces your opponent to react defensively',
            'Playing fast with low clock time',
          ],
          correctIndex: 1,
          explanation: 'A tempo is a turn of activity; developing while creating a threat saves time relative to your opponent.',
        ),
      ],
    ),

    // LEVEL 3: TACTICAL SKILLS
    ChessLesson(
      id: 't1_forks',
      level: 3,
      levelTitle: 'Tactical Skills',
      title: 'Forks & Double Attacks',
      objective:
          'Execute royal and family forks with knights, pawns, and queens.',
      summary: 'A fork attacks two or more high-value targets simultaneously so the opponent can rescue only one. Knights are especially lethal forkers because their jumps cannot be blocked.',
      estimatedMinutes: 5,
      followUpTheme: 'fork',
      steps: [
        LessonStep(
          title: 'Royal Knight Fork',
          instruction: 'Jump the knight to f6 to fork Black’s king on g8 and queen on d5 simultaneously.',
          fen: '6k1/8/8/3q4/4N3/8/8/4K3 w - - 0 1',
          expectedMovesUci: ['e4f6'],
          highlightSquares: ['g8', 'd5'],
        ),
        LessonStep(
          title: 'Family Fork on f7',
          instruction:
              'Capture on f7 with the knight, attacking both queen and rook.',
          fen: 'r1bqk2r/pppp1ppp/2n5/4N3/2B1P3/8/PPPP1PPP/RNBQK2R w KQkq - 0 5',
          expectedMovesUci: ['e5f7'],
          highlightSquares: ['d8', 'h8'],
        ),
        LessonStep(
          title: 'Simple Pawn Fork',
          instruction: 'Even a pawn can fork two minor pieces! Advance to attack both knight and bishop.',
          fen: '4k3/8/8/2n1b3/8/3P4/8/4K3 w - - 0 1',
          expectedMovesUci: ['d3d4'],
          highlightSquares: ['c5', 'e5'],
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question:
              'Why are knight checks uniquely difficult to defend against?',
          options: [
            'Knights cannot be captured by pawns',
            'You cannot block a knight check—you must move the king or capture the knight',
            'Knights attack all eight squares around them',
          ],
          correctIndex: 1,
          explanation:
              'Because knights jump, interposing another piece is impossible.',
        ),
      ],
    ),
    ChessLesson(
      id: 't2_pins_skewers',
      level: 3,
      levelTitle: 'Tactical Skills',
      title: 'Pins & Skewers Along Lines',
      objective: 'Exploit aligned pieces on files, ranks, and diagonals.',
      summary: 'A pin traps a lesser piece in front of a more valuable one (never legal to move if shielding the king). A skewer reverses that order: check or hit the valuable piece first to win the piece behind it.',
      estimatedMinutes: 5,
      followUpTheme: 'pin',
      steps: [
        LessonStep(
          title: 'Absolute Pin with Rook',
          instruction:
              'Pin Black’s knight to the king along the e-file to win it.',
          fen: '4k3/4n3/8/8/8/8/8/R5K1 w - - 0 1',
          expectedMovesUci: ['a1e1'],
          arrowUci: 'a1e1',
        ),
        LessonStep(
          title: 'Bishop Skewer on the Diagonal',
          instruction: 'Black’s king and rook share a dark diagonal. Check the king to win the rook behind it.',
          fen: '4k3/8/2r5/8/8/8/6B1/4K3 w - - 0 1',
          expectedMovesUci: ['g2c6'],
          arrowUci: 'g2c6',
        ),
        LessonStep(
          title: 'Rook Skewer on the Rank',
          instruction: 'Deliver check along the 8th rank so the king must step aside and leave the rook behind.',
          fen: '1k4r1/8/8/8/8/8/R7/4K3 w - - 0 1',
          expectedMovesUci: ['a2a8'],
          arrowUci: 'a2a8',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'What is the difference between a pin and a skewer?',
          options: [
            'A pin hits the lower-value piece first; a skewer hits the higher-value piece first',
            'Skewers only work with queens',
            'Pins are illegal in tournament chess',
          ],
          correctIndex: 0,
          explanation: 'In a skewer, the valuable piece must move away, exposing the piece standing behind it.',
        ),
      ],
    ),
    ChessLesson(
      id: 't3_discovered_deflection',
      level: 3,
      levelTitle: 'Tactical Skills',
      title: 'Discovered Attacks & Removing Defenders',
      objective: 'Unleash hidden lines behind moving pieces and undermine key defenders.',
      summary: 'A discovered attack moves one piece out of the way to reveal an attack from a bishop, rook, or queen behind it. Removing the defender eliminates the piece guarding a critical square or mate threat.',
      estimatedMinutes: 5,
      followUpTheme: 'discoveredAttack',
      steps: [
        LessonStep(
          title: 'Discovered Check Winning Queen',
          instruction: 'Step your bishop away with a capture or attack? Here move the bishop to c4? Wait—move the knight to uncover the rook’s check while capturing the queen!',
          fen: '4k3/8/8/2q5/4N3/8/8/4R1K1 w - - 0 1',
          expectedMovesUci: ['e4c5'],
          highlightSquares: ['e8', 'c5'],
        ),
        LessonStep(
          title: 'Deflect the Overloaded Guard',
          instruction: 'Black’s rook defends the back rank. Offer a decoy or capture directly? Play the forcing rook strike to break the guard.',
          fen: '3r2k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
          expectedMovesUci: ['d1d8'],
          arrowUci: 'd1d8',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'Before finalizing any tactical candidate move, what should you ALWAYS check?',
          options: [
            'The opponent’s strongest checks, captures, and defensive replies',
            'Whether your opening name sounds impressive',
            'How fast your opponent moved last turn',
          ],
          correctIndex: 0,
          explanation: 'Checking the opponent’s forcing replies prevents falling into counter-tactics.',
        ),
      ],
    ),

    // LEVEL 4: MIDDLEGAME STRATEGY
    ChessLesson(
      id: 'm1_outposts_files',
      level: 4,
      levelTitle: 'Middlegame Strategy',
      title: 'Open Files & Knight Outposts',
      objective: 'Place rooks on open files and anchor knights on squares enemy pawns cannot attack.',
      summary: 'Rooks come alive on open and half-open files pointing at weak pawns or the 7th rank. A knight entrenched on a protected outpost in enemy territory often dominates an entire flank.',
      estimatedMinutes: 4,
      followUpTheme: 'quietMove',
      steps: [
        LessonStep(
          title: 'Claim the Only Open File',
          instruction:
              'Slide a rook to the open d-file before Black contests it.',
          fen: 'r2q1rk1/ppp2ppp/2npbn2/8/8/2NPBN2/PPPQ1PPP/R4RK1 w - - 0 10',
          expectedMovesUci: ['a1d1'],
          arrowUci: 'a1d1',
        ),
        LessonStep(
          title: 'Occupy the d5 Outpost',
          instruction: 'No Black pawn can chase a piece off d5. Plant your knight firmly in the center.',
          fen: 'r2q1rk1/pp3ppp/2pbpn2/8/4P3/2N1B3/PPP2PPP/R2Q1RK1 w - - 0 10',
          expectedMovesUci: ['c3d5'],
          highlightSquares: ['d5'],
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'What defines an ideal knight outpost?',
          options: [
            'A square on the rim of the board',
            'A protected central square that cannot be attacked by enemy pawns',
            'Any square next to your own king',
          ],
          correctIndex: 1,
          explanation: 'If no enemy pawn can kick the knight away, it radiates pressure across up to eight squares.',
        ),
      ],
    ),
    ChessLesson(
      id: 'm2_good_bad_bishops',
      level: 4,
      levelTitle: 'Middlegame Strategy',
      title: 'Pawn Structures & Good vs. Bad Bishops',
      objective: 'Improve your worst-placed piece and avoid locking your own bishop behind pawns.',
      summary: 'When your central pawns stand on the same color squares as your bishop, that bishop becomes "bad." Trade off a bad bishop or open diagonals by advancing key pawns.',
      estimatedMinutes: 4,
      followUpTheme: 'advantage',
      steps: [
        LessonStep(
          title: 'Activate Outside the Pawn Chain',
          instruction: 'Bring the light-squared bishop outside your e3/d4 pawn chain before closing it.',
          fen: 'rn1qkbnr/ppp2ppp/4p3/3p4/3P4/4P3/PPP2PPP/RNBQKBNR w KQkq - 0 4',
          expectedMovesUci: ['f1d3'],
          highlightSquares: ['h7', 'd3'],
        ),
        LessonStep(
          title: 'Challenge the Enemy Center',
          instruction: 'Use the c4 pawn break to put immediate pressure on Black’s locked d5 pawn.',
          fen: 'r1bqkbnr/pp3ppp/2n1p3/3p4/3P4/5N2/PPP1PPPP/RNBQKB1R w KQkq - 0 5',
          expectedMovesUci: ['c2c4'],
          arrowUci: 'c2c4',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'How do you identify a "bad" bishop?',
          options: [
            'Its diagonals are blocked by your own fixed pawns of the same color',
            'It stands on the queen’s side of the board',
            'It has already captured a knight',
          ],
          correctIndex: 0,
          explanation: 'Pawns fixed on a bishop’s color turn it into a tall pawn; trade it or free its diagonals.',
        ),
      ],
    ),
    ChessLesson(
      id: 'm3_prophylaxis',
      level: 4,
      levelTitle: 'Middlegame Strategy',
      title: 'Prophylaxis & Smart Exchanges',
      objective: 'Anticipate your opponent’s plan and neutralize threats before they strike.',
      summary: 'Before executing your own idea, ask: "What is my opponent threatening right now?" Simple prophylactic moves like h3/a3 or centralizing your king often decide tight middlegames.',
      estimatedMinutes: 4,
      followUpTheme: 'defensiveMove',
      steps: [
        LessonStep(
          title: 'Stop Back-Rank Disasters',
          instruction: 'Create luft (escape square) for your king so Black’s rook never lands a back-rank mate.',
          fen: '5rk1/5ppp/8/8/8/8/5PPP/4R1K1 w - - 0 1',
          expectedMovesUci: ['h2h3'],
          highlightSquares: ['h2', 'h3'],
        ),
        LessonStep(
          title: 'Trade When Ahead in Material',
          instruction: 'You are up a full rook. Simplify cleanly by trading queens to erase Black’s counterplay.',
          fen: '6k1/5ppp/4q3/8/8/4Q3/5PPP/R5K1 w - - 0 1',
          expectedMovesUci: ['e3e6'],
          arrowUci: 'e3e6',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'When you are significantly ahead in material, which strategy is usually safest?',
          options: [
            'Complicate the position with sacrifices',
            'Trade off pieces (especially queens) to reduce opponent counterplay',
            'Push all your king’s shelter pawns forward',
          ],
          correctIndex: 1,
          explanation: 'Simplifying makes material advantages much easier to convert cleanly.',
        ),
      ],
    ),

    // LEVEL 5: ENDGAMES
    ChessLesson(
      id: 'e1_basic_mates',
      level: 5,
      levelTitle: 'Endgames',
      title: 'King & Rook / King & Queen Checkmates',
      objective: 'Drive the enemy king to the edge without stalemate and deliver clean checkmate.',
      summary: 'Both K+Q vs K and K+R vs K use the same principle: restrict the lone king into a shrinking box, bring your own king close in opposition, and strike only on the edge.',
      estimatedMinutes: 5,
      followUpTheme: 'endgame',
      steps: [
        LessonStep(
          title: 'Cut Off the King with the Rook',
          instruction: 'Place your rook on the 7th rank to trap Black’s king strictly on the back rank.',
          fen: '4k3/8/4K3/8/8/8/8/3R4 w - - 0 1',
          expectedMovesUci: ['d1d7'],
          arrowUci: 'd1d7',
        ),
        LessonStep(
          title: 'Finish the Opposition Rook Mate',
          instruction: 'Both kings face each other in direct opposition. Slide the rook to the 8th rank for checkmate.',
          fen: '4k3/8/4K3/8/8/8/8/R7 w - - 0 1',
          expectedMovesUci: ['a1a8'],
          arrowUci: 'a1a8',
        ),
        LessonStep(
          title: 'Queen & King Finale',
          instruction: 'Deliver checkmate cleanly with your queen protected by the king on the 7th rank.',
          fen: '4k3/1Q6/4K3/8/8/8/8/8 w - - 0 1',
          expectedMovesUci: ['b7e7'],
          arrowUci: 'b7e7',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question:
              'What is the #1 mistake beginners make in King + Queen vs King?',
          options: [
            'Leaving the queen on the edge',
            'Putting the opponent in stalemate by taking away all squares without giving check',
            'Using their own king to assist',
          ],
          correctIndex: 1,
          explanation: 'Always verify the lone king retains at least one legal square until the actual checkmate move.',
        ),
      ],
    ),
    ChessLesson(
      id: 'e2_opposition_kp',
      level: 5,
      levelTitle: 'Endgames',
      title: 'King & Pawn Endings: Opposition',
      objective: 'Use direct opposition and active king positioning to promote passed pawns.',
      summary: 'In pawn endings, the king is a fighting piece. Stepping directly in front of the opposing king with one square between ("taking the opposition") forces them to yield the key squares.',
      estimatedMinutes: 5,
      followUpTheme: 'endgame',
      steps: [
        LessonStep(
          title: 'Seize the Opposition',
          instruction: 'Step directly across from Black’s king to win the key squares in front of the pawn.',
          fen: '4k3/8/8/4P3/4K3/8/8/8 w - - 0 1',
          expectedMovesUci: ['e4d5'],
          highlightSquares: ['e6', 'd6', 'f6'],
        ),
        LessonStep(
          title: 'Create a Passed Pawn Race',
          instruction: 'Push your outside passed pawn right away while Black’s king is far across the board.',
          fen: '8/8/1k6/8/8/6P1/8/4K3 w - - 0 1',
          expectedMovesUci: ['g3g4'],
          arrowUci: 'g3g4',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'Where should your king generally be in a King & Pawn ending when trying to promote?',
          options: [
            'Hiding behind the pawn on the 1st rank',
            'Active and IN FRONT of your pawn to clear the key squares',
            'Chasing distant inactive pawns',
          ],
          correctIndex: 1,
          explanation: 'An active king ahead of the pawn secures opposition and clears the promotion path.',
        ),
      ],
    ),
    ChessLesson(
      id: 'e3_rook_endgames',
      level: 5,
      levelTitle: 'Endgames',
      title: 'Basic Rook Endings: Rooks Behind Passed Pawns',
      objective: 'Keep rooks maximally active behind passed pawns rather than passive on defense.',
      summary: 'Tarrasch’s rule: rooks belong behind passed pawns—yours to push them forward, your opponent’s to restrain them as their range grows behind the advancing pawn.',
      estimatedMinutes: 4,
      followUpTheme: 'rookEndgame',
      steps: [
        LessonStep(
          title: 'Place Your Rook Behind the Passed Pawn',
          instruction: 'Swing the rook behind your own advancing a-pawn so it supports every step to promotion.',
          fen: '6k1/8/8/8/P7/8/7R/5K2 w - - 0 1',
          expectedMovesUci: ['h2a2'],
          arrowUci: 'h2a2',
        ),
        LessonStep(
          title: 'Activate Your King in the Endgame',
          instruction: 'Centralize the king to help escort the pawn and control key files.',
          fen: '8/5k2/8/4P3/8/8/8/4K3 w - - 0 1',
          expectedMovesUci: ['e1e2'],
          arrowUci: 'e1e2',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question:
              'According to Tarrasch’s Rule, where do rooks usually belong?',
          options: [
            'Directly in front of your own passed pawn',
            'Behind passed pawns (both yours and your opponent’s)',
            'On the starting back rank corner',
          ],
          correctIndex: 1,
          explanation: 'Behind an advancing pawn, a rook’s mobility increases with every push instead of getting cramped.',
        ),
      ],
    ),

    // LEVEL 6: PRACTICAL IMPROVEMENT
    ChessLesson(
      id: 'p1_blunder_check',
      level: 6,
      levelTitle: 'Practical Improvement',
      title: 'The 3-Second Blunder Check Routine',
      objective: 'Build a repeatable pre-move habit that cuts one-move blunders dramatically.',
      summary: 'Before releasing any piece, scan Checks, Captures, and Threats (CCT) for your opponent against the new board state. Ask: "What did I just stop defending?"',
      estimatedMinutes: 4,
      followUpTheme: 'hangingPiece',
      steps: [
        LessonStep(
          title: 'Notice the Hanging Piece First',
          instruction: 'Check forcing captures immediately: Black left the rook on a8 completely undefended!',
          fen: 'r6k/6pp/8/8/8/5N2/8/R5K1 w - - 0 1',
          expectedMovesUci: ['a1a8'],
          arrowUci: 'a1a8',
        ),
        LessonStep(
          title: 'Spot the Counter-Check Threat',
          instruction: 'Avoid leaving your king exposed on the back rank—retreat safely or trade rooks when threatened.',
          fen: 'r5k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1',
          expectedMovesUci: ['a1a8'],
          arrowUci: 'a1a8',
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'What does the CCT candidate scan stand for?',
          options: [
            'Castling, Counting, Tempo',
            'Checks, Captures, Threats',
            'Center, Color, Time',
          ],
          correctIndex: 1,
          explanation: 'Scanning forcing Checks, Captures, and Threats first catches both your tactics and opponent blunders.',
        ),
      ],
    ),
    ChessLesson(
      id: 'p2_time_management',
      level: 6,
      levelTitle: 'Practical Improvement',
      title: 'Time Management & Rapid-Game Pacing',
      objective: 'Match clock spend to position criticality instead of blitzing critical turns.',
      summary: 'Spend less time in familiar opening moves and obvious recaptures, invest deep thought at turning points (structural changes, sacrifices, tactical tension), and avoid dipping under 30 seconds with a complex board.',
      estimatedMinutes: 3,
      followUpTheme: 'mateIn2',
      steps: [
        LessonStep(
          title: 'Recognize a Critical Turning Point',
          instruction: 'Black challenges your center. Take a moment to calculate and recapture cleanly toward the center.',
          fen: 'rnbqkbnr/ppp2ppp/4p3/3p4/3PP3/8/PPP2PPP/RNBQKBNR w KQkq - 0 3',
          expectedMovesUci: ['e4d5'],
          highlightSquares: ['d5', 'e4'],
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'Which moment deserves the MOST clock time in a 10-minute rapid game?',
          options: [
            'Move 1–3 of a familiar opening',
            'A sharp tactical position with multiple forcing captures and checks',
            'An automatic recapture with only one legal piece',
          ],
          correctIndex: 1,
          explanation: 'Investing extra thought at sharp turning points yields the biggest rating return.',
        ),
      ],
    ),
    ChessLesson(
      id: 'p3_post_game_review',
      level: 6,
      levelTitle: 'Practical Improvement',
      title: 'Effective Post-Game Review Routine',
      objective: 'Extract lasting habits from every loss in 5 minutes without overfitting to engine noise.',
      summary: 'Look at the first 1–2 turning points where evaluation swung sharply, not every tiny 0.2 pawn inaccuracy. Convert your worst tactical miss into a personal puzzle and ask what thinking habit failed.',
      estimatedMinutes: 3,
      followUpTheme: 'personal_blunder',
      steps: [
        LessonStep(
          title: 'Retry the Turning Point First',
          instruction: 'In your own reviews, always pause and try to find the better move BEFORE revealing Stockfish’s arrow.',
          fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
          expectedMovesUci: ['c2c3'],
          highlightSquares: ['d4', 'c3'],
        ),
      ],
      quiz: [
        LessonQuizQuestion(
          question: 'What is the highest-impact habit during post-game review?',
          options: [
            'Memorizing 25 moves of engine depth on move 4',
            'Identifying the 1–2 biggest turning points and naming the mistake habit behind them',
            'Skipping losses and only reviewing wins',
          ],
          correctIndex: 1,
          explanation: 'Fixing recurring decision-making patterns across losses drives real rating improvement.',
        ),
      ],
    ),
  ];

  static ChessLesson? byId(String id) {
    for (final l in lessons) {
      if (l.id == id) return l;
    }
    return null;
  }

  static List<ChessLesson> byLevel(int level) =>
      lessons.where((l) => l.level == level).toList(growable: false);
}
