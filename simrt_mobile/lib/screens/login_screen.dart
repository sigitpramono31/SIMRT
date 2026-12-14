import 'package:flutter/material.dart';
import '../core/app_theme.dart';
import '../state/app_state.dart';

class LoginScreen extends StatefulWidget {
  final AppState appState;

  const LoginScreen({super.key, required this.appState});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_usernameCtrl.text.trim().isEmpty || _passwordCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('NIP dan Password wajib diisi.')),
      );
      return;
    }
    await widget.appState.login(_usernameCtrl.text, _passwordCtrl.text);
  }

  Future<void> _openServerDialog() async {
    final ctrl = TextEditingController(text: widget.appState.api.baseUrl);
    bool checking = false;
    String? healthMessage;
    bool healthOk = false;

    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Alamat Server SIMRT'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Contoh: http://192.168.1.10:8080/SIMRT/api (Wi-Fi) atau http://localhost:8080/SIMRT/api (USB).',
                  style: textTheme.labelSmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  decoration: const InputDecoration(
                    labelText: 'Base URL REST API',
                    hintText: 'http://192.168.1.10:8080/SIMRT/api',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: checking
                      ? null
                      : () async {
                          setDialogState(() {
                            checking = true;
                            healthMessage = null;
                          });
                          final err = await widget.appState
                              .checkServerHealth(ctrl.text);
                          if (!ctx.mounted) return;
                          setDialogState(() {
                            checking = false;
                            healthOk = err == null;
                            healthMessage = err ??
                                'Server terhubung dan database aktif (UP).';
                          });
                        },
                  icon: checking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check, size: 18),
                  label: const Text('Tes Koneksi (/api/health)'),
                ),
                if (healthMessage != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: healthOk
                          ? AppTheme.successSoft
                          : AppTheme.dangerSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: healthOk
                            ? AppTheme.successBorder
                            : AppTheme.dangerBorder,
                      ),
                    ),
                    child: Text(
                      healthMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: healthOk
                            ? AppTheme.successPrimary
                            : AppTheme.dangerPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, ctrl.text),
                child: const Text('Simpan'),
              ),
            ],
          ),
        );
      },
    );
    if (saved != null) {
      await widget.appState.updateServerUrl(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppTheme.brandPrimary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'S',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              height: 1.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'SIMRT Mobile',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sistem Informasi Manajemen Ruangan Terpadu',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      if (widget.appState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.dangerSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.dangerBorder),
                          ),
                          child: Text(
                            widget.appState.errorMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppTheme.dangerPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        controller: _usernameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'NIP',
                          hintText: 'Masukkan NIP Anda (contoh: peminjam)',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: widget.appState.loading ? null : _submit,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: widget.appState.loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Masuk'),
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 12),
                      Text(
                        'Server: ${widget.appState.api.baseUrl}',
                        textAlign: TextAlign.center,
                        style: textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        onPressed: _openServerDialog,
                        icon: const Icon(Icons.settings_ethernet, size: 16),
                        label: const Text('Atur Alamat Server'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
