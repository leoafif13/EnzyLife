import 'package:flutter/material.dart';
import '../app_color.dart';

Future<TimeOfDay?> showEnzyTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String helpText = 'Pilih Jam Pengingat',
}) {
  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,
    confirmText: 'SIMPAN',
    cancelText: 'BATAL',
    hourLabelText: 'Jam',
    minuteLabelText: 'Menit',
    errorInvalidText: 'Masukkan jam 00:00 - 23:59',
    builder: (context, child) {
      final baseTheme = Theme.of(context);
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: Theme(
          data: baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: AppColors.green500,
              onPrimary: Colors.white,
              onSurface: AppColors.text1,
            ),
          ),
          child: child!,
        ),
      );
    },
  );
}
