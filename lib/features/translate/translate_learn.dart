import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'translate_list.dart';
import '../library/sentence_notebook.dart';
import 'sentence_texts.dart';

enum _TranslateMode { trToEn, enToTr }

class TranslateLearnPage extends StatefulWidget {
  final int? initialIndex;
  
  const TranslateLearnPage({
    super.key,
    this.initialIndex,
  });

	@override
	State<TranslateLearnPage> createState() => _TranslateLearnPageState();
}

class _TranslateLearnPageState extends State<TranslateLearnPage> {
	final TextEditingController _controller = TextEditingController();
	_TranslateMode _mode = _TranslateMode.trToEn;
	int _index = 1; // cümle numarası (1..totalSentenceCount)
	bool _revealed = false;
	String? _savedGuess;
	bool _isEditing = true;
	bool _isBusy = false;
	static const int _maxIndex = totalSentenceCount;
	Map<int, SentencePair> _texts = const {};

	@override
	void initState() {
		super.initState();
		// Eğer belirli bir index verilmişse, o index'i kullan
		if (widget.initialIndex != null) {
			_index = widget.initialIndex!;
		}
		_loadSaved();
		loadSentenceTexts().then((t) {
			if (mounted) setState(() => _texts = t);
		});
	}

	@override
	void dispose() {
		_controller.dispose();
		super.dispose();
	}

	Future<void> _loadSaved() async {
		String? guess;
		bool? revealed;
		final user = FirebaseAuth.instance.currentUser;
		try {
			if (user != null) {
				final modeKey = _mode == _TranslateMode.trToEn ? 'trToEn' : 'enToTr';
				final progressDoc = await FirebaseFirestore.instance
					.collection('users')
					.doc(user.uid)
					.collection('sentence_progress')
					.doc('last')
					.get();
				if (progressDoc.exists && widget.initialIndex == null) {
					final data = progressDoc.data() ?? {};
					final last = data['${modeKey}_lastIndex'];
					if (last is int && last >= 1 && last <= _maxIndex) {
						_index = last;
					}
				}
				final guessDoc = await FirebaseFirestore.instance
					.collection('users')
					.doc(user.uid)
					.collection('sentence_guesses')
					.doc('${modeKey}_$_index')
					.get();
				if (guessDoc.exists) {
					final data = guessDoc.data() ?? {};
					final g = data['guess'];
					if (g is String) guess = g;
					final r = data['revealed'];
					if (r is bool) revealed = r;
				}
			}
		} catch (_) {}

		if (guess == null || revealed == null) {
			final prefs = await SharedPreferences.getInstance();
			guess ??= prefs.getString(_guessKey());
			revealed ??= prefs.getBool(_revealKey()) ?? false;
		}

		_savedGuess = (guess?.isNotEmpty ?? false) ? guess : null;
		_controller.text = guess ?? '';
		_isEditing = _savedGuess == null;
		_revealed = revealed ?? false;
		if (mounted) setState(() {});
	}

	Future<void> _saveGuess() async {
		if (_isBusy) return;
		_isBusy = true;
		final text = _controller.text.trim();
		_savedGuess = text.isEmpty ? null : text;
		final user = FirebaseAuth.instance.currentUser;
		final modeKey = _mode == _TranslateMode.trToEn ? 'trToEn' : 'enToTr';
		try {
			if (user != null) {
				final batch = FirebaseFirestore.instance.batch();
				final guessRef = FirebaseFirestore.instance
					.collection('users')
					.doc(user.uid)
					.collection('sentence_guesses')
					.doc('${modeKey}_$_index');
				batch.set(guessRef, {
					'guess': _savedGuess,
					'revealed': _revealed,
					'index': _index,
					'mode': modeKey,
					'updatedAt': FieldValue.serverTimestamp(),
				}, SetOptions(merge: true));
				final progressRef = FirebaseFirestore.instance
					.collection('users')
					.doc(user.uid)
					.collection('sentence_progress')
					.doc('last');
				batch.set(progressRef, {
					'${modeKey}_lastIndex': _index,
					'updatedAt': FieldValue.serverTimestamp(),
				}, SetOptions(merge: true));
				await batch.commit();
			} else {
				final prefs = await SharedPreferences.getInstance();
				await prefs.setString(_guessKey(), _savedGuess ?? '');
			}
		} catch (_) {
			final prefs = await SharedPreferences.getInstance();
			await prefs.setString(_guessKey(), _savedGuess ?? '');
		}
		if (mounted) {
			setState(() { _isEditing = false; _isBusy = false; });
			ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text('Cevabın kaydedildi'), duration: const Duration(seconds: 1)));
		}
	}

	Future<void> _setRevealed(bool v) async {
		_revealed = v;
		final user = FirebaseAuth.instance.currentUser;
		final modeKey = _mode == _TranslateMode.trToEn ? 'trToEn' : 'enToTr';
		try {
			if (user != null) {
				await FirebaseFirestore.instance
					.collection('users')
					.doc(user.uid)
					.collection('sentence_guesses')
					.doc('${modeKey}_$_index')
					.set({'revealed': v, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
			} else {
				final prefs = await SharedPreferences.getInstance();
				await prefs.setBool(_revealKey(), v);
			}
		} catch (_) {
			final prefs = await SharedPreferences.getInstance();
			await prefs.setBool(_revealKey(), v);
		}
		if (mounted) setState(() {});
	}

	String _guessKey() => 'sent_guess_${_mode.name}_$_index';
	String _revealKey() => 'sent_reveal_${_mode.name}_$_index';

	void _changeIndex(int delta) async {
		final order = sentenceOrder();
		final pos = sentencePosition(_index);
		final newPos = ((pos < 0 ? 0 : pos) + delta).clamp(0, order.length - 1);
		final newIndex = order[newPos];
		if (newIndex == _index) return;
		setState(() {
			_index = newIndex;
			_revealed = false;
			_controller.clear();
			_savedGuess = null;
			_isEditing = true;
		});
		final user = FirebaseAuth.instance.currentUser;
		final modeKey = _mode == _TranslateMode.trToEn ? 'trToEn' : 'enToTr';
		try {
			if (user != null) {
				await FirebaseFirestore.instance
					.collection('users')
					.doc(user.uid)
					.collection('sentence_progress')
					.doc('last')
					.set({'${modeKey}_lastIndex': _index, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
			}
		} catch (_) {}
		await _loadSaved();
	}

	void _switchMode(_TranslateMode m) async {
		if (_mode == m) return;
		setState(() {
			_mode = m;
			_revealed = false;
			_savedGuess = null;
			_isEditing = true;
		});
		await _loadSaved();
	}

	Future<void> _saveToNotebook() async {
		final guess = (_isEditing ? _controller.text : (_savedGuess ?? '')).trim();
		final trToEn = _mode == _TranslateMode.trToEn;
		await showAddToSentenceNotebookSheet(
			context,
			// TR→EN modunda tahmin İngilizcedir → cümle; EN→TR modunda Türkçedir → anlam
			text: trToEn ? guess : '',
			translation: trToEn ? '' : guess,
			source: 'Cümle Çevir #$_index',
		);
	}

	/// Cümleyi metin olarak gösterir (üstte soru, altta cevap).
	Widget _sentenceView(BuildContext context, {required bool prompt}) {
		final pair = _texts[_index];
		final showTr = (_mode == _TranslateMode.trToEn) == prompt;
		if (pair == null) {
			// Metinler henüz yükleniyor.
			return const Center(child: CircularProgressIndicator());
		}
		final scheme = Theme.of(context).colorScheme;
		return Container(
			alignment: Alignment.center,
			padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
			decoration: BoxDecoration(
				color: scheme.surfaceContainerHighest.withOpacity(0.35),
				borderRadius: BorderRadius.circular(8),
			),
			child: SingleChildScrollView(
				child: Column(
					mainAxisSize: MainAxisSize.min,
					children: [
						if (prompt && isReviewSentence(_index)) ...[
							Container(
								padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
								decoration: BoxDecoration(
									color: scheme.tertiaryContainer,
									borderRadius: BorderRadius.circular(12),
								),
								child: Row(
									mainAxisSize: MainAxisSize.min,
									children: [
										Icon(Icons.replay, size: 14, color: scheme.onTertiaryContainer),
										const SizedBox(width: 4),
										Text(
											'TEKRAR',
											style: TextStyle(
												fontSize: 11,
												letterSpacing: 1.2,
												fontWeight: FontWeight.w700,
												color: scheme.onTertiaryContainer,
											),
										),
									],
								),
							),
							const SizedBox(height: 8),
						],
						Text(
							showTr ? 'TÜRKÇE' : 'ENGLISH',
							style: TextStyle(
								fontSize: 11,
								letterSpacing: 1.2,
								fontWeight: FontWeight.w700,
								color: scheme.primary,
							),
						),
						const SizedBox(height: 6),
						SelectableText(
							showTr ? pair.tr : pair.en,
							textAlign: TextAlign.center,
							style: TextStyle(
								fontSize: 22,
								height: 1.3,
								fontWeight: FontWeight.w600,
								color: Theme.of(context).textTheme.bodyLarge?.color,
							),
						),
					],
				),
			),
		);
	}

	@override
	Widget build(BuildContext context) {
		final isDark = Theme.of(context).brightness == Brightness.dark;
		return Scaffold(
			appBar: AppBar(
				title: Text('${sentencePosition(_index) + 1}/$_maxIndex'),
				backgroundColor: Theme.of(context).colorScheme.inversePrimary,
				actions: [
					IconButton(
						tooltip: 'Cümle Defterime kaydet',
						icon: const Icon(Icons.bookmark_add_outlined),
						onPressed: _saveToNotebook,
					),
					IconButton(
						tooltip: 'Konu Listesi',
						icon: const Icon(Icons.menu_book_outlined),
						onPressed: () {
							Navigator.push(
								context,
								MaterialPageRoute(builder: (context) => const TranslateListPage()),
							);
						},
					),
					IconButton(
						tooltip: 'Önceki',
						icon: const Icon(Icons.chevron_left),
						onPressed: sentencePosition(_index) > 0 ? () => _changeIndex(-1) : null,
					),
					IconButton(
						tooltip: 'Sonraki',
						icon: const Icon(Icons.chevron_right),
						onPressed: sentencePosition(_index) < _maxIndex - 1 ? () => _changeIndex(1) : null,
					),
				],
			),
			body: SafeArea(
				child: kIsWeb
					? _buildWebBody(context, isDark)
					: _buildMobileBody(context, isDark),
			),
		);
	}

	Widget _buildMobileBody(BuildContext context, bool isDark) {
		return SingleChildScrollView(
			padding: const EdgeInsets.all(16),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					_buildModeSelector(context),
					const SizedBox(height: 16),
					_buildPromptCard(context),
					const SizedBox(height: 16),
					_buildAnswerCard(context, isDark),
					const SizedBox(height: 12),
					_buildNotebookButton(),
				],
			),
		);
	}

	Widget _buildWebBody(BuildContext context, bool isDark) {
		return LayoutBuilder(
			builder: (context, constraints) {
				final availableHeight = constraints.maxHeight;
				final wide = constraints.maxWidth >= 520;
				// Web'de cümle görselleri yatay şerit oranında olduğu için yüksekliği viewport'a göre sınırla.
				final imageHeight = availableHeight.isFinite
					? (availableHeight * 0.21).clamp(84.0, 165.0)
					: 130.0;
				final gap = availableHeight.isFinite && availableHeight < 620 ? 10.0 : 12.0;

				return SingleChildScrollView(
					padding: EdgeInsets.symmetric(
						horizontal: wide ? 24 : 12,
						vertical: gap,
					),
					child: ConstrainedBox(
						constraints: BoxConstraints(
							minHeight: (availableHeight - gap * 2).clamp(0.0, double.infinity),
						),
						child: Center(
							child: ConstrainedBox(
								constraints: const BoxConstraints(maxWidth: 780),
								child: Column(
									mainAxisSize: MainAxisSize.min,
									crossAxisAlignment: CrossAxisAlignment.stretch,
									children: [
										_buildModeSelector(context, compact: true),
										SizedBox(height: gap),
										_buildPromptCard(
											context,
											compact: true,
											inlineSaveButton: wide,
											webImageHeight: imageHeight,
										),
										SizedBox(height: gap),
										_buildAnswerCard(
											context,
											isDark,
											compact: true,
											webImageHeight: imageHeight,
										),
										SizedBox(height: gap),
										Align(
											alignment: Alignment.centerRight,
											child: _buildNotebookButton(),
										),
									],
								),
							),
						),
					),
				);
			},
		);
	}

	BoxDecoration _cardDecoration(BuildContext context) {
		return BoxDecoration(
			color: Theme.of(context).cardColor,
			borderRadius: BorderRadius.circular(12),
			border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.3)),
		);
	}

	Widget _buildModeSelector(BuildContext context, {bool compact = false}) {
		return Container(
			padding: compact
				? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
				: const EdgeInsets.all(12),
			decoration: _cardDecoration(context),
			child: Row(
				children: [
					Expanded(
						child: ChoiceChip(
							selected: _mode == _TranslateMode.trToEn,
							label: const Text('TR → EN'),
							onSelected: (_) => _switchMode(_TranslateMode.trToEn),
						),
					),
					const SizedBox(width: 8),
					Expanded(
						child: ChoiceChip(
							selected: _mode == _TranslateMode.enToTr,
							label: const Text('EN → TR'),
							onSelected: (_) => _switchMode(_TranslateMode.enToTr),
						),
					),
				],
			),
		);
	}

	Widget _buildPromptCard(
		BuildContext context, {
		bool compact = false,
		bool inlineSaveButton = false,
		double? webImageHeight,
	}) {
		final cardPadding = compact ? 10.0 : 12.0;
		final innerGap = compact ? 8.0 : 12.0;
		final imageWidget = ClipRRect(
			borderRadius: BorderRadius.circular(8),
			child: _sentenceView(context, prompt: true),
		);

		return Container(
			padding: EdgeInsets.all(cardPadding),
			decoration: _cardDecoration(context),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					if (webImageHeight != null)
						SizedBox(
							height: webImageHeight,
							width: double.infinity,
							child: imageWidget,
						)
					else
						AspectRatio(
							aspectRatio: 16 / 9,
							child: imageWidget,
						),
					SizedBox(height: innerGap),
					if (_isEditing) ...[
						if (inlineSaveButton)
							Row(
								children: [
									Expanded(child: _buildGuessField(context, compact: compact)),
									const SizedBox(width: 10),
									_buildSaveButton(),
								],
							)
						else ...[
							_buildGuessField(context, compact: compact),
							const SizedBox(height: 8),
							_buildSaveButton(),
						],
					] else ...[
						Container(
							padding: EdgeInsets.all(compact ? 10 : 12),
							decoration: BoxDecoration(
								color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.12),
								borderRadius: BorderRadius.circular(8),
							),
							child: Row(
								crossAxisAlignment: CrossAxisAlignment.start,
								children: [
									Expanded(
										child: Text(
											_savedGuess ?? '',
											style: TextStyle(
												fontSize: 16,
												fontWeight: FontWeight.w600,
												color: Theme.of(context).textTheme.bodyLarge?.color,
											),
										),
									),
									IconButton(
										tooltip: 'Düzenle',
										icon: const Icon(Icons.edit),
										onPressed: () {
											setState(() {
												_isEditing = true;
												_controller.text = _savedGuess ?? '';
											});
										},
									),
								],
							),
						),
					],
				],
			),
		);
	}

	Widget _buildGuessField(BuildContext context, {bool compact = false}) {
		final outlineColor = Theme.of(context).colorScheme.outline.withOpacity(0.3);
		return TextField(
			controller: _controller,
			onSubmitted: compact ? (_) => _saveGuess() : null,
			style: TextStyle(
				color: Theme.of(context).textTheme.bodyLarge?.color,
			),
			decoration: InputDecoration(
				labelText: 'Tahminini yaz',
				isDense: compact,
				labelStyle: TextStyle(
					color: Theme.of(context).textTheme.bodyLarge?.color?.withOpacity(0.7),
				),
				border: OutlineInputBorder(
					borderRadius: BorderRadius.circular(8),
					borderSide: BorderSide(color: outlineColor),
				),
				enabledBorder: OutlineInputBorder(
					borderRadius: BorderRadius.circular(8),
					borderSide: BorderSide(color: outlineColor),
				),
				focusedBorder: OutlineInputBorder(
					borderRadius: BorderRadius.circular(8),
					borderSide: BorderSide(
						color: Theme.of(context).colorScheme.primary,
						width: 2,
					),
				),
				filled: true,
				fillColor: Theme.of(context).cardColor,
			),
		);
	}

	Widget _buildNotebookButton() {
		return OutlinedButton.icon(
			icon: const Icon(Icons.bookmark_add_outlined),
			label: const Text('Cümle Defterime Kaydet'),
			style: OutlinedButton.styleFrom(
				foregroundColor: const Color(0xFF7E57C2),
				side: const BorderSide(color: Color(0xFF7E57C2)),
				padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
			),
			onPressed: _saveToNotebook,
		);
	}

	Widget _buildSaveButton() {
		return ElevatedButton.icon(
			icon: _isBusy
				? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
				: const Icon(Icons.save),
			label: const Text('Kaydet'),
			onPressed: _isBusy ? null : _saveGuess,
		);
	}

	Widget _buildAnswerCard(
		BuildContext context,
		bool isDark, {
		bool compact = false,
		double? webImageHeight,
	}) {
		final cardPadding = compact ? 10.0 : 12.0;
		final answerImage = _sentenceView(context, prompt: false);

		return Container(
			padding: EdgeInsets.all(cardPadding),
			decoration: _cardDecoration(context),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.stretch,
				children: [
					Row(
						mainAxisAlignment: MainAxisAlignment.spaceBetween,
						children: [
							Text(
								'Cevabı görmek için dokun',
								style: TextStyle(
									color: Theme.of(context).colorScheme.primary,
									fontWeight: FontWeight.w500,
								),
							),
							Switch(
								value: _revealed,
								onChanged: (v) => _setRevealed(v),
							),
						],
					),
					SizedBox(height: compact ? 6 : 8),
					GestureDetector(
						onTap: () => _setRevealed(!_revealed),
						child: ClipRRect(
							borderRadius: BorderRadius.circular(8),
							child: Stack(
								children: [
									if (webImageHeight != null)
										SizedBox(
											height: webImageHeight,
											width: double.infinity,
											child: answerImage,
										)
									else
										AspectRatio(
											aspectRatio: 16 / 9,
											child: answerImage,
										),
									if (!_revealed)
										Positioned.fill(
											child: ClipRect(
												child: BackdropFilter(
													filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
													child: ColoredBox(
														color: (isDark ? Colors.black : Colors.white).withOpacity(0.3),
													),
												),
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


