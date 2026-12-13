import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

enum _AdminFilter { pending, approved, all }

class AdminPanelPage extends StatefulWidget {
  const AdminPanelPage({super.key});

  @override
  State<AdminPanelPage> createState() => _AdminPanelPageState();
}

class _AdminPanelPageState extends State<AdminPanelPage> {
  _AdminFilter _filter = _AdminFilter.pending;
  final Set<String> _busyUids = {};

  Future<void> _setApprovalStatus(
    String uid,
    String email,
    String newStatus,
  ) async {
    if (_busyUids.contains(uid)) return;
    setState(() => _busyUids.add(uid));
    try {
      final updateData = <String, dynamic>{
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newStatus == 'approved') {
        updateData['approvedAt'] = FieldValue.serverTimestamp();
      }
      await FirebaseFirestore.instance
          .collection('waiting_list')
          .doc(uid)
          .set(updateData, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus == 'approved'
                ? '$email onaylandı'
                : '$email bekleme listesine alındı',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('İşlem başarısız: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busyUids.remove(uid));
      }
    }
  }

  String _formatDate(dynamic ts) {
    if (ts is! Timestamp) return '-';
    final d = ts.toDate().toLocal();
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final hour = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '$day.$month.${d.year} $hour:$min';
  }

  Future<void> _showChangePasswordDialog() async {
    final formKey = GlobalKey<FormState>();
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              if (!formKey.currentState!.validate()) return;
              final user = FirebaseAuth.instance.currentUser;
              final email = user?.email;
              if (user == null || email == null || email.isEmpty) {
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Şifre değiştirmek için aktif yönetici oturumu gerekli'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              setDialogState(() => isSaving = true);
              try {
                final cred = EmailAuthProvider.credential(
                  email: email,
                  password: currentController.text,
                );
                await user.reauthenticateWithCredential(cred);
                await user.updatePassword(newController.text);
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Admin şifresi güncellendi'),
                  ),
                );
              } on FirebaseAuthException catch (e) {
                setDialogState(() => isSaving = false);
                if (!mounted) return;
                final msg = switch (e.code) {
                  'wrong-password' || 'invalid-credential' => 'Mevcut şifre yanlış',
                  'weak-password' => 'Yeni şifre en az 6 karakter olmalı',
                  'requires-recent-login' => 'Lütfen tekrar giriş yapıp deneyin',
                  _ => e.message ?? 'Şifre güncellenemedi',
                };
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(msg),
                    backgroundColor: Colors.red,
                  ),
                );
              } catch (e) {
                setDialogState(() => isSaving = false);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text('Şifre güncellenemedi: $e'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }

            return AlertDialog(
              title: const Text('Admin Şifresini Değiştir'),
              content: SizedBox(
                width: 380,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: currentController,
                        obscureText: obscureCurrent,
                        decoration: InputDecoration(
                          labelText: 'Mevcut şifre',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () => setDialogState(
                              () => obscureCurrent = !obscureCurrent,
                            ),
                            icon: Icon(
                              obscureCurrent
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: (v) =>
                            (v == null || v.isEmpty) ? 'Mevcut şifre zorunlu' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: newController,
                        obscureText: obscureNew,
                        decoration: InputDecoration(
                          labelText: 'Yeni şifre',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setDialogState(() => obscureNew = !obscureNew),
                            icon: Icon(
                              obscureNew
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Yeni şifre zorunlu';
                          }
                          if (v.length < 6) {
                            return 'En az 6 karakter olmalı';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmController,
                        obscureText: obscureConfirm,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!isSaving) submit();
                        },
                        decoration: InputDecoration(
                          labelText: 'Yeni şifre (tekrar)',
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            onPressed: () => setDialogState(
                              () => obscureConfirm = !obscureConfirm,
                            ),
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v != newController.text) {
                            return 'Şifreler eşleşmiyor';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSaving ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  onPressed: isSaving ? null : submit,
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );

    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Paneli'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          TextButton.icon(
            onPressed: _showChangePasswordDialog,
            icon: const Icon(Icons.key),
            label: const Text('Şifre Değiştir'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('waiting_list')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Bekleme listesi yüklenemedi: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = List<QueryDocumentSnapshot<Map<String, dynamic>>>.from(
                snapshot.data?.docs ?? const [],
              )
                  .where((d) => d.id != '__admin_config__')
                  .toList();
              docs.sort((a, b) {
                final ta = a.data()['createdAt'];
                final tb = b.data()['createdAt'];
                final msA = ta is Timestamp ? ta.millisecondsSinceEpoch : 0;
                final msB = tb is Timestamp ? tb.millisecondsSinceEpoch : 0;
                return msB.compareTo(msA);
              });

              final pendingDocs = docs
                  .where((d) => (d.data()['status'] ?? 'pending') != 'approved')
                  .toList();
              final approvedDocs = docs
                  .where((d) => (d.data()['status'] ?? 'pending') == 'approved')
                  .toList();

              final visibleDocs = switch (_filter) {
                _AdminFilter.pending => pendingDocs,
                _AdminFilter.approved => approvedDocs,
                _AdminFilter.all => docs,
              };

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          selected: _filter == _AdminFilter.pending,
                          label: Text('Bekleyenler (${pendingDocs.length})'),
                          onSelected: (_) =>
                              setState(() => _filter = _AdminFilter.pending),
                        ),
                        ChoiceChip(
                          selected: _filter == _AdminFilter.approved,
                          label: Text('Onaylananlar (${approvedDocs.length})'),
                          onSelected: (_) =>
                              setState(() => _filter = _AdminFilter.approved),
                        ),
                        ChoiceChip(
                          selected: _filter == _AdminFilter.all,
                          label: Text('Tümü (${docs.length})'),
                          onSelected: (_) =>
                              setState(() => _filter = _AdminFilter.all),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: visibleDocs.isEmpty
                        ? Center(
                            child: Text(
                              _filter == _AdminFilter.pending
                                  ? 'Onay bekleyen kayıt yok.'
                                  : 'Kayıt bulunamadı.',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.color
                                    ?.withValues(alpha: 0.7),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: visibleDocs.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final doc = visibleDocs[index];
                              final data = doc.data();
                              final name =
                                  (data['name'] as String?)?.trim().isNotEmpty ==
                                          true
                                      ? data['name'] as String
                                      : 'İsimsiz Kullanıcı';
                              final email = (data['email'] as String?) ?? '-';
                              final status =
                                  (data['status'] as String?) ?? 'pending';
                              final platform =
                                  (data['platform'] as String?) ?? '-';
                              final isApproved = status == 'approved';
                              final isBusy = _busyUids.contains(doc.id);

                              return Card(
                                elevation: 2,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: isApproved
                                            ? Colors.green.withValues(alpha: 0.15)
                                            : Colors.orange
                                                .withValues(alpha: 0.15),
                                        child: Icon(
                                          isApproved
                                              ? Icons.verified_user
                                              : Icons.hourglass_top,
                                          color: isApproved
                                              ? Colors.green
                                              : Colors.orange,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(email),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Platform: $platform · Kayıt: ${_formatDate(data['createdAt'])}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.color,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      if (!isApproved)
                                        ElevatedButton.icon(
                                          onPressed: isBusy
                                              ? null
                                              : () => _setApprovalStatus(
                                                    doc.id,
                                                    email,
                                                    'approved',
                                                  ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                            foregroundColor: Colors.white,
                                          ),
                                          icon: isBusy
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: Colors.white,
                                                  ),
                                                )
                                              : const Icon(Icons.check),
                                          label: const Text('Onayla'),
                                        )
                                      else
                                        OutlinedButton.icon(
                                          onPressed: isBusy
                                              ? null
                                              : () => _setApprovalStatus(
                                                    doc.id,
                                                    email,
                                                    'pending',
                                                  ),
                                          icon: isBusy
                                              ? const SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.pause_circle_outline,
                                                ),
                                          label: const Text('Beklemeye Al'),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
