import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/services/local_storage_service.dart';
import '../../auth/application/auth_controller.dart';

/// Keeps the typed answer on the device until it is sent, so closing the app,
/// losing the connection or being signed out never loses it. Photos are not
/// stored.
final handwritingDraftStorageProvider = Provider<HandwritingDraftStorage>((
  ref,
) {
  final userId = ref.watch(
    authControllerProvider.select((state) => state.value?.id),
  );
  return HandwritingDraftStorage(
    ref.watch(localStorageServiceProvider),
    userId: userId ?? '',
  );
});

class HandwritingDraftStorage {
  const HandwritingDraftStorage(this._storage, {required this.userId});

  final LocalStorageService _storage;

  /// Part of the key, so students sharing a phone never see each other's text.
  final String userId;

  String read(int quizId, {int? examTestId}) =>
      _storage.readString(_key(quizId, examTestId)) ?? '';

  Future<void> write(int quizId, String text, {int? examTestId}) {
    final key = _key(quizId, examTestId);
    return text.trim().isEmpty
        ? _storage.remove(key)
        : _storage.writeString(key, text);
  }

  Future<void> clear(int quizId, {int? examTestId}) =>
      _storage.remove(_key(quizId, examTestId));

  String _key(int quizId, int? examTestId) =>
      '${StorageKeys.handwritingDraftPrefix}${userId}_'
      '${examTestId ?? 'lesson'}_$quizId';
}
