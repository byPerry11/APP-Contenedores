import 'dart:async';

class StorageMutex {
  final _queue = <Completer<void>>[];
  bool _locked = false;

  Future<T> execute<T>(Future<T> Function() operation) async {
    if (_locked) {
      final completer = Completer<void>();
      _queue.add(completer);
      await completer.future;
    }

    _locked = true;
    try {
      return await operation();
    } finally {
      if (_queue.isNotEmpty) {
        _queue.removeAt(0).complete();
      } else {
        _locked = false;
      }
    }
  }
}

final storageMutex = StorageMutex();
