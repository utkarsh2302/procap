import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// A bar saying what was just done, with Undo for a few seconds. A snackbar with an action stays until dismissed by
/// default; this one must go away by itself, because some callers act only once it closes (a declined request is
/// sent then).
SnackBar undoSnackBar(BuildContext context, String message, VoidCallback onUndo) => SnackBar(
      content: Text(message),
      action: SnackBarAction(label: AppLocalizations.of(context).undo, onPressed: onUndo),
      persist: false,
    );
