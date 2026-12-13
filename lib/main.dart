import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'features/cards/card_order.dart';
import 'features/learn/learn_word.dart';
import 'features/favorites/favorites.dart';
import 'features/learn/random_learn_page.dart';
import 'features/auth/auth.dart';
import 'features/auth/sign_in.dart';
import 'features/auth/web_landing.dart';
import 'core/services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'features/game/word_game_setting.dart';
import 'features/learn/my_words.dart';
import 'features/verbs/learn_verbs.dart';
import 'features/translate/translate_learn.dart';
import 'features/library/library_page.dart';
import 'features/review/review_today_card.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await migrateCardOrderLocal();
  await ThemeController.instance.load();
  runApp(const MyApp());
}


class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.mode,
      builder: (context, themeMode, _) {
        return MaterialApp(
          title: 'Kelime Ezberleme',
          debugShowCheckedModeBanner: false,
          scrollBehavior: const _AppScrollBehavior(),
          builder: (context, child) {
            return child ?? const SizedBox.shrink();
          },
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF42A5F5), brightness: Brightness.light),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFFF7F9FC),
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Colors.white,
              selectedItemColor: Color(0xFF1976D2),
              unselectedItemColor: Color(0xFF90A4AE),
              showUnselectedLabels: true,
              type: BottomNavigationBarType.fixed,
            ),
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF90CAF9), brightness: Brightness.dark),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF121212),
            cardColor: const Color(0xFF1E1E1E),
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Color(0xFF1A1A1A),
              selectedItemColor: Color(0xFF90CAF9),
              unselectedItemColor: Color(0xFF7A8A99),
              showUnselectedLabels: true,
              type: BottomNavigationBarType.fixed,
            ),
          ),
          themeMode: themeMode,
          home: const _AuthGate(),
        );
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  Timer? _usageTimer;
  int _todaySecs = 0;
  String _todayKey = '';

  final List<Widget> _screens = [
    const LearnWordsScreen(),
    const FavoritesLevelSelector(),
    const RandomLearnScreen(),
    const LibraryPage(),
    const AuthScreen(),
  ];

  void _setTab(int index) => setState(() => _currentIndex = index);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: Column(
          children: [
            _WebTopBar(currentIndex: _currentIndex, onTap: _setTab),
            Expanded(child: _screens[_currentIndex]),
          ],
        ),
      );
    }

    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.book),
            label: 'Öğren',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite),
            label: 'Favoriler',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.shuffle),
            label: 'Random Öğren',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.local_library),
            label: 'Kütüphanem',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Hesabım',
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _initUsageTracking();
  }

  @override
  void dispose() {
    _usageTimer?.cancel();
    super.dispose();
  }

  Future<void> _initUsageTracking() async {
    final prefs = await SharedPreferences.getInstance();
    final now = _trNow();
    _todayKey = _ymd(now);

    // Gün değişmişse günlük sayaç sıfırla
    final storedDate = prefs.getString('stats_today_date');
    if (storedDate != _todayKey) {
      await prefs.setInt('stats_today_secs', 0);
      await prefs.setString('stats_today_date', _todayKey);
    }
    _todaySecs = prefs.getInt('stats_today_secs') ?? 0;

    // Aylık/Yıllık reset: Splash'te de var, burada da güvence
    final lastMonth = prefs.getString('stats_last_month') ?? '';
    final currentMonth = '${now.year}-${now.month}';
    if (lastMonth != currentMonth) {
      await prefs.setInt('stats_monthly_count', 0);
      await prefs.setString('stats_last_month', currentMonth);
    }
    final lastYear = prefs.getInt('stats_last_year') ?? 0;
    if (lastYear != now.year) {
      await prefs.setInt('stats_yearly_count', 0);
      await prefs.setInt('stats_last_year', now.year);
    }

    _usageTimer?.cancel();
    _usageTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tickUsage());
  }

  Future<void> _tickUsage() async {
    final prefs = await SharedPreferences.getInstance();
    final now = _trNow();
    final keyNow = _ymd(now);
    if (keyNow != _todayKey) {
      // yeni gün başladı
      _todayKey = keyNow;
      _todaySecs = 0;
      await prefs.setString('stats_today_date', _todayKey);
      await prefs.setInt('stats_today_secs', _todaySecs);
    }

    _todaySecs += 1;
    await prefs.setInt('stats_today_secs', _todaySecs);

    // 15 dk (900 sn) eşiği ve günde 1 kez artış
    final lastCountedDay = prefs.getString('stats_last_counted_day');
    if (_todaySecs >= 900 && lastCountedDay != _todayKey) {
      final m = (prefs.getInt('stats_monthly_count') ?? 0) + 1;
      final y = (prefs.getInt('stats_yearly_count') ?? 0) + 1;
      await prefs.setInt('stats_monthly_count', m);
      await prefs.setInt('stats_yearly_count', y);
      await prefs.setString('stats_last_counted_day', _todayKey);
      // Buluta gönder
      SyncService().syncAll();
    }
  }

  String _ymd(DateTime d) => '${d.year}-${d.month}-${d.day}';

  DateTime _trNow() {
    final utc = DateTime.now().toUtc();
    return utc.add(const Duration(hours: 3));
  }
}

class LearnWordsScreen extends StatelessWidget {
  const LearnWordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: kIsWeb ? null : AppBar(
        title: const Text('Ders'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (context, mode, _) {
              final isDark = mode == ThemeMode.dark;
              return IconButton(
                tooltip: isDark ? 'Açık moda geç' : 'Koyu moda geç',
                icon: Icon(isDark ? Icons.dark_mode : Icons.light_mode),
                onPressed: ThemeController.instance.toggle,
              );
            },
          ),
        ],
      ),
      body: kIsWeb
          ? _buildWebBody(context)
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _buildMenuItems(context),
                ),
              ),
            ),
    );
  }

  Widget _buildLevelButton(
    BuildContext context,
    String title,
    String subtitle,
    Color color,
    VoidCallback onTap,
  ) {
    return Card(
      elevation: 4,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: LinearGradient(
              colors: [color.withOpacity(0.1), color.withOpacity(0.05)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Icon(
                  Icons.school,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              _buildMyBoxAction(context, title),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMyBoxAction(BuildContext context, String title) {
    // Sadece seviyeli öğren kartlarında (A1-A2/B1-B2/C1-C2) "Kelime Kutum" göster
    String? levelLetter;
    if (title.startsWith('A1-A2')) levelLetter = 'A';
    else if (title.startsWith('B1-B2')) levelLetter = 'B';
    else if (title.startsWith('C1-C2')) levelLetter = 'C';
    else {
      // Diğer kartlarda (örn. Cümle Çevir, Kelime Oyunu, Düzensiz Fiiller) sadece ok göster
      return Icon(Icons.arrow_forward_ios, color: Colors.grey[600]);
    }

    String? tooltipLabel;
    Color color = Colors.grey;
    if (levelLetter == 'A') { tooltipLabel = 'A seviye Kelime Kutum'; color = Colors.green; }
    if (levelLetter == 'B') { tooltipLabel = 'B seviye Kelime Kutum'; color = Colors.orange; }
    if (levelLetter == 'C') { tooltipLabel = 'C seviye Kelime Kutum'; color = Colors.red; }

    return Tooltip(
      message: tooltipLabel,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MyWordsPage(levelLetter: levelLetter!),
            ),
          );
        },
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withOpacity(0.95), color.withOpacity(0.7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
              const SizedBox(width: 10),
              const Text(
                'Kelime \nKutum',
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToWordStudy(BuildContext context, String level) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LearnWordPage(level: level),
      ),
    );
  }

  List<Widget> _buildMenuItems(BuildContext context) {
    return [
      const ReviewTodayCard(),
      const SizedBox(height: 20),
      const Text(
        'Seviye Seçin',
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      _buildLevelButton(context, 'A1-A2 Kelime', 'Başlangıç Seviyesi', Colors.green,
          () => _navigateToWordStudy(context, 'A1-A2')),
      const SizedBox(height: 12),
      _buildLevelButton(context, 'B1-B2 Kelime', 'Orta Seviye', Colors.orange,
          () => _navigateToWordStudy(context, 'B1-B2')),
      const SizedBox(height: 12),
      _buildLevelButton(context, 'C1-C2 Kelime', 'İleri Seviye', Colors.red,
          () => _navigateToWordStudy(context, 'C1-C2')),
      const SizedBox(height: 12),
      _buildLevelButton(context, 'Kelime Oyunu', 'Seviyeni seç ve başla', Colors.blue, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const WordGameSettingPage()));
      }),
      const SizedBox(height: 12),
      _buildLevelButton(context, 'Düzensiz Fiiller', 'İngilizce düzensiz fiiller', Colors.teal, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const LearnVerbsPage()));
      }),
      const SizedBox(height: 12),
      _buildLevelButton(context, 'Cümle Çevir', 'Kendini test et', Colors.indigo, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const TranslateLearnPage()));
      }),
    ];
  }

  Widget _buildWebBody(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 800) {
          return _WebHomePage(
            cardData: _webCardData(context),
            header: const ReviewTodayCard(),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _buildMenuItems(context),
          ),
        );
      },
    );
  }
  List<_WebCardData> _webCardData(BuildContext context) {
    return [
      _WebCardData('A1-A2 Kelime', 'Başlangıç Seviyesi', Colors.green, Icons.school,
          () => _navigateToWordStudy(context, 'A1-A2'), 'A'),
      _WebCardData('B1-B2 Kelime', 'Orta Seviye', Colors.orange, Icons.school,
          () => _navigateToWordStudy(context, 'B1-B2'), 'B'),
      _WebCardData('C1-C2 Kelime', 'İleri Seviye', Colors.red, Icons.school,
          () => _navigateToWordStudy(context, 'C1-C2'), 'C'),
      _WebCardData('Kelime Oyunu', 'Seviyeni seç ve başla', Colors.blue, Icons.games, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const WordGameSettingPage()));
      }, null),
      _WebCardData('Düzensiz Fiiller', 'İngilizce düzensiz fiiller', Colors.teal, Icons.format_list_bulleted, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const LearnVerbsPage()));
      }, null),
      _WebCardData('Cümle Çevir', 'Kendini test et', Colors.indigo, Icons.translate, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const TranslateLearnPage()));
      }, null),
    ];
  }
}

/// Random sekmesi: seviye ilerlemeli kart desteleri (bkz. random_learn_page.dart).
class RandomLearnScreen extends StatelessWidget {
  const RandomLearnScreen({super.key});

  @override
  Widget build(BuildContext context) => const RandomHomeScreen();
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Favoriler'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.favorite_border,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'Henüz favori kelime yok',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Kelime çalışırken beğendiğiniz kelimeleri favorilere ekleyebilirsiniz',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  String? _lastSyncedUid;

  void _ensureSynced(User user) {
    if (_lastSyncedUid == user.uid) return;
    _lastSyncedUid = user.uid;
    Future.microtask(() async {
      await SyncService().reconcileFromRemoteIfLocalEmpty();
      await SyncService().syncAll();
    });
  }

  Future<void> _setLocalPending(String uid, bool pending) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('waiting_list_pending_$uid', pending);
    } catch (_) {}
  }

  Future<bool> _getLocalPending(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('waiting_list_pending_$uid') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AuthFlowGuard.isSigningUp,
      builder: (context, isSigningUp, _) {
        if (isSigningUp) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnapshot) {
            if (authSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            final user = authSnapshot.data;
            if (user == null) {
              _lastSyncedUid = null;
              // Web'de tanıtım + giriş sayfası, mobilde sade giriş ekranı.
              if (kIsWeb) return const WebLandingPage();
              return const SignInPage(
                popOnSuccess: false,
                showSignUpAction: true,
              );
            }
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('admins')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, adminSnapshot) {
                if (adminSnapshot.data?.exists == true) {
                  _setLocalPending(user.uid, false);
                  _ensureSynced(user);
                  return const MainScreen();
                }
                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('waiting_list')
                      .doc(user.uid)
                      .snapshots(),
                  builder: (context, waitSnapshot) {
                    if (waitSnapshot.connectionState == ConnectionState.waiting &&
                        !waitSnapshot.hasData) {
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (waitSnapshot.hasError) {
                      return FutureBuilder<bool>(
                        future: _getLocalPending(user.uid),
                        builder: (context, localSnap) {
                          if (localSnap.connectionState != ConnectionState.done) {
                            return const Scaffold(
                              body: Center(child: CircularProgressIndicator()),
                            );
                          }
                          if (localSnap.data == true) {
                            return WaitingListPage(user: user);
                          }
                          _ensureSynced(user);
                          return const MainScreen();
                        },
                      );
                    }

                    final doc = waitSnapshot.data;
                    if (doc != null && doc.exists) {
                      final status = doc.data()?['status']?.toString() ?? 'pending';
                      if (status != 'approved') {
                        _setLocalPending(user.uid, true);
                        return WaitingListPage(user: user, status: status);
                      }
                      _setLocalPending(user.uid, false);
                    }
                    // Daha önce kaydolan (waiting_list kaydı olmayan) ve onaylanan kullanıcılar aktif kullanır.
                    _ensureSynced(user);
                    return const MainScreen();
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class ThemeController {
  ThemeController._();
  static final ThemeController instance = ThemeController._();
  final ValueNotifier<ThemeMode> mode = ValueNotifier(ThemeMode.system);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('theme_mode');
    switch (raw) {
      case 'dark': mode.value = ThemeMode.dark; break;
      case 'light': mode.value = ThemeMode.light; break;
      case 'system':
      default: mode.value = ThemeMode.system; break;
    }
  }

  Future<void> toggle() async {
    final prefs = await SharedPreferences.getInstance();
    if (mode.value == ThemeMode.dark) {
      mode.value = ThemeMode.light;
      await prefs.setString('theme_mode', 'light');
    } else {
      mode.value = ThemeMode.dark;
      await prefs.setString('theme_mode', 'dark');
    }
  }
}

// ── Web yardımcıları ─────────────────────────────────────────────────────────

class _WebCardData {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final String? levelLetter;

  const _WebCardData(this.title, this.subtitle, this.color, this.icon, this.onTap, this.levelLetter);
}

// ── Ana web sayfası: sol hero + sağ kart listesi ──────────────────────────────

class _WebHomePage extends StatelessWidget {
  final List<_WebCardData> cardData;
  final Widget? header;

  static const String heroTitle = 'Kelime Öğren';
  static const String heroSubtitle = 'Seviyene göre kelime çalış,\nilerleni takip et.';
  static const IconData heroIcon = Icons.auto_stories;

  const _WebHomePage({required this.cardData, this.header});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Row(
      children: [
        // ── Sol hero paneli ────────────────────────────────────────────────
        SizedBox(
          width: 320,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: dark
                    ? [const Color(0xFF1A237E), const Color(0xFF0D1B4B)]
                    : [primary, primary.withBlue(255).withRed(30)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(heroIcon, color: Colors.white, size: 34),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    heroTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    heroSubtitle,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.78),
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                  const Spacer(),
                  // Küçük istatistik rozetleri
                  _HeroBadge(icon: Icons.translate, label: '3000+ kelime'),
                  const SizedBox(height: 10),
                  _HeroBadge(icon: Icons.layers, label: 'A1 · B1 · C1 seviyeleri'),
                  const SizedBox(height: 10),
                  _HeroBadge(icon: Icons.sync, label: 'Bulut senkron'),
                ],
              ),
            ),
          ),
        ),

        // ── Sağ kart listesi ───────────────────────────────────────────────
        Expanded(
          child: Container(
            color: dark ? const Color(0xFF0F0F0F) : const Color(0xFFF3F6FB),
            child: Scrollbar(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
                itemCount: cardData.length + (header != null ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, i) {
                  if (header != null) {
                    if (i == 0) return header!;
                    i -= 1;
                  }
                  return _BigWebCard(data: cardData[i]);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const _HeroBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.18),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white, size: 15),
        ),
        const SizedBox(width: 10),
        Text(label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.88),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            )),
      ],
    );
  }
}

// ── Büyük hover kart ──────────────────────────────────────────────────────────

class _BigWebCard extends StatefulWidget {
  final _WebCardData data;
  const _BigWebCard({super.key, required this.data});

  @override
  State<_BigWebCard> createState() => _BigWebCardState();
}

class _BigWebCardState extends State<_BigWebCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final d = widget.data;

    final cardBg = dark
        ? (_hovered ? const Color(0xFF1E1E1E) : const Color(0xFF161616))
        : (_hovered ? Colors.white : const Color(0xFFFAFCFF));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: d.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered
                  ? d.color.withOpacity(0.55)
                  : (dark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.07)),
              width: _hovered ? 1.5 : 1,
            ),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: d.color.withOpacity(0.18),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    )
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withOpacity(dark ? 0.25 : 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Row(
              children: [
                // İkon kutusu
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _hovered ? d.color : d.color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    d.icon,
                    color: _hovered ? Colors.white : d.color,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 20),

                // Başlık + alt başlık
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.title,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: dark ? Colors.white : const Color(0xFF111827),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        d.subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: dark
                              ? Colors.white.withOpacity(0.5)
                              : const Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),

                // Sağ: Kelime Kutum veya ok
                if (d.levelLetter != null)
                  _KelimeKutumBtn(color: d.color, levelLetter: d.levelLetter!, hovered: _hovered)
                else
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _hovered ? d.color.withOpacity(0.1) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.arrow_forward,
                      color: _hovered ? d.color : (dark ? Colors.white38 : Colors.black26),
                      size: 20,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KelimeKutumBtn extends StatelessWidget {
  final Color color;
  final String levelLetter;
  final bool hovered;

  const _KelimeKutumBtn({
    required this.color,
    required this.levelLetter,
    required this.hovered,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => MyWordsPage(levelLetter: levelLetter)),
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: hovered ? color : color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, color: hovered ? Colors.white : color, size: 14),
            const SizedBox(width: 6),
            Text(
              'Kelime Kutum',
              style: TextStyle(
                color: hovered ? Colors.white : color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Web top-nav tab ───────────────────────────────────────────────────────────

class _WebNavTab extends StatefulWidget {
  final String label;
  final IconData icon;
  final int index;
  final int current;
  final void Function(int) onTap;

  const _WebNavTab({
    required this.label,
    required this.icon,
    required this.index,
    required this.current,
    required this.onTap,
  });

  @override
  State<_WebNavTab> createState() => _WebNavTabState();
}

class _WebNavTabState extends State<_WebNavTab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.index == widget.current;
    final primary = Theme.of(context).colorScheme.primary;
    final dark = Theme.of(context).brightness == Brightness.dark;

    final labelColor = selected
        ? primary
        : (_hovered
            ? (dark ? Colors.white : Colors.black87)
            : (dark ? Colors.white54 : Colors.black45));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => widget.onTap(widget.index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? primary : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 17, color: labelColor),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: TextStyle(
                  color: labelColor,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Web top navbar ────────────────────────────────────────────────────────────

class _WebTopBar extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;
  const _WebTopBar({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF111111) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: dark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          const SizedBox(width: 24),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.school, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Text(
            'Kelime Öğren',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: dark ? Colors.white : const Color(0xFF111827),
            ),
          ),
          const Spacer(),
          _WebNavTab(label: 'Öğren', icon: Icons.book_outlined, index: 0, current: currentIndex, onTap: onTap),
          _WebNavTab(label: 'Favoriler', icon: Icons.favorite_border, index: 1, current: currentIndex, onTap: onTap),
          _WebNavTab(label: 'Random', icon: Icons.shuffle, index: 2, current: currentIndex, onTap: onTap),
          _WebNavTab(label: 'Kütüphanem', icon: Icons.local_library_outlined, index: 3, current: currentIndex, onTap: onTap),
          _WebNavTab(label: 'Hesabım', icon: Icons.person_outline, index: 4, current: currentIndex, onTap: onTap),
          const SizedBox(width: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.mode,
            builder: (_, mode, __) {
              final isDark = mode == ThemeMode.dark;
              return IconButton(
                tooltip: isDark ? 'Açık mod' : 'Koyu mod',
                icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                onPressed: ThemeController.instance.toggle,
                color: dark ? Colors.white60 : Colors.black54,
              );
            },
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
