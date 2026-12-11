import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// An exception whose [message] is already safe to show to the user.
///
/// `toString()` returns only the message, so even code that still does
/// `Text(e.toString())` shows a clean text (no "Exception:" prefix).
class AppException implements Exception {
  final String message;
  const AppException(this.message);

  @override
  String toString() => message;
}

const String kGenericErrorMessage = 'Something went wrong. Please try again.';

/// Turns any error into a short, user friendly message.
///
/// Never returns stack traces, `[firebase_xxx/code]` tags or
/// `Exception:` prefixes.
String friendlyErrorMessage(Object? error, {String? fallback}) {
  final defaultMessage = fallback ?? kGenericErrorMessage;
  if (error == null) return defaultMessage;

  if (error is AppException) return error.message;

  if (error is TimeoutException) {
    return 'The request took too long. Please check your connection and try again.';
  }

  if (error is FirebaseAuthException) {
    return _authMessage(error.code) ?? defaultMessage;
  }

  if (error is FirebaseFunctionsException) {
    return _functionsMessage(error.code, error.message) ?? defaultMessage;
  }

  if (error is FirebaseException) {
    return _firestoreMessage(error.code) ?? defaultMessage;
  }

  var text = error.toString().trim();

  // Strip repeated "Exception: " / "Error: " prefixes.
  final prefix = RegExp(r'^(Exception|Error|AppException|StateError)\s*:\s*');
  while (prefix.hasMatch(text)) {
    text = text.replaceFirst(prefix, '').trim();
  }

  // "[firebase_auth/too-many-requests] We have blocked ..."
  final tag = RegExp(r'^\[([a-z_]+)/([a-z0-9-]+)\]').firstMatch(text);
  if (tag != null) {
    final plugin = tag.group(1)!;
    final code = tag.group(2)!;
    final mapped = plugin == 'firebase_auth'
        ? _authMessage(code)
        : plugin == 'firebase_functions'
            ? _functionsMessage(code, null)
            : _firestoreMessage(code);
    return mapped ?? defaultMessage;
  }

  // Anything that looks like a stack trace / developer text.
  final looksTechnical = text.isEmpty ||
      text.contains('\n#') ||
      text.contains('dart:') ||
      text.contains('package:') ||
      text.contains('PlatformException') ||
      text.contains('Null check operator') ||
      text.contains('is not a subtype') ||
      text.length > 160;
  if (looksTechnical) return defaultMessage;

  return text;
}

String? _authMessage(String code) {
  switch (code) {
    case 'user-not-found':
      return 'No account found with this email.';
    case 'wrong-password':
    case 'invalid-credential':
    case 'invalid-login-credentials':
      return 'Incorrect email or password.';
    case 'invalid-email':
      return 'Please enter a valid email address.';
    case 'email-already-in-use':
      return 'An account already exists with this email.';
    case 'weak-password':
      return 'Password is too weak. Use at least 8 characters with letters and numbers.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'too-many-requests':
      return 'Too many attempts. Please wait a few minutes and try again.';
    case 'network-request-failed':
      return 'No internet connection. Please check your network.';
    case 'requires-recent-login':
      return 'Please log in again and retry.';
    case 'account-exists-with-different-credential':
      return 'An account already exists with this email using a different sign-in method.';
    default:
      return null;
  }
}

String? _functionsMessage(String code, String? serverMessage) {
  switch (code) {
    case 'unavailable':
    case 'internal':
    case 'deadline-exceeded':
      return 'Our server is not responding right now. Please try again in a moment.';
    case 'unauthenticated':
      return 'Your session has expired. Please log in again.';
    case 'not-found':
      // A callable function that is not deployed returns not-found.
      return 'This service is not available right now. Please try again later.';
    case 'permission-denied':
    case 'invalid-argument':
    case 'failed-precondition':
    case 'already-exists':
    case 'resource-exhausted':
      // These come from our own HttpsError messages, which are user facing.
      if (serverMessage != null &&
          serverMessage.isNotEmpty &&
          serverMessage.length < 160) {
        return serverMessage;
      }
      return code == 'permission-denied'
          ? 'You do not have permission to do this.'
          : null;
    default:
      return null;
  }
}

String? _firestoreMessage(String code) {
  switch (code) {
    case 'permission-denied':
      return 'You do not have permission to do this.';
    case 'unavailable':
      return 'No internet connection. Please check your network.';
    case 'not-found':
      return 'The requested item was not found.';
    default:
      return null;
  }
}
