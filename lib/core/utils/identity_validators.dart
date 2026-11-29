import 'package:flutter/services.dart';

/// Utilitários compartilhados de validação e formatação de identidade (CPF, data de nascimento, telefone).
class IdentityValidators {
  IdentityValidators._();

  /// Remove qualquer caractere não numérico.
  static String digitsOnly(String? value) {
    if (value == null) return '';
    return value.replaceAll(RegExp(r'\D'), '');
  }

  /// Retorna apenas os 11 dígitos do CPF (ou os dígitos disponíveis).
  static String normalizeCpf(String? value) => digitsOnly(value);

  /// Formata CPF no padrão `000.000.000-00`.
  static String formatCpf(String? value) {
    final clean = normalizeCpf(value);
    if (clean.length != 11) return value?.trim() ?? '';
    return '${clean.substring(0, 3)}.${clean.substring(3, 6)}.${clean.substring(6, 9)}-${clean.substring(9, 11)}';
  }

  /// Mascara CPF para exibição segura (`000.***.***-00`).
  static String formatMaskedCpf(String? value) {
    final clean = normalizeCpf(value);
    if (clean.length != 11) return 'Não cadastrado';
    return '${clean.substring(0, 3)}.***.***-${clean.substring(9, 11)}';
  }

  /// Valida dígitos verificadores do CPF brasileiro (módulo 11).
  static bool isValidCpf(String? value) {
    final clean = normalizeCpf(value);
    if (clean.length != 11) return false;
    if (RegExp(r'^(\d)\1{10}$').hasMatch(clean)) return false;

    final digits = clean.split('').map(int.parse).toList();
    int sum = 0;
    for (int i = 0; i < 9; i++) {
      sum += digits[i] * (10 - i);
    }
    int firstCheck = (sum * 10) % 11;
    if (firstCheck == 10) firstCheck = 0;
    if (firstCheck != digits[9]) return false;

    sum = 0;
    for (int i = 0; i < 10; i++) {
      sum += digits[i] * (11 - i);
    }
    int secondCheck = (sum * 10) % 11;
    if (secondCheck == 10) secondCheck = 0;
    return secondCheck == digits[10];
  }

  static String? validateCpfField(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe o CPF';
    final clean = normalizeCpf(value);
    if (clean.length != 11) return 'CPF incompleto';
    if (!isValidCpf(clean)) return 'CPF inválido';
    return null;
  }

  /// Normaliza uma data brasileira válida para `DD/MM/AAAA`, ou retorna vazio se inválida.
  static String normalizeBirthDate(String? value) {
    if (value == null) return '';
    final raw = value.trim();
    if (raw.isEmpty) return '';

    int? day;
    int? month;
    int? year;

    final brMatch = RegExp(r'^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})$').firstMatch(raw);
    if (brMatch != null) {
      day = int.tryParse(brMatch.group(1)!);
      month = int.tryParse(brMatch.group(2)!);
      year = int.tryParse(brMatch.group(3)!);
    } else {
      final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
      if (isoMatch != null) {
        year = int.tryParse(isoMatch.group(1)!);
        month = int.tryParse(isoMatch.group(2)!);
        day = int.tryParse(isoMatch.group(3)!);
      } else {
        final digits = digitsOnly(raw);
        if (digits.length == 8) {
          day = int.tryParse(digits.substring(0, 2));
          month = int.tryParse(digits.substring(2, 4));
          year = int.tryParse(digits.substring(4, 8));
        }
      }
    }

    if (day == null || month == null || year == null) return '';
    final now = DateTime.now();
    if (year < 1900 || year > now.year || month < 1 || month > 12 || day < 1 || day > 31) {
      return '';
    }
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) return '';
    if (dt.isAfter(DateTime.now().toUtc())) return '';

    return '${day.toString().padLeft(2, '0')}/${month.toString().padLeft(2, '0')}/$year';
  }

  static String? validateBirthDateField(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe a data de nascimento';
    if (normalizeBirthDate(value).isEmpty) return 'Data inválida (DD/MM/AAAA)';
    return null;
  }

  static String? validatePhoneField(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe o telefone';
    final digits = digitsOnly(value);
    if (digits.length < 10 || digits.length > 11) return 'Telefone inválido';
    return null;
  }

  /// Normaliza um @ do Instagram (aceita `@perfil`, `perfil` ou URL do Instagram).
  /// Retorna `@perfil` canônico ou string vazia quando inválido/vazio.
  static String normalizeInstagramHandle(String? value) {
    if (value == null) return '';
    var clean = value.trim();
    clean = clean.replaceAll(
      RegExp(r'^https?://(www\.)?instagram\.com/', caseSensitive: false),
      '',
    );
    clean = clean.split('?').first.split('/').first.trim();
    clean = clean.replaceFirst(RegExp(r'^@+'), '').trim();
    if (clean.isEmpty) return '';
    if (!RegExp(r'^[A-Za-z0-9._]{2,30}$').hasMatch(clean) ||
        !RegExp(r'[A-Za-z0-9]').hasMatch(clean)) {
      return '';
    }
    return '@$clean';
  }

  static String? validateInstagramField(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Informe o @ do Instagram para divulgar seus eventos.';
    }
    if (normalizeInstagramHandle(value).isEmpty) {
      return 'Instagram inválido (ex: @seu_instagram).';
    }
    return null;
  }
}

class CpfTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (text.length > 11) return oldValue;

    final buf = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i == 3 || i == 6) buf.write('.');
      if (i == 9) buf.write('-');
      buf.write(text[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class BirthDateTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (text.length > 8) return oldValue;

    final buf = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i == 2 || i == 4) buf.write('/');
      buf.write(text[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class PhoneTextInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (text.length > 11) return oldValue;

    final buf = StringBuffer();
    if (text.isNotEmpty) {
      buf.write('(');
      buf.write(text.substring(0, text.length >= 2 ? 2 : text.length));
      if (text.length >= 3) {
        buf.write(') ');
        if (text.length <= 6) {
          buf.write(text.substring(2));
        } else if (text.length <= 10) {
          buf.write('${text.substring(2, 6)}-${text.substring(6)}');
        } else {
          buf.write('${text.substring(2, 7)}-${text.substring(7)}');
        }
      }
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
