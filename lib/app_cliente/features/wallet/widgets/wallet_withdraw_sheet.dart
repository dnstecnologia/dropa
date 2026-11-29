import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:parse_server_sdk_flutter/parse_server_sdk_flutter.dart';

import 'package:oenigma/core/utils/app_colors.dart';
import 'package:oenigma/core/utils/identity_validators.dart';

class WalletWithdrawSheet extends StatefulWidget {
  final double currentBalance;
  final String? userCpf;

  const WalletWithdrawSheet({
    super.key,
    required this.currentBalance,
    this.userCpf,
  });

  @override
  State<WalletWithdrawSheet> createState() => _WalletWithdrawSheetState();
}

class _WalletWithdrawSheetState extends State<WalletWithdrawSheet> {
  final _amountController = TextEditingController();

  String _registeredCpf = '';
  bool _isLoading = false;
  String? _errorMessage;
  double _enteredAmount = 0.0;

  @override
  void initState() {
    super.initState();
    _registeredCpf = IdentityValidators.normalizeCpf(widget.userCpf);
    if (!IdentityValidators.isValidCpf(_registeredCpf)) {
      _loadRegisteredCpf();
    }
    _amountController.addListener(_onAmountChanged);
  }

  Future<void> _loadRegisteredCpf() async {
    try {
      final user = await ParseUser.currentUser() as ParseUser?;
      if (user != null && mounted) {
        final rawCpf = user.get<String>('cpf') ?? user.get<String>('username') ?? '';
        final clean = IdentityValidators.normalizeCpf(rawCpf);
        if (IdentityValidators.isValidCpf(clean)) {
          setState(() => _registeredCpf = clean);
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    super.dispose();
  }

  void _onAmountChanged() {
    final text = _amountController.text.replaceAll(',', '.').trim();
    final parsed = double.tryParse(text) ?? 0.0;
    setState(() {
      _enteredAmount = parsed;
      _errorMessage = null;
    });
  }

  void _setAmount(double value) {
    if (value > widget.currentBalance) {
      _amountController.text = widget.currentBalance.toStringAsFixed(2);
    } else {
      _amountController.text = value.toStringAsFixed(2);
    }
  }

  bool get _hasValidRegisteredCpf => IdentityValidators.isValidCpf(_registeredCpf);

  Future<void> _submitWithdrawal() async {
    final amountText = _amountController.text.replaceAll(',', '.').trim();
    final amount = double.tryParse(amountText);

    if (!_hasValidRegisteredCpf) {
      setState(
        () => _errorMessage =
            'Seu cadastro não possui um CPF válido vinculado para receber o saque Pix.',
      );
      return;
    }

    if (amount == null || amount <= 0) {
      setState(() => _errorMessage = 'Informe um valor válido para o saque.');
      return;
    }

    if (amount < 5.0) {
      setState(() => _errorMessage = 'O valor mínimo para saque é de R\$ 5,00.');
      return;
    }

    if (amount > widget.currentBalance) {
      setState(() => _errorMessage = 'Saldo insuficiente para realizar este saque.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await ParseCloudFunction('requestWithdrawal').execute(
        parameters: {
          'amount': amount,
          'pixKey': _registeredCpf,
          'pixKeyType': 'CPF',
        },
      );

      if (!mounted) return;

      if (res.success) {
        Navigator.pop(context, amount);
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = res.error?.message ?? 'Falha ao solicitar saque. Tente novamente.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Erro ao processar: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final remainingBalance = (widget.currentBalance - _enteredAmount).clamp(0.0, widget.currentBalance);
    final formattedCpf = _hasValidRegisteredCpf
        ? IdentityValidators.formatCpf(_registeredCpf)
        : 'CPF inválido no cadastro';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131D24),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: const Color(0xFF1E3A45), width: 1.2),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FaIcon(FontAwesomeIcons.pix, color: Color(0xFF32BCAD), size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'SACAR VIA PIX CPF',
                      style: GoogleFonts.cinzel(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Transferência exclusiva para a chave Pix CPF titular desta conta.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: AppColors.cinzaMedio, fontSize: 12.5),
            ),
            const SizedBox(height: 18),

            // Card Resumo de Saldo
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1115),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1E3A45), width: 1.2),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Saldo Disponível:',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(color: AppColors.cinzaMedio, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'R\$ ${widget.currentBalance.toStringAsFixed(2).replaceAll('.', ',')}',
                        style: GoogleFonts.orbitron(color: AppColors.amareloVale, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  if (_enteredAmount > 0) ...[
                    const Divider(color: Colors.white12, height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Saldo Restante:',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(color: AppColors.cinzaMedio, fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'R\$ ${remainingBalance.toStringAsFixed(2).replaceAll('.', ',')}',
                          style: GoogleFonts.orbitron(
                            color: _enteredAmount > widget.currentBalance ? Colors.redAccent : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Chave Pix CPF vinculada (somente leitura)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1115),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _hasValidRegisteredCpf
                      ? AppColors.verdeVale.withValues(alpha: 0.45)
                      : AppColors.danger.withValues(alpha: 0.55),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: (_hasValidRegisteredCpf ? AppColors.verdeVale : AppColors.danger)
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: FaIcon(
                        _hasValidRegisteredCpf
                            ? FontAwesomeIcons.lock
                            : FontAwesomeIcons.triangleExclamation,
                        color: _hasValidRegisteredCpf ? AppColors.verdeVale : AppColors.danger,
                        size: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'CHAVE PIX VINCULADA (CPF)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cinzel(
                                  color: AppColors.cinzaMedio,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.verdeVale.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'FIXA',
                                style: GoogleFonts.cinzel(
                                  color: AppColors.verdeVale,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formattedCpf,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.orbitron(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Valor do Saque
            Text(
              'Valor do Saque (R\$):',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: GoogleFonts.orbitron(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixText: 'R\$ ',
                prefixStyle: GoogleFonts.orbitron(color: AppColors.amareloVale, fontSize: 18, fontWeight: FontWeight.bold),
                hintText: '0,00',
                hintStyle: GoogleFonts.orbitron(color: Colors.white.withValues(alpha: 0.3)),
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.25),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF1E3A45))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF1E3A45))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.verdeVale)),
              ),
            ),
            const SizedBox(height: 10),

            // Chips de Valores Rápidos
            Row(
              children: [
                _buildQuickAmountChip('R\$ 10', 10.0),
                const SizedBox(width: 8),
                _buildQuickAmountChip('R\$ 20', 20.0),
                const SizedBox(width: 8),
                _buildQuickAmountChip('R\$ 50', 50.0),
                const SizedBox(width: 8),
                _buildQuickAmountChip('Tudo', widget.currentBalance),
              ],
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorMessage!,
                  style: GoogleFonts.inter(color: Colors.redAccent, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 22),

            // Botão Confirmar Saque
            ElevatedButton(
              onPressed: (_isLoading || !_hasValidRegisteredCpf) ? null : _submitWithdrawal,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.verdeVale,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.verdeVale.withValues(alpha: 0.35),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const FaIcon(FontAwesomeIcons.paperPlane, size: 14),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'SOLICITAR SAQUE PIX CPF',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cinzel(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAmountChip(String label, double value) {
    return Expanded(
      child: InkWell(
        onTap: () => _setAmount(value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF0B1115),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF1E3A45)),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.orbitron(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }
}
