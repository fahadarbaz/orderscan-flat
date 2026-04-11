import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _unlocked = false;
  bool _settingPin = false;
  String _pinInput = '';
  String _confirmPin = '';
  bool _confirmStep = false;
  final _keyCtrl = TextEditingController();
  bool _obscureKey = true;
  String _status = '';
  bool _hasPin = false;
  bool _hasKey = false;

  @override
  void initState() {
    super.initState();
    _checkState();
  }

  Future<void> _checkState() async {
    final prefs = await SharedPreferences.getInstance();
    final pin = prefs.getString('settings_pin') ?? '';
    final key = prefs.getString('claude_api_key') ?? '';
    setState(() {
      _hasPin = pin.isNotEmpty;
      _hasKey = key.isNotEmpty;
      if (!_hasPin) _settingPin = true;
    });
  }

  @override
  void dispose() { _keyCtrl.dispose(); super.dispose(); }

  void _onDigit(String d) {
    HapticFeedback.lightImpact();
    if (_settingPin) {
      if (!_confirmStep) {
        if (_pinInput.length < 4) {
          setState(() => _pinInput += d);
          if (_pinInput.length == 4) {
            Future.delayed(const Duration(milliseconds: 300), () =>
                setState(() { _confirmStep = true; _status = 'Confirm your PIN'; }));
          }
        }
      } else {
        if (_confirmPin.length < 4) {
          setState(() => _confirmPin += d);
          if (_confirmPin.length == 4) _verifyConfirm();
        }
      }
    } else {
      if (_pinInput.length < 4) {
        setState(() => _pinInput += d);
        if (_pinInput.length == 4) _verifyPin();
      }
    }
  }

  void _onBackspace() {
    HapticFeedback.lightImpact();
    if (_settingPin && _confirmStep) {
      if (_confirmPin.isNotEmpty) setState(() => _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1));
    } else {
      if (_pinInput.isNotEmpty) setState(() => _pinInput = _pinInput.substring(0, _pinInput.length - 1));
    }
  }

  Future<void> _verifyPin() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('settings_pin') ?? '';
    await Future.delayed(const Duration(milliseconds: 300));
    if (_pinInput == saved) {
      HapticFeedback.mediumImpact();
      setState(() { _unlocked = true; _status = ''; });
      _loadKey();
    } else {
      HapticFeedback.heavyImpact();
      setState(() { _pinInput = ''; _status = 'Wrong PIN. Try again.'; });
    }
  }

  Future<void> _verifyConfirm() async {
    if (_pinInput == _confirmPin) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('settings_pin', _pinInput);
      HapticFeedback.mediumImpact();
      setState(() { _settingPin = false; _unlocked = true; _hasPin = true; _status = '✓ PIN set! Now add your API key.'; });
      _loadKey();
    } else {
      HapticFeedback.heavyImpact();
      setState(() { _pinInput = ''; _confirmPin = ''; _confirmStep = false; _status = 'PINs did not match. Try again.'; });
    }
  }

  Future<void> _loadKey() async {
    final prefs = await SharedPreferences.getInstance();
    final key = prefs.getString('claude_api_key') ?? '';
    setState(() {
      _keyCtrl.text = key;
      _hasKey = key.isNotEmpty;
      if (!_status.startsWith('✓ PIN')) _status = key.isNotEmpty ? '✓ API key is saved' : 'No API key yet';
    });
  }

  Future<void> _saveKey() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) { setState(() => _status = 'Please enter your API key'); return; }
    if (!key.startsWith('sk-ant-')) { setState(() => _status = '⚠ Key should start with sk-ant-'); return; }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('claude_api_key', key);
    setState(() { _status = '✓ API key saved!'; _hasKey = true; });
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _deleteKey() async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Delete API Key?', style: TextStyle(fontSize: 15)),
        content: const Text('Scanning will stop working until a new key is added.', style: TextStyle(color: Color(0xFF888888), fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('claude_api_key');
              setState(() { _keyCtrl.clear(); _status = 'Key deleted'; _hasKey = false; });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF5252), foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _changePin() async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Change PIN?', style: TextStyle(fontSize: 15)),
        content: const Text('You will need to set a new PIN.', style: TextStyle(color: Color(0xFF888888), fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('settings_pin');
              setState(() { _unlocked = false; _settingPin = true; _confirmStep = false; _pinInput = ''; _confirmPin = ''; _status = ''; _hasPin = false; });
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _unlocked ? _buildSettings() : _buildPinScreen();

  // ── PIN SCREEN ─────────────────────────────────────────────────────────────
  Widget _buildPinScreen() {
    final current = (_settingPin && _confirmStep) ? _confirmPin : _pinInput;
    final title = _settingPin
        ? (_confirmStep ? 'Confirm your PIN' : 'Create a 4-digit PIN')
        : 'Enter PIN to access Settings';
    final subtitle = _settingPin
        ? (_confirmStep ? 'Re-enter the same PIN' : 'Protects your API key from others')
        : 'Only authorised users can change settings';

    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context))),
      body: SafeArea(child: Column(children: [
        const SizedBox(height: 36),
        Container(
          width: 70, height: 70,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFF0C040).withOpacity(0.1), border: Border.all(color: const Color(0xFFF0C040).withOpacity(0.4), width: 1.5)),
          child: const Icon(Icons.lock, color: Color(0xFFF0C040), size: 30),
        ),
        const SizedBox(height: 20),
        Text(title, style: const TextStyle(fontSize: 17, color: Colors.white, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(subtitle, style: const TextStyle(fontSize: 12, color: Color(0xFF666666))),
        const SizedBox(height: 12),
        if (_status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(_status, textAlign: TextAlign.center, style: TextStyle(fontSize: 12,
                color: _status.startsWith('✓') ? const Color(0xFF50D2A0) : const Color(0xFFFF5252))),
          ),
        const SizedBox(height: 28),

        // PIN dots
        Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(4, (i) {
          final filled = i < current.length;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 18, height: 18,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? const Color(0xFFF0C040) : Colors.transparent,
              border: Border.all(color: filled ? const Color(0xFFF0C040) : const Color(0xFF444444), width: 2),
            ),
          );
        })),
        const SizedBox(height: 40),

        // Numpad
        Expanded(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final row in [['1','2','3'],['4','5','6'],['7','8','9'],['','0','⌫']])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: row.map((d) {
                  if (d.isEmpty) return const SizedBox(width: 75);
                  return GestureDetector(
                    onTap: () => d == '⌫' ? _onBackspace() : _onDigit(d),
                    child: Container(
                      width: 75, height: 75,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: d == '⌫' ? Colors.transparent : const Color(0xFF1A1A1A),
                        border: d == '⌫' ? null : Border.all(color: const Color(0xFF2A2A2A)),
                      ),
                      child: Center(child: d == '⌫'
                          ? const Icon(Icons.backspace_outlined, color: Color(0xFF888888), size: 22)
                          : Text(d, style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.w400))),
                    ),
                  );
                }).toList()),
              ),
          ]),
        )),
      ])),
    );
  }

  // ── SETTINGS SCREEN ────────────────────────────────────────────────────────
  Widget _buildSettings() {
    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

          // Unlocked badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: const Color(0xFF50D2A0).withOpacity(0.08), borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF50D2A0).withOpacity(0.25))),
            child: const Row(children: [
              Icon(Icons.lock_open, color: Color(0xFF50D2A0), size: 14),
              SizedBox(width: 8),
              Text('Settings unlocked', style: TextStyle(fontSize: 12, color: Color(0xFF50D2A0), fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 24),

          // API KEY
          const Text('API KEY', style: TextStyle(fontSize: 10, color: Color(0xFF555555), fontWeight: FontWeight.w700, letterSpacing: 0.08)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFF0C040).withOpacity(0.06), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFF0C040).withOpacity(0.25))),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Icon(Icons.vpn_key, color: Color(0xFFF0C040), size: 15), SizedBox(width: 8), Text('Claude Vision API Key', style: TextStyle(color: Color(0xFFF0C040), fontWeight: FontWeight.w700, fontSize: 13))]),
              SizedBox(height: 8),
              Text('Get from: console.anthropic.com → API Keys', style: TextStyle(color: Color(0xFF888888), fontSize: 12)),
              SizedBox(height: 4),
              Text('\$5 free credits = ~800 scans', style: TextStyle(color: Color(0xFF50D2A0), fontSize: 11, fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _keyCtrl,
            obscureText: _obscureKey,
            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
            decoration: InputDecoration(
              hintText: 'sk-ant-api03-...',
              hintStyle: const TextStyle(color: Color(0xFF3A3A3A), fontSize: 12),
              suffixIcon: IconButton(icon: Icon(_obscureKey ? Icons.visibility : Icons.visibility_off, color: const Color(0xFF666666), size: 20), onPressed: () => setState(() => _obscureKey = !_obscureKey)),
            ),
          ),
          const SizedBox(height: 8),
          if (_status.isNotEmpty)
            Text(_status, style: TextStyle(fontSize: 12,
                color: _status.startsWith('✓') ? const Color(0xFF50D2A0) : _status.startsWith('⚠') ? const Color(0xFFFF9800) : const Color(0xFF888888))),
          const SizedBox(height: 14),

          SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: _saveKey, icon: const Icon(Icons.save, size: 18), label: const Text('Save API Key'))),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: _hasKey ? _deleteKey : null,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Delete Key'),
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFF5252), side: BorderSide(color: _hasKey ? const Color(0xFFFF5252) : const Color(0xFF333333)), padding: const EdgeInsets.symmetric(vertical: 14)),
          )),
          const SizedBox(height: 28),
          const Divider(color: Color(0xFF1E1E1E)),
          const SizedBox(height: 20),

          // SECURITY
          const Text('SECURITY', style: TextStyle(fontSize: 10, color: Color(0xFF555555), fontWeight: FontWeight.w700, letterSpacing: 0.08)),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(color: const Color(0xFF141414), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF222222))),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.pin, color: Color(0xFFF0C040), size: 20),
                title: const Text('Change Settings PIN', style: TextStyle(fontSize: 13)),
                subtitle: const Text('Update your 4-digit access code', style: TextStyle(fontSize: 11, color: Color(0xFF555555))),
                trailing: const Icon(Icons.arrow_forward_ios, size: 13, color: Color(0xFF444444)),
                onTap: _changePin,
              ),
              const Divider(height: 1, color: Color(0xFF1E1E1E)),
              ListTile(
                leading: const Icon(Icons.security, color: Color(0xFF666666), size: 20),
                title: const Text('PIN Protection Active', style: TextStyle(fontSize: 13, color: Color(0xFF888888))),
                subtitle: const Text('Others cannot change settings without PIN', style: TextStyle(fontSize: 11, color: Color(0xFF555555))),
              ),
            ]),
          ),
          const SizedBox(height: 24),

          // MODEL INFO
          const Text('MODEL', style: TextStyle(fontSize: 10, color: Color(0xFF555555), fontWeight: FontWeight.w700, letterSpacing: 0.08)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFF141414), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF222222))),
            child: Column(children: [
              _infoRow('Model', 'Claude Sonnet 4.6'),
              _infoRow('Cost per scan', '~\$0.006 (< 1 paisa)'),
              _infoRow('Accuracy', '95%+ on handwriting'),
              _infoRow('Ditto marks', 'Auto expanded ✓'),
              _infoRow('Fallback', 'ML Kit if no key'),
            ]),
          ),
        ]),
      )),
    );
  }

  Widget _infoRow(String l, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(children: [
      Text(l, style: const TextStyle(fontSize: 11, color: Color(0xFF666666))),
      const Spacer(),
      Text(v, style: const TextStyle(fontSize: 11, color: Color(0xFFF0C040), fontWeight: FontWeight.w600)),
    ]),
  );
}
