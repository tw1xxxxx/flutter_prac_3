import 'dart:io';
import 'dart:math';
import 'dart:convert';

class Point2D {
  final int row;
  final int col;
  const Point2D(this.row, this.col);
}

class Ship {
  final List<Point2D> cells;
  final Set<int> hits = {};
  Ship(this.cells);

  bool contains(Point2D p) {
    for (var i = 0; i < cells.length; i++) {
      if (cells[i].row == p.row && cells[i].col == p.col) return true;
    }
    return false;
  }

  bool get isSunk => hits.length == cells.length;
}

class Board {
  final int size;
  final List<List<int>> grid;
  final List<Ship> ships = [];

  Board(this.size) : grid = List.generate(size, (_) => List.filled(size, 0));

  bool inBounds(int r, int c) => r >= 0 && r < size && c >= 0 && c < size;

  bool canPlaceShip(int r, int c, int len, bool horizontal) {
    for (var i = 0; i < len; i++) {
      final rr = r + (horizontal ? 0 : i);
      final cc = c + (horizontal ? i : 0);
      if (!inBounds(rr, cc)) return false;
      if (grid[rr][cc] != 0) return false;
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final nr = rr + dr;
          final nc = cc + dc;
          if (inBounds(nr, nc) && grid[nr][nc] == 1) return false;
        }
      }
    }
    return true;
  }

  bool placeShipManual(int r, int c, int len, bool horizontal) {
    if (!canPlaceShip(r, c, len, horizontal)) return false;
    final cells = <Point2D>[];
    for (var i = 0; i < len; i++) {
      final rr = r + (horizontal ? 0 : i);
      final cc = c + (horizontal ? i : 0);
      grid[rr][cc] = 1;
      cells.add(Point2D(rr, cc));
    }
    ships.add(Ship(cells));
    return true;
  }

  void placeShipsRandom(List<int> lengths, Random rng) {
    for (final len in lengths) {
      var placed = false;
      var attempts = 0;
      while (!placed) {
        attempts++;
        if (attempts > 1000) {
          _clear();
          attempts = 0;
        }
        final horizontal = rng.nextBool();
        final r = rng.nextInt(size);
        final c = rng.nextInt(size);
        placed = placeShipManual(r, c, len, horizontal);
      }
    }
  }

  void _clear() {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        grid[r][c] = 0;
      }
    }
    ships.clear();
  }

  String render({bool revealShips = false}) {
    final buffer = StringBuffer();
    buffer.write('   ');
    for (var c = 0; c < size; c++) {
      buffer.write('${c + 1}'.padLeft(2));
      buffer.write(' ');
    }
    buffer.writeln();
    for (var r = 0; r < size; r++) {
      final rowLabel = String.fromCharCode('A'.codeUnitAt(0) + r);
      buffer.write(' $rowLabel ');
      for (var c = 0; c < size; c++) {
        final v = grid[r][c];
        String ch;
        if (v == 2) {
          ch = 'X';
        } else if (v == 3) {
          ch = '·';
        } else if (v == 4) {
          ch = '*';
        } else if (v == 1 && revealShips) {
          ch = 'O';
        } else {
          ch = ' ';
        }
        buffer.write(' $ch ');
      }
      buffer.writeln();
    }
    return buffer.toString();
  }

  bool get allSunk => ships.every((s) => s.isSunk);

  ShotResult shoot(Point2D p) {
    if (!inBounds(p.row, p.col)) {
      return ShotResult.invalid('Выстрел вне поля.');
    }
    final v = grid[p.row][p.col];
    if (v == 2 || v == 3 || v == 4) {
      return ShotResult.invalid('Сюда уже стреляли.');
    }
    if (v == 1) {
      grid[p.row][p.col] = 2;
      final ship = _findShipAt(p);
      if (ship != null) {
        final idx = ship.cells.indexWhere(
          (c) => c.row == p.row && c.col == p.col,
        );
        ship.hits.add(idx);
        if (ship.isSunk) {
          _markAroundShip(ship);
          return ShotResult.sunk();
        }
      }
      return ShotResult.hit();
    } else {
      grid[p.row][p.col] = 3;
      return ShotResult.miss();
    }
  }

  Ship? _findShipAt(Point2D p) {
    for (final s in ships) {
      if (s.contains(p)) return s;
    }
    return null;
  }

  void _markAroundShip(Ship ship) {
    for (final cell in ship.cells) {
      for (var dr = -1; dr <= 1; dr++) {
        for (var dc = -1; dc <= 1; dc++) {
          final nr = cell.row + dr;
          final nc = cell.col + dc;
          if (inBounds(nr, nc) && grid[nr][nc] == 0) {
            grid[nr][nc] = 4;
          }
        }
      }
    }
  }
}

class ShotResult {
  final bool isHit;
  final bool isSunk;
  final bool isMiss;
  final bool isInvalid;
  final String? message;
  ShotResult._(
    this.isHit,
    this.isSunk,
    this.isMiss,
    this.isInvalid,
    this.message,
  );
  factory ShotResult.hit() =>
      ShotResult._(true, false, false, false, 'Попадание!');
  factory ShotResult.sunk() =>
      ShotResult._(true, true, false, false, 'Корабль потоплен!');
  factory ShotResult.miss() => ShotResult._(false, false, true, false, 'Мимо.');
  factory ShotResult.invalid(String msg) =>
      ShotResult._(false, false, false, true, msg);
}

abstract class Player {
  final String name;
  final Board own;
  final Board enemyFog;
  Player(this.name, this.own, this.enemyFog);

  void placeShips({
    required bool manual,
    required List<int> lengths,
    required Random rng,
  });
  Point2D getShot(Board enemy, Random rng);
}

class HumanPlayer extends Player {
  HumanPlayer(String name, Board own, Board enemyFog)
    : super(name, own, enemyFog);

  @override
  void placeShips({
    required bool manual,
    required List<int> lengths,
    required Random rng,
  }) {
    if (!manual) {
      own.placeShipsRandom(lengths, rng);
      return;
    }
    for (final len in lengths) {
      while (true) {
        stdout.writeln('\n$name, разместите корабль длиной $len.');
        stdout.writeln(own.render(revealShips: true));
        stdout.write('Введите координату начала (например, A1): ');
        final start = stdin.readLineSync();
        stdout.write('Ориентация (H/V): ');
        final ori = stdin.readLineSync();
        final parsed = InputParser.parseCoordinate(start);
        final isH =
            ori != null &&
            (ori.toUpperCase() == 'H' || ori.toUpperCase() == 'Г');
        if (parsed == null) {
          stdout.writeln('Ошибка: некорректная координата. Пример: B7');
          continue;
        }
        final ok = own.placeShipManual(parsed.row, parsed.col, len, isH);
        if (ok) break;
        stdout.writeln('Нельзя разместить здесь корабль. Попробуйте снова.');
      }
    }
  }

  @override
  Point2D getShot(Board enemy, Random rng) {
    while (true) {
      stdout.write('$name, ваш выстрел (например, A1): ');
      final s = stdin.readLineSync();
      final p = InputParser.parseCoordinate(s);
      if (p == null) {
        stdout.writeln('Ошибка ввода. Пример: C10');
        continue;
      }
      // Проверяем, не стреляли ли уже в эту клетку
      if (enemyFog.grid[p.row][p.col] == 2 ||
          enemyFog.grid[p.row][p.col] == 3 ||
          enemyFog.grid[p.row][p.col] == 4) {
        stdout.writeln('Ошибка: Сюда уже стреляли.');
        continue;
      }
      return p;
    }
  }
}

class ComputerPlayer extends Player {
  final List<Point2D> huntQueue = [];
  final Set<String> tried = {};
  ComputerPlayer(String name, Board own, Board enemyFog)
    : super(name, own, enemyFog);

  @override
  void placeShips({
    required bool manual,
    required List<int> lengths,
    required Random rng,
  }) {
    own.placeShipsRandom(lengths, rng);
  }

  @override
  Point2D getShot(Board enemy, Random rng) {
    // Проверяем очерёдность
    while (huntQueue.isNotEmpty) {
      final p = huntQueue.removeAt(0);
      final key = '${p.row}:${p.col}';
      if (!tried.contains(key) &&
          enemy.inBounds(p.row, p.col) &&
          enemyFog.grid[p.row][p.col] < 2) {
        tried.add(key);
        return p;
      }
    }
    // Если очередь пуста, выбираем случайную клетку
    final candidates = <Point2D>[];
    for (var r = 0; r < enemy.size; r++) {
      for (var c = 0; c < enemy.size; c++) {
        final k = '$r:$c';
        if (!tried.contains(k) && enemyFog.grid[r][c] < 2) {
          candidates.add(Point2D(r, c));
        }
      }
    }
    if (candidates.isEmpty) {
      for (var r = 0; r < enemy.size; r++) {
        for (var c = 0; c < enemy.size; c++) {
          final k = '$r:$c';
          if (!tried.contains(k)) {
            candidates.add(Point2D(r, c));
          }
        }
      }
    }
    final pick = candidates[rng.nextInt(candidates.length)];
    tried.add('${pick.row}:${pick.col}');
    return pick;
  }

  void onShotFeedback(Point2D p, ShotResult res, Board enemy) {
    if (res.isHit && !res.isSunk) {
      const dirs = [
        [1, 0],
        [-1, 0],
        [0, 1],
        [0, -1],
      ];
      for (final d in dirs) {
        final nr = p.row + d[0];
        final nc = p.col + d[1];
        if (enemy.inBounds(nr, nc)) {
          final key = '$nr:$nc';
          if (!tried.contains(key)) huntQueue.add(Point2D(nr, nc));
        }
      }
    }
  }
}

class InputParser {
  static Point2D? parseCoordinate(String? input) {
    if (input == null) return null;
    final s = input.trim().toUpperCase();
    if (s.isEmpty) return null;
    final letter = s.codeUnitAt(0);
    if (letter < 65 || letter > 90) return null;
    final row = letter - 65;
    final numPart = s.substring(1);
    if (numPart.isEmpty) return null;
    final colNum = int.tryParse(numPart);
    if (colNum == null) return null;
    return Point2D(row, colNum - 1);
  }
}

class Stats {
  int playerShots = 0;
  int playerHits = 0;
  int playerMisses = 0;
  int aiShots = 0;
  int aiHits = 0;
  int aiMisses = 0;
  int playerShipsDestroyed = 0;
  int aiShipsDestroyed = 0;
  int playerShipsRemaining = 0;
  int aiShipsRemaining = 0;
  int totalShips = 0;
  DateTime? gameStartTime;
  DateTime? gameEndTime;

  void recordPlayer(ShotResult r) {
    if (!r.isInvalid) {
      playerShots++;
      if (r.isHit) {
        playerHits++;
        if (r.isSunk) playerShipsDestroyed++;
      } else {
        playerMisses++;
      }
    }
  }

  void recordAI(ShotResult r) {
    if (!r.isInvalid) {
      aiShots++;
      if (r.isHit) {
        aiHits++;
        if (r.isSunk) aiShipsDestroyed++;
      } else {
        aiMisses++;
      }
    }
  }

  void setShipsCount(int total) {
    totalShips = total;
    playerShipsRemaining = total;
    aiShipsRemaining = total;
  }

  void updatePlayerShipsRemaining(int remaining) {
    playerShipsRemaining = remaining;
  }

  void updateAiShipsRemaining(int remaining) {
    aiShipsRemaining = remaining;
  }

  void startGame() {
    gameStartTime = DateTime.now();
  }

  void endGame() {
    gameEndTime = DateTime.now();
  }

  Duration? get gameDuration {
    if (gameStartTime == null || gameEndTime == null) return null;
    return gameEndTime!.difference(gameStartTime!);
  }

  String render() {
    double ph = playerShots == 0 ? 0 : (playerHits * 100 / playerShots);
    double ah = aiShots == 0 ? 0 : (aiHits * 100 / aiShots);
    return 'Статистика: Игрок — выстрелов: $playerShots, попаданий: $playerHits, промахов: $playerMisses, точность: ${ph.toStringAsFixed(1)}% | '
        'Оппонент — выстрелов: $aiShots, попаданий: $aiHits, промахов: $aiMisses, точность: ${ah.toStringAsFixed(1)}%';
  }

  String getDetailedStats(String player1Name, String player2Name) {
    final duration = gameDuration;
    final durationStr = duration != null
        ? '${duration.inMinutes}м ${duration.inSeconds % 60}с'
        : 'Неизвестно';

    return '''
=== ДЕТАЛЬНАЯ СТАТИСТИКА ИГРЫ ===
Время игры: $durationStr
Общее количество кораблей: $totalShips

$player1Name:
- Разрушено кораблей противника: $playerShipsDestroyed
- Осталось кораблей: $playerShipsRemaining
- Всего выстрелов: $playerShots
- Попаданий: $playerHits
- Промахов: $playerMisses
- Точность: ${playerShots == 0 ? 0 : (playerHits * 100 / playerShots).toStringAsFixed(1)}%

$player2Name:
- Разрушено кораблей противника: $aiShipsDestroyed
- Осталось кораблей: $aiShipsRemaining
- Всего выстрелов: $aiShots
- Попаданий: $aiHits
- Промахов: $aiMisses
- Точность: ${aiShots == 0 ? 0 : (aiHits * 100 / aiShots).toStringAsFixed(1)}%
''';
  }
}

class StatsFileManager {
  static const String statsDirectory = 'game_stats';

  static Future<void> createStatsDirectory() async {
    final directory = Directory(statsDirectory);
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
  }

  static Future<void> saveStats(
    Stats stats,
    String player1Name,
    String player2Name,
    String winnerName,
  ) async {
    await createStatsDirectory();

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')[0];
    final fileName = 'game_stats_$timestamp.txt';
    final file = File('$statsDirectory/$fileName');

    final gameData = {
      'timestamp': DateTime.now().toIso8601String(),
      'winner': winnerName,
      'player1': player1Name,
      'player2': player2Name,
      'gameDuration': stats.gameDuration?.inSeconds ?? 0,
      'totalShips': stats.totalShips,
      'player1Stats': {
        'shipsDestroyed': stats.playerShipsDestroyed,
        'shipsRemaining': stats.playerShipsRemaining,
        'shots': stats.playerShots,
        'hits': stats.playerHits,
        'misses': stats.playerMisses,
        'accuracy': stats.playerShots == 0
            ? 0
            : (stats.playerHits * 100 / stats.playerShots),
      },
      'player2Stats': {
        'shipsDestroyed': stats.aiShipsDestroyed,
        'shipsRemaining': stats.aiShipsRemaining,
        'shots': stats.aiShots,
        'hits': stats.aiHits,
        'misses': stats.aiMisses,
        'accuracy': stats.aiShots == 0
            ? 0
            : (stats.aiHits * 100 / stats.aiShots),
      },
    };

    final content =
        '''
=== СТАТИСТИКА ИГРЫ МОРСКОЙ БОЙ ===
Дата и время: ${DateTime.now().toString()}
Победитель: $winnerName
Длительность игры: ${stats.gameDuration?.inMinutes ?? 0}м ${(stats.gameDuration?.inSeconds ?? 0) % 60}с

${stats.getDetailedStats(player1Name, player2Name)}

=== JSON ДАННЫЕ ===
${const JsonEncoder.withIndent('  ').convert(gameData)}
''';

    await file.writeAsString(content, encoding: utf8);
    print('\nСтатистика сохранена в файл: $statsDirectory/$fileName');
  }
}

class Game {
  final int size;
  final List<int> shipLengths;
  final Random rng;
  Game({this.size = 10, List<int>? shipLengths, Random? rng})
    : shipLengths = shipLengths ?? [4, 3, 3, 2, 2, 2, 1, 1, 1, 1],
      rng = rng ?? Random();

  Future<void> start() async {
    stdout.writeln('Морской бой — режимы:');
    stdout.writeln('1) Игрок против ИИ');
    stdout.writeln('2) Игрок против Игрока');
    stdout.write('Выберите режим (1/2): ');
    final mode = stdin.readLineSync();
    final pvp = mode != null && mode.trim() == '2';

    while (true) {
      final stats = Stats();
      final p1 = HumanPlayer('Игрок 1', Board(size), Board(size));
      final p2 = pvp
          ? HumanPlayer('Игрок 2', Board(size), Board(size))
          : ComputerPlayer('Компьютер', Board(size), Board(size));

      _setupPlayer(p1);
      _setupPlayer(p2);

      // Инициализация статистики
      stats.setShipsCount(shipLengths.length);
      stats.startGame();

      stdout.writeln('\nРасстановка завершена. Начинаем игру!');
      final winner = _gameLoop(p1, p2, stats);

      // Завершение игры и обновление статистики
      stats.endGame();
      stats.updatePlayerShipsRemaining(
        p1.own.ships.where((s) => !s.isSunk).length,
      );
      stats.updateAiShipsRemaining(p2.own.ships.where((s) => !s.isSunk).length);

      stdout.writeln('\nПобедил: ${winner.name}!');
      stdout.writeln(stats.render());
      stdout.writeln(stats.getDetailedStats(p1.name, p2.name));

      // Сохранение статистики в файл
      try {
        await StatsFileManager.saveStats(stats, p1.name, p2.name, winner.name);
      } catch (e) {
        stdout.writeln('Ошибка при сохранении статистики: $e');
      }

      stdout.write('\nСыграть ещё раз? (Y/N): ');
      final again = stdin.readLineSync();
      if (again == null || again.trim().toUpperCase() != 'Y') break;
    }
  }

  void _setupPlayer(Player p) {
    if (p is HumanPlayer) {
      stdout.writeln('\n${p.name}: расстановка кораблей.');
      stdout.write('Выберите способ (R — случайно, M — вручную): ');
      final s = stdin.readLineSync();
      final manual = s != null && s.toUpperCase() == 'M';
      p.placeShips(manual: manual, lengths: shipLengths, rng: rng);
    } else {
      p.placeShips(manual: false, lengths: shipLengths, rng: rng);
    }
  }

  Player _gameLoop(Player a, Player b, Stats stats) {
    var current = a;
    var enemy = b;
    while (true) {
      stdout.writeln('\nХод: ${current.name}');
      stdout.writeln('Поле противника:');
      stdout.writeln(enemy.enemyFog.render());
      final shot = current.getShot(enemy.own, rng);
      final res = enemy.own.shoot(shot);
      if (res.isInvalid) {
        stdout.writeln('Ошибка: ${res.message}');
        continue;
      }
      _applyFog(current.enemyFog, shot, res, enemy.own);
      if (current is HumanPlayer) {
        stats.recordPlayer(res);
      } else {
        stats.recordAI(res);
      }
      stdout.writeln(res.message);
      if (enemy.own.allSunk) {
        return current;
      }
      if (current is ComputerPlayer) {
        current.onShotFeedback(shot, res, enemy.own);
      }
      final tmp = current;
      current = enemy;
      enemy = tmp;
    }
  }

  void _applyFog(Board fog, Point2D p, ShotResult r, Board own) {
    if (r.isHit) {
      fog.grid[p.row][p.col] = 2;
      if (r.isSunk) {
        for (var r = 0; r < fog.size; r++) {
          for (var c = 0; c < fog.size; c++) {
            if (own.grid[r][c] == 4 && fog.grid[r][c] == 0) {
              fog.grid[r][c] = 4;
            }
          }
        }
      }
    } else if (r.isMiss) {
      fog.grid[p.row][p.col] = 3;
    }
  }
}

void main() async {
  final game = Game();
  await game.start();
}
