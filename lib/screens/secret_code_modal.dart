import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/config/game_config.dart';
import '../services/storage_service.dart';

/// Modal sonucu — main menu success/reset feedback'ini ayırt etmek için.
const String secretCodeResultUnlocked = 'unlocked';
const String secretCodeResultReset = 'reset';

class SecretCodeModal extends StatefulWidget {
  final StorageService storage;

  const SecretCodeModal({super.key, required this.storage});

  @override
  State<SecretCodeModal> createState() => _SecretCodeModalState();
}

class _SecretCodeModalState extends State<SecretCodeModal>
    with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  late AnimationController _shakeController;

  String _input = '';
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  String _normalize(String raw) =>
      raw.toUpperCase().replaceAll('-', '').replaceAll(' ', '');

  Future<void> _onSubmit() async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    final normalized = _normalize(_input);

    if (normalized == 'RESET') {
      await widget.storage.setAdFreeFromCode(false);
      if (!mounted) return;
      Navigator.pop(context, secretCodeResultReset);
      return;
    }

    final isValid = GameConfig.validAdFreeCodes.any((code) {
      return normalized == _normalize(code);
    });

    if (isValid) {
      await widget.storage.setAdFreeFromCode(true);
      if (!mounted) return;
      Navigator.pop(context, secretCodeResultUnlocked);
    } else {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0);
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Invalid code';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedBuilder(
      animation: _shakeController,
      builder: (context, child) {
        // 6 oscillation in 300ms. sin(6*pi*t) için t=0 ve t=1'de değer 0.
        final t = _shakeController.value;
        final dx = sin(t * pi * 6) * 12 * (1 - t);
        return Transform.translate(
          offset: Offset(dx, 0),
          child: child,
        );
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: MediaQuery.of(context).padding.bottom + 24,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF1a1a3e).withValues(alpha: 0.98),
                const Color(0xFF0f0f23).withValues(alpha: 0.98),
              ],
            ),
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Stack(
                alignment: Alignment.center,
                children: [
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [
                        Color(0xFFA855F7),
                        Color(0xFFEC4899),
                      ],
                    ).createShader(bounds),
                    child: const Text(
                      '🎁 SECRET CODE',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                  ),
                  Positioned(
                    right: -8,
                    top: -8,
                    child: IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Got a secret code?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _errorMessage != null
                        ? const Color(0xFFEF4444).withValues(alpha: 0.6)
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'XXXX-XXXX-XX',
                    hintStyle: TextStyle(
                      color: Colors.white.withValues(alpha: 0.25),
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w500,
                      letterSpacing: 2,
                    ),
                  ),
                  onChanged: (value) {
                    final upper = value.toUpperCase();
                    if (upper != value) {
                      _controller.value = TextEditingValue(
                        text: upper,
                        selection: TextSelection.collapsed(
                          offset: upper.length,
                        ),
                      );
                    }
                    setState(() {
                      _input = upper;
                      if (_errorMessage != null) _errorMessage = null;
                    });
                  },
                  onSubmitted: (_) => _onSubmit(),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 20),

              GestureDetector(
                onTap: _isProcessing || _input.isEmpty ? null : _onSubmit,
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: _isProcessing || _input.isEmpty
                          ? [
                              Colors.white.withValues(alpha: 0.1),
                              Colors.white.withValues(alpha: 0.05),
                            ]
                          : [
                              const Color(0xFFA855F7),
                              const Color(0xFFEC4899),
                            ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: _isProcessing || _input.isEmpty
                        ? null
                        : [
                            BoxShadow(
                              color: const Color(0xFFA855F7)
                                  .withValues(alpha: 0.4),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                  ),
                  child: Center(
                    child: _isProcessing
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'UNLOCK',
                            style: TextStyle(
                              color: _input.isEmpty
                                  ? Colors.white.withValues(alpha: 0.4)
                                  : Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 6,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
