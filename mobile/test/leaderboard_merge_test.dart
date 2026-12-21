import 'package:flutter_test/flutter_test.dart';
import 'package:funo_mobile/logic/leaderboard_merge.dart';
import 'package:funo_mobile/logic/models.dart';

import 'helpers.dart';

void main() {
  const server = [
    LeaderboardEntry(position: 1, driverId: 'b', bestLapMs: 70000, points: 25),
    LeaderboardEntry(position: 2, driverId: 'a', bestLapMs: 70000, points: 18),
  ];

  test('sin vueltas locales respeta el servidor, también en empates', () {
    final board = mergeLeaderboard(server, const []);
    expect(board.map((e) => e.driverId), ['b', 'a']);
    expect(board.any((e) => e.provisional), isFalse);
  });

  test('una vuelta local mejor sube y queda como provisional', () {
    final board = mergeLeaderboard(server, [
      testLap('1', driverId: 'a', lapMs: 69000),
      testLap('2', driverId: 'b', lapMs: 80000),
    ]);
    expect(board.first.driverId, 'a');
    expect(board.first.provisional, isTrue);
    expect(board.first.points, 25);
    expect(board.last.provisional, isFalse);
  });

  test('las rechazadas no cuentan y el puesto 11 suma 0', () {
    final board = mergeLeaderboard(const [], [
      for (var i = 0; i < 11; i++)
        testLap('$i', driverId: 'd$i', lapMs: 60000 + i),
      testLap('x', driverId: 'x', lapMs: 1, status: SyncStatus.rejected),
    ]);
    expect(board, hasLength(11));
    expect(board[9].points, 1);
    expect(board[10].points, 0);
  });
}
