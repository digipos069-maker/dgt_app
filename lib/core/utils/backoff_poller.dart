import 'dart:async';

import 'package:flutter/widgets.dart';

/// Repeats [onPoll] every 5 seconds at first, then less often, up to every
/// 30 seconds. Pauses while the app is in the background and checks at once
/// when it comes back.
class BackoffPoller {
  BackoffPoller({required this.onPoll}) {
    _lifecycleListener = AppLifecycleListener(
      onHide: _pause,
      onShow: _resume,
    );
  }

  /// Returns true while there is still something to wait for. An error counts
  /// as "not yet", so a lost connection does not end the waiting.
  final Future<bool> Function() onPoll;

  static const _firstDelay = Duration(seconds: 5);
  static const _maxDelay = Duration(seconds: 30);
  static const _firstDelayCount = 6;

  late final AppLifecycleListener _lifecycleListener;
  Timer? _timer;
  int _attempt = 0;
  bool _isRunning = false;
  bool _isHidden = false;

  /// Changes on every start and stop, so a check that was already on its way
  /// cannot schedule another one.
  int _generation = 0;

  bool get isRunning => _isRunning;

  static Duration delayFor(int attempt) {
    if (attempt < _firstDelayCount) return _firstDelay;
    final seconds = 5 * (attempt - _firstDelayCount + 2);
    return seconds >= _maxDelay.inSeconds
        ? _maxDelay
        : Duration(seconds: seconds);
  }

  void start() {
    stop();
    _isRunning = true;
    _attempt = 0;
    _schedule(delayFor(0));
  }

  void stop() {
    _generation++;
    _isRunning = false;
    _timer?.cancel();
  }

  void dispose() {
    stop();
    _lifecycleListener.dispose();
  }

  void _pause() {
    _isHidden = true;
    _generation++;
    _timer?.cancel();
  }

  void _resume() {
    _isHidden = false;
    if (_isRunning) _schedule(Duration.zero);
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    if (_isHidden) return;
    final generation = ++_generation;
    _timer = Timer(delay, () => _poll(generation));
  }

  Future<void> _poll(int generation) async {
    var shouldContinue = true;
    try {
      shouldContinue = await onPoll();
    } on Object {
      shouldContinue = true;
    }
    if (generation != _generation) return;
    if (!shouldContinue) {
      stop();
      return;
    }
    _attempt++;
    _schedule(delayFor(_attempt));
  }
}
