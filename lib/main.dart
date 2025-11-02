import 'package:flutter/material.dart';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() {
  runApp(const TabletopDiceApp());
}

class TabletopDiceApp extends StatelessWidget {
  const TabletopDiceApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tabletop Dice Roller',
      theme: ThemeData.dark().copyWith(
        primaryColor: const Color(0xFF1a1a2e),
        scaffoldBackgroundColor: const Color(0xFF16213e),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF0f3460),
          secondary: Color(0xFFe94560),
        ),
      ),
      home: const DiceRollerScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class DiceRollerScreen extends StatefulWidget {
  const DiceRollerScreen({Key? key}) : super(key: key);

  @override
  State<DiceRollerScreen> createState() => _DiceRollerScreenState();
}

class _DiceRollerScreenState extends State<DiceRollerScreen> with SingleTickerProviderStateMixin {
  final Map<int, int> _diceCount = {4: 0, 6: 0, 8: 0, 10: 0, 12: 0, 20: 0, 100: 0};
  List<RollResult> _history = [];
  RollResult? _currentRoll;
  bool _isRolling = false;
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 10).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = prefs.getStringList('roll_history') ?? [];
    setState(() {
      _history = historyJson.map((json) => RollResult.fromJson(jsonDecode(json))).toList();
    });
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyJson = _history.map((roll) => jsonEncode(roll.toJson())).toList();
    await prefs.setStringList('roll_history', historyJson);
  }

  void _rollDice() async {
    final totalDice = _diceCount.values.reduce((a, b) => a + b);
    if (totalDice == 0) return;

    setState(() => _isRolling = true);
    _shakeController.forward(from: 0);

    await Future.delayed(const Duration(milliseconds: 500));

    final random = Random();
    final rolls = <int, List<int>>{};
    int total = 0;

    _diceCount.forEach((sides, count) {
      if (count > 0) {
        rolls[sides] = List.generate(count, (_) => random.nextInt(sides) + 1);
        total += rolls[sides]!.reduce((a, b) => a + b);
      }
    });

    final result = RollResult(
      rolls: rolls,
      total: total,
      timestamp: DateTime.now(),
    );

    setState(() {
      _currentRoll = result;
      _history.insert(0, result);
      if (_history.length > 10) _history = _history.sublist(0, 10);
      _isRolling = false;
    });

    await _saveHistory();
  }

  void _updateDiceCount(int sides, int delta) {
    setState(() {
      final newCount = (_diceCount[sides] ?? 0) + delta;
      _diceCount[sides] = newCount.clamp(0, 20);
    });
  }

  void _resetDice() {
    setState(() {
      _diceCount.updateAll((key, value) => 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tabletop Dice Roller', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        backgroundColor: const Color(0xFF0f3460),
      ),
      body: Column(
        children: [
          // Dice selectors
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: _diceCount.keys.map((sides) {
                    final count = _diceCount[sides]!;
                    return GestureDetector(
                      onTap: () => _updateDiceCount(sides, 1),
                      onLongPress: () => _updateDiceCount(sides, -1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: count > 0 ? const Color(0xFFe94560) : const Color(0xFF1a1a2e),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: count > 0 ? const Color(0xFFe94560) : Colors.white24,
                            width: 2,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'd$sides',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: count > 0 ? Colors.white : Colors.white70,
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '$count',
                                  style: const TextStyle(
                                    color: Color(0xFFe94560),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: _resetDice,
                  icon: const Icon(Icons.refresh, color: Colors.white70),
                  label: const Text(
                    'RESET ALL',
                    style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFF1a1a2e),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(color: Colors.white24),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Roll button
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: AnimatedBuilder(
              animation: _shakeAnimation,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(_shakeAnimation.value * sin(_shakeController.value * pi * 10), 0),
                  child: child,
                );
              },
              child: ElevatedButton(
                onPressed: _isRolling ? null : _rollDice,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFe94560),
                  padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  elevation: 8,
                ),
                child: Text(
                  _isRolling ? 'ROLLING...' : 'ROLL DICE',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ),
          ),

          // Current result
          if (_currentRoll != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0f3460),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFe94560).withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const Text(
                    'RESULT',
                    style: TextStyle(fontSize: 16, color: Colors.white70, letterSpacing: 2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_currentRoll!.total}',
                    style: const TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFe94560),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: _currentRoll!.rolls.entries.map((entry) {
                      return Column(
                        children: [
                          Text(
                            'd${entry.key}',
                            style: const TextStyle(fontSize: 12, color: Colors.white54),
                          ),
                          Text(
                            entry.value.join(' + '),
                            style: const TextStyle(fontSize: 14, color: Colors.white),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

          // History
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1a1a2e),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'HISTORY',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 2),
                    ),
                  ),
                  Expanded(
                    child: _history.isEmpty
                        ? const Center(
                            child: Text(
                              'No rolls yet',
                              style: TextStyle(color: Colors.white38),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _history.length,
                            itemBuilder: (context, index) {
                              final roll = _history[index];
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0f3460),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        roll.rolls.entries.map((e) => '${e.value.length}d${e.key}').join(' + '),
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                    ),
                                    Text(
                                      '= ${roll.total}',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFe94560),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RollResult {
  final Map<int, List<int>> rolls;
  final int total;
  final DateTime timestamp;

  RollResult({required this.rolls, required this.total, required this.timestamp});

  Map<String, dynamic> toJson() => {
        'rolls': rolls.map((k, v) => MapEntry(k.toString(), v)),
        'total': total,
        'timestamp': timestamp.toIso8601String(),
      };

  factory RollResult.fromJson(Map<String, dynamic> json) => RollResult(
        rolls: (json['rolls'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(int.parse(k), List<int>.from(v)),
        ),
        total: json['total'],
        timestamp: DateTime.parse(json['timestamp']),
      );
}
