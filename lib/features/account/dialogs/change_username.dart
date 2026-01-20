part of '../screens/account.dart';

Future<String?> _showChangeUsernameDialog({
  required BuildContext context,
  required String currentUsername,
  required Future<void> Function(String next) onSave,
}) async {
  final ctrl = TextEditingController(
    text: currentUsername == '—' ? '' : currentUsername,
  );

  bool saving = false;
  String? error;

  return showDialog<String?>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.background,
            title: const Text(
              'Change username',
              style: TextStyle(
                color: AppColors.blueDark,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: TextField(
              controller: ctrl,
              autofocus: true,
              enabled: !saving,
              decoration: InputDecoration(
                hintText: 'Enter new username',
                filled: true,
                fillColor: Colors.white,
                errorText: error,
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.blueDark, width: 2),
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (error != null) {
                  setDialogState(() => error = null);
                }
              },
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.blueDark,
                ),
                onPressed: saving ? null : () => Navigator.pop(ctx, null),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.blueDark,
                  foregroundColor: Colors.white,
                ),
                onPressed: saving
                    ? null
                    : () async {
                        final next = ctrl.text.trim();

                        if (next.length < 3) {
                          setDialogState(() => error = 'At least 3 characters');
                          return;
                        }

                        try {
                          setDialogState(() {
                            saving = true;
                            error = null;
                          });

                          await onSave(next);

                          if (Navigator.of(ctx).canPop()) {
                            Navigator.pop(ctx, next);
                          }
                        } catch (e) {
                          setDialogState(() {
                            saving = false;
                            error = e.toString();
                          });
                        }
                      },
                child: saving
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color:
                              Colors.white,
                        ),
                      )
                    : const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
}
