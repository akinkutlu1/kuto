import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../main.dart';
import '../../core/services/sync_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  int _monthlyCount = 0;
  int _yearlyCount = 0;
  Timer? _engagementTimer;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _prepareCounters();

    // 3 saniye sonra ana ekrana geç
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      // Arkada senkronu dene (oturum açıksa)
      SyncService().syncAll();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainScreen()),
      );
    });
  }

  Future<void> _prepareCounters() async {
    final prefs = await SharedPreferences.getInstance();

    final now = _trNow();
    final todayKey = _ymd(now);

    // Aylık sıfırlama kontrolü
    final lastMonth = prefs.getString('stats_last_month') ?? '';
    final currentMonth = '${now.year}-${now.month}';
    if (lastMonth != currentMonth) {
      await prefs.setInt('stats_monthly_count', 0);
      await prefs.setString('stats_last_month', currentMonth);
    }

    // Yıllık sıfırlama kontrolü
    final lastYear = prefs.getInt('stats_last_year') ?? 0;
    if (lastYear != now.year) {
      await prefs.setInt('stats_yearly_count', 0);
      await prefs.setInt('stats_last_year', now.year);
    }

    // Günlük sayım kontrolü: bugün sayıldı mı?
    final lastCountedDay = prefs.getString('stats_last_counted_day');
    final alreadyCountedToday = (lastCountedDay == todayKey);

    // Ekrandaki mevcut değerleri yükle
    setState(() {
      _monthlyCount = prefs.getInt('stats_monthly_count') ?? 0;
      _yearlyCount = prefs.getInt('stats_yearly_count') ?? 0;
    });

    // Eğer bugün henüz sayılmadıysa 10 dk sonra say
    if (!alreadyCountedToday) {
      _engagementTimer?.cancel();
      _engagementTimer = Timer(const Duration(minutes: 15), () async {
        final p = await SharedPreferences.getInstance();
        // Çift tetiklemeyi engelle
        if (p.getString('stats_last_counted_day') == todayKey) return;
        final m = (p.getInt('stats_monthly_count') ?? 0) + 1;
        final y = (p.getInt('stats_yearly_count') ?? 0) + 1;
        await p.setInt('stats_monthly_count', m);
        await p.setInt('stats_yearly_count', y);
        await p.setString('stats_last_counted_day', todayKey);
        if (mounted) {
          setState(() {
            _monthlyCount = m;
            _yearlyCount = y;
          });
        }
        // Artış gerçekleştiği anda senkronizasyonu tetikle
        SyncService().syncAll();
      });
    }
  }

  DateTime _trNow() {
    // Türkiye saati (UTC+3) - yaz/kış saati değişmez
    final utc = DateTime.now().toUtc();
    return utc.add(const Duration(hours: 3));
  }

  String _ymd(DateTime d) => '${d.year}-${d.month}-${d.day}';

  @override
  void dispose() {
    _engagementTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF64B5F6), Color(0xFFBBDEFB)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.auto_stories, size: 72, color: Colors.white),
                ),
                const SizedBox(height: 20),
                const Text(
                  'İngilizce Kelime Öğrenme\nUygulamasına Hoş Geldin!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, height: 1.25),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Bu ay', style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w600)),
                              Text('$_monthlyCount', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 40, color: Colors.grey[300]),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Bu yıl', style: TextStyle(color: Colors.grey[700], fontWeight: FontWeight.w600)),
                              Text('$_yearlyCount', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Günde 1 kez sayılır. 15 dk geçirdiğinde artar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.9)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


