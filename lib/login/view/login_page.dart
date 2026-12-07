import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quietroom/home/view/home_page.dart';
import 'package:quietroom/home/view/quiet_room_game.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _titleFade;
  late Animation<double> _subtitleFade;
  late Animation<double> _buttonFade;
  late Animation<Offset> _titleSlide;
  bool _dailyAttempted = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    _titleFade    = CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.5, curve: Curves.easeOut));
    _titleSlide   = Tween(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.5, curve: Curves.easeOut)));
    _subtitleFade = CurvedAnimation(parent: _ctrl, curve: const Interval(0.3, 0.7, curve: Curves.easeOut));
    _buttonFade   = CurvedAnimation(parent: _ctrl, curve: const Interval(0.6, 1.0, curve: Curves.easeOut));
    _ctrl.forward();
    _checkDailyAttempt();
  }

  Future<void> _checkDailyAttempt() async {
    final attempted = await DailyChallengeService.hasAttemptedToday();
    if (mounted) setState(() => _dailyAttempted = attempted);
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  void _enterGame({bool isDailyChallenge = false}) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, anim, __) => HomePage(isDailyChallenge: isDailyChallenge),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE0EAFC), Color(0xFFCFDEF3)],
              ),
            ),
          ),

          SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SlideTransition(
                  position: _titleSlide,
                  child: FadeTransition(
                    opacity: _titleFade,
                    child: Text('QUIET ROOM',
                      style: GoogleFonts.oswald(
                        fontSize: 48, fontWeight: FontWeight.bold,
                        letterSpacing: 4, color: Colors.blueGrey[900],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                FadeTransition(
                  opacity: _subtitleFade,
                  child: Text('TACTICAL ZEN DEFENSE',
                    style: GoogleFonts.openSans(
                      fontSize: 14, letterSpacing: 2, color: Colors.blueGrey[600],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                FadeTransition(
                  opacity: _subtitleFade,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 48),
                    child: Text(
                      'Drag furniture to block the noise shards.\nProtect your sanctuary for 5 minutes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.blueGrey[400], height: 1.6),
                    ),
                  ),
                ),

                const SizedBox(height: 52),

                FadeTransition(
                  opacity: _buttonFade,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _LegendItem(color: Colors.white70, label: 'Absorb'),
                        const SizedBox(width: 20),
                        _LegendItem(color: Colors.cyanAccent, label: 'Reflect'),
                        const SizedBox(width: 20),
                        _LegendItem(color: Colors.amberAccent, label: 'Slow'),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 40),

                FadeTransition(
                  opacity: _buttonFade,
                  child: ElevatedButton(
                    onPressed: () => _enterGame(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueGrey[900],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      elevation: 10,
                    ),
                    child: const Text('ENTER THE SANCTUARY',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ),

                const SizedBox(height: 16),

                FadeTransition(
                  opacity: _buttonFade,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ElevatedButton(
                        onPressed: () => _enterGame(isDailyChallenge: true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                          elevation: 6,
                        ),
                        child: const Text('DAILY CHALLENGE',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      ),
                      if (!_dailyAttempted)
                        Positioned(
                          top: -6,
                          right: -6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text('NEW', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.black)),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 36),

                FadeTransition(
                  opacity: _buttonFade,
                  child: Text(
                    'by Ihab Ahmed  •  buymeacoffee.com/ihabahmed',
                    style: TextStyle(fontSize: 11, color: Colors.blueGrey[400]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle,
          border: Border.all(color: Colors.blueGrey.withOpacity(0.3)))),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.blueGrey[600], fontWeight: FontWeight.bold)),
      ],
    );
  }
}
