import 'package:flutter/material.dart';
import 'dart:math';
import 'verbs_data.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class VerbExamPage extends StatefulWidget {
  const VerbExamPage({super.key});

  @override
  State<VerbExamPage> createState() => _VerbExamPageState();
}

class _VerbExamPageState extends State<VerbExamPage> {
  late VerbData _currentVerb;
  late String _questionType;
  late String _correctAnswer;
  late String _hintAnswer;
  String _userAnswer = '';
  int _correctCount = 0;
  int _highScore = 0;
  bool _showResult = false;
  bool _isCorrect = false;
  final TextEditingController _answerController = TextEditingController();
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    _loadHighScore();
    _generateNewQuestion();
    
    // Add listener to text controller to update button state
    _answerController.addListener(() {
      setState(() {
        _userAnswer = _answerController.text;
      });
    });
  }

  void _loadHighScore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('verb_scores')
            .doc(user.uid)
            .get();
        
        if (doc.exists && doc.data() != null) {
          setState(() {
            _highScore = doc.data()!['highScore'] ?? 0;
          });
        }
      } catch (_) {
        // Keep default value of 0
      }
    }
  }

  void _saveHighScore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && _correctCount > _highScore) {
      try {
        await FirebaseFirestore.instance
            .collection('verb_scores')
            .doc(user.uid)
            .set({
          'highScore': _correctCount,
          'lastUpdated': FieldValue.serverTimestamp(),
          'userId': user.uid,
        }, SetOptions(merge: true));
        
        setState(() {
          _highScore = _correctCount;
        });
      } catch (e) {
        // Show error to user
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Skor kaydedilemedi: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _generateNewQuestion() {
    final verbs = VerbsDataset.verbs;
    _currentVerb = verbs[_random.nextInt(verbs.length)];
    
    // Randomly choose question type (1st, 2nd, or 3rd form)
    final questionTypes = ['1. Hali', '2. Hali', '3. Hali'];
    _questionType = questionTypes[_random.nextInt(questionTypes.length)];
    
    // Get the correct answer based on question type
    switch (_questionType) {
      case '1. Hali':
        _correctAnswer = _currentVerb.baseForm;
        break;
      case '2. Hali':
        _correctAnswer = _currentVerb.pastSimple;
        break;
      case '3. Hali':
        _correctAnswer = _currentVerb.pastParticiple;
        break;
    }
    
    // Generate hint based on word length
    _hintAnswer = _generateHint(_correctAnswer);
    
    setState(() {
      _userAnswer = '';
      _answerController.clear();
      _showResult = false;
      _isCorrect = false;
    });
  }

  String _generateHint(String word) {
    if (word.length <= 4) {
      // For words 4 letters or less, show first or last letter
      if (_random.nextBool()) {
        return word[0] + '_' * (word.length - 1);
      } else {
        return '_' * (word.length - 1) + word[word.length - 1];
      }
    } else {
      // For words longer than 4 letters, show 2 letters
      final positions = List.generate(word.length, (index) => index);
      positions.shuffle();
      final hintPositions = positions.take(2).toList()..sort();
      
      String hint = '';
      for (int i = 0; i < word.length; i++) {
        if (hintPositions.contains(i)) {
          hint += word[i];
        } else {
          hint += '_';
        }
      }
      return hint;
    }
  }

  void _checkAnswer() {
    // Get the current value from the text controller
    final currentAnswer = _answerController.text.trim();
    
    if (currentAnswer.isEmpty) {
      // Show a snackbar to inform user
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen bir cevap yazın!'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final userAnswerLower = currentAnswer.toLowerCase();
    final correctAnswerLower = _correctAnswer.toLowerCase();
    
    setState(() {
      _isCorrect = userAnswerLower == correctAnswerLower;
      _showResult = true;
    });

    if (_isCorrect) {
      setState(() {
        _correctCount++;
      });
      _saveHighScore();
    } else {
      setState(() {
        _correctCount = 0; // Reset counter on wrong answer
      });
    }

    // Auto-advance after 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        _generateNewQuestion();
      }
    });
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fiil Testi'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Login status notification
            if (user == null)
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      Icon(Icons.info, color: Colors.orange.shade700),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Giriş yapmadığınız için skorunuz kaydedilmeyecek.',
                          style: TextStyle(color: Colors.orange.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (user == null) const SizedBox(height: 16),
            
            // Score display
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        Text(
                          'Doğru',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '$_correctCount',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        Text(
                          user != null ? 'En Yüksek' : 'Yerel Skor',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '$_highScore',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: user != null ? Colors.blue : Colors.grey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Question card
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Text(
                      'Türkçe:',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _currentVerb.turkish,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'İngilizce $_questionType:',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _hintAnswer,
                      style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Answer input
            TextField(
              controller: _answerController,
              decoration: InputDecoration(
                labelText: 'Cevabınızı yazın',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context).cardColor,
              ),
              onChanged: (value) => _userAnswer = value,
              onSubmitted: (_) => _checkAnswer(),
              textCapitalization: TextCapitalization.none,
              enabled: !_showResult,
            ),
            const SizedBox(height: 16),

            // Check button
            ElevatedButton(
              onPressed: _answerController.text.trim().isEmpty || _showResult ? null : _checkAnswer,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Kontrol Et',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),

            // Result display
            if (_showResult) ...[
              const SizedBox(height: 16),
              Card(
                elevation: 4,
                color: _isCorrect ? Colors.green.shade50 : Colors.red.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Icon(
                        _isCorrect ? Icons.check_circle : Icons.cancel,
                        size: 48,
                        color: _isCorrect ? Colors.green : Colors.red,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _isCorrect ? 'Doğru!' : 'Yanlış!',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: _isCorrect ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (!_isCorrect) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Doğru cevap: $_correctAnswer',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        '5 saniye sonra yeni soru gelecek...',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
